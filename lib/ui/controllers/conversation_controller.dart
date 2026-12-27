import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../constants/signal_constants.dart';
import '../../constants/transmit_constants.dart';
import '../../constants/ui_strings.dart';
import '../../models/abbreviation_transform_result.dart';
import '../../models/analysis_config.dart';
import '../../models/analysis_result.dart';
import '../../models/audio_buffer.dart';
import '../../models/conversation_message.dart';
import '../../models/encoded_morse_sequence.dart';
import '../../models/morse_block_result.dart';
import '../../models/morse_language.dart';
import '../../models/pulse_event.dart';
import '../../models/translation_language.dart';
import '../../models/translation_models.dart';
import '../../services/analysis_pipeline.dart';
import '../../services/audio/audio_loader.dart';
import '../../services/audio/audio_playback_service.dart';
import '../../services/audio/demo_morse_synthesizer.dart';
import '../../services/audio/mic_recorder_service.dart';
import '../../services/audio/morse_transmitter.dart';
import '../../services/morse/abbreviation_repository.dart';
import '../../services/morse/abbreviation_service.dart';
import '../../services/morse/morse_encoder.dart';
import '../../services/platform_io.dart';
import '../../services/translation/conversation_translation_service.dart';
import '../../services/translation/romaji_to_katakana.dart';
import '../../services/translation/translation_settings_repository.dart';
import 'analyze_controller.dart';

/// State and orchestration controller for the Conversation (QSO) tab.
class ConversationController extends ChangeNotifier {
  /// Creates a [ConversationController].
  ConversationController({
    required this.audioLoader,
    required this.pipeline,
    required this.transmitter,
    required this.micRecorder,
    required this.abbreviationRepo,
    required this.translationService,
    required this.translationSettingsRepo,
    required this.buildEffectiveConfig,
    required this.loadDemoBuffer,
    required this.onShowMessage,
  }) : _translationSettings = translationSettingsRepo.settings {
    composerController.addListener(_handleComposerTextChanged);
    _micLevelSub = micRecorder.levelStream.listen((double level) {
      _micLevel = level;
      _notify();
    });
    _micCommitSub = micRecorder.autoCommitStream.listen((AudioBuffer buffer) {
      _isRecordingMic = false;
      _micLevel = 0.0;
      _notify();
      unawaited(decodeIncomingBuffer(buffer, ReceiveSource.microphone));
    });
    unawaited(_loadTranslationSettings());
  }

  final AudioLoader audioLoader;
  final AnalysisPipeline pipeline;
  final MorseTransmitter transmitter;
  final MicRecorderService micRecorder;
  final AbbreviationRepository abbreviationRepo;
  final ConversationTranslationService translationService;
  final TranslationSettingsRepository translationSettingsRepo;
  final AnalysisConfig Function() buildEffectiveConfig;
  final Future<AudioBuffer> Function(DemoSampleOption option) loadDemoBuffer;
  final void Function(String message) onShowMessage;

  final TextEditingController composerController = TextEditingController();
  final TextEditingController txPreviewController = TextEditingController();

  MorseLanguage _language = MorseLanguage.english;
  TranslationSettings _translationSettings;
  bool _autoAbbreviate = true;
  bool _autoCommitSilence = true;
  bool _isTranslatingTx = false;
  bool _hasTxPreview = false;
  String _txPreviewSourceText = '';
  TranslationEngine? _txPreviewEngine;
  List<String> _txPreviewUnencodableChars = const <String>[];
  final List<ConversationMessage> _messages = <ConversationMessage>[];
  double _micLevel = 0.0;
  bool _isRecordingMic = false;
  int _messageCounter = 0;
  bool _disposed = false;

  StreamSubscription<double>? _micLevelSub;
  StreamSubscription<AudioBuffer>? _micCommitSub;

  MorseLanguage get language => _language;
  TranslationSettings get translationSettings => _translationSettings;
  bool get autoAbbreviate => _autoAbbreviate;
  bool get autoCommitSilence => _autoCommitSilence;
  bool get isTranslatingTx => _isTranslatingTx;
  bool get hasTxPreview => _hasTxPreview;
  TranslationEngine? get txPreviewEngine => _txPreviewEngine;
  List<String> get txPreviewUnencodableChars => _txPreviewUnencodableChars;
  List<ConversationMessage> get messages => _messages;
  double get micLevel => _micLevel;
  bool get isRecordingMic => _isRecordingMic;

  void _notify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  Future<void> _loadTranslationSettings() async {
    await translationSettingsRepo.load();
    _translationSettings = translationSettingsRepo.settings;
    _notify();
  }

  void _handleComposerTextChanged() {
    if (_hasTxPreview &&
        composerController.text.trim() != _txPreviewSourceText) {
      clearTxPreview();
    }
  }

  void clearTxPreview() {
    _hasTxPreview = false;
    _txPreviewSourceText = '';
    _txPreviewEngine = null;
    _txPreviewUnencodableChars = const <String>[];
    txPreviewController.clear();
    _notify();
  }

  void setLanguage(MorseLanguage lang) {
    _language = lang;
    clearTxPreview();
  }

  void setAutoAbbreviate(bool value) {
    _autoAbbreviate = value;
    _notify();
  }

  void setAutoCommitSilence(bool value) {
    _autoCommitSilence = value;
    _notify();
  }

  Future<void> setUserLanguage(TranslationLanguage lang) async {
    final TranslationSettings next =
        _translationSettings.copyWith(userLanguage: lang);
    _translationSettings = next;
    clearTxPreview();
    await translationSettingsRepo.save(next);
  }

  Future<void> setAutoSendTranslatedTx(bool enabled) async {
    final TranslationSettings next =
        _translationSettings.copyWith(autoSendTranslatedTx: enabled);
    _translationSettings = next;
    _notify();
    await translationSettingsRepo.save(next);
  }

  void handleTxPreviewChanged(String value) {
    if (_language != MorseLanguage.japanese) {
      return;
    }
    _txPreviewUnencodableChars =
        RomajiToKatakana.findUnencodableWabunChars(value);
    _notify();
  }

  void clearHistory() {
    _messages.clear();
    _notify();
  }

  Future<void> toggleMic() async {
    if (_isRecordingMic) {
      final AudioBuffer buffer = await micRecorder.stopAndCollect();
      _isRecordingMic = false;
      _micLevel = 0.0;
      _notify();
      await decodeIncomingBuffer(buffer, ReceiveSource.microphone);
      return;
    }

    try {
      await transmitter.stop();
      await micRecorder.startListening(
        autoCommitEnabled: _autoCommitSilence,
        silenceTimeoutSec: TransmitConstants.defaultSilenceCommitSec,
      );
      _isRecordingMic = true;
      _notify();
    } catch (error) {
      onShowMessage('${UiStrings.errorMicCaptureFailedPrefix}$error');
    }
  }

  Future<void> receiveFile() async {
    final List<PlatformFile> picked = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: PlatformIo.supportedAudioExtensions,
    );
    if (picked.isEmpty) {
      return;
    }
    try {
      final PlatformFile file = picked.first;
      final AudioBuffer buffer;
      final String? nativePath = kIsWeb ? null : file.path;
      if (kIsWeb || nativePath == null) {
        final Uint8List bytes = await file.readAsBytes();
        buffer = await audioLoader.loadFromBytes(
          bytes: bytes,
          sourceLabel: file.name,
        );
      } else {
        buffer = await audioLoader.loadFromFile(filePath: nativePath);
      }
      await decodeIncomingBuffer(buffer, ReceiveSource.audioFile);
    } catch (error) {
      onShowMessage(AnalyzeController.formatError(error));
    }
  }

  Future<void> receiveDemoSample(DemoSampleOption option) async {
    try {
      final AudioBuffer buffer = await loadDemoBuffer(option);
      await decodeIncomingBuffer(
        buffer,
        ReceiveSource.demo,
        languageOverride: option.preferredLanguage,
      );
    } catch (error) {
      onShowMessage(AnalyzeController.formatError(error));
    }
  }

  Future<void> decodeIncomingBuffer(
    AudioBuffer buffer,
    ReceiveSource source, {
    MorseLanguage? languageOverride,
  }) async {
    if (buffer.samples.length < SignalConstants.minAnalysisSamples) {
      onShowMessage(UiStrings.errorMicTooShort);
      return;
    }
    try {
      final MorseLanguage effectiveLanguage = languageOverride ?? _language;
      final AnalysisResult rxResult = await pipeline.analyze(
        buffer: buffer,
        config: buildEffectiveConfig(),
      );
      final DateTime receivedAt = DateTime.now();
      final List<ConversationMessage> incomingMessages =
          <ConversationMessage>[];
      final TranslationLanguage userLang = _translationSettings.userLanguage;
      final bool shouldTranslateRx = userLang.isEnabled &&
          userLang !=
              TranslationLanguageX.fromMorseLanguage(effectiveLanguage);

      for (final MorseBlockResult block in rxResult.effectiveBlocks) {
        final String rawDecoded = effectiveLanguage == MorseLanguage.english
            ? block.decodeResult.internationalGrouped
            : block.decodeResult.wabunComposed;
        final TextExpansionResult expansion = AbbreviationService.expand(
          text: rawDecoded,
          language: effectiveLanguage,
          entries: abbreviationRepo.entries,
        );
        final bool hasDecodedText = expansion.expandedSentence.isNotEmpty;

        final double windowStart = block.plotData.windowStartSec;
        final double windowDuration = block.plotData.windowDurationSec;
        final List<TransmitPulse> rxReplayPulses = block.pulses
            .map(
              (PulseEvent pulse) => TransmitPulse(
                startSec:
                    (pulse.startSec - windowStart).clamp(0.0, windowDuration),
                endSec: (pulse.endSec - windowStart).clamp(0.0, windowDuration),
                symbol: pulse.symbol,
                isDash: pulse.isDash,
                charIndex: pulse.groupIndex,
              ),
            )
            .toList(growable: false);

        _messageCounter += 1;
        incomingMessages.add(
          ConversationMessage(
            id: '${TransmitConstants.messageIdPrefix}$_messageCounter',
            direction: MessageDirection.received,
            language: effectiveLanguage,
            timestamp: receivedAt,
            morsePattern: block.decodeResult.formattedPattern,
            rawText: rawDecoded.isEmpty
                ? UiStrings.noMorseDetectedMessage
                : rawDecoded,
            expandedSentence: hasDecodedText
                ? expansion.expandedSentence
                : UiStrings.noMorseDetectedMessage,
            annotations: expansion.matches,
            wavBytes: block.isolatedWavBytes,
            replayPulses: rxReplayPulses,
            replayDurationSec: windowDuration,
            source: source,
            analysisResult: rxResult,
            analysisBlockIndex: block.blockIndex,
            isTranslating: shouldTranslateRx && hasDecodedText,
          ),
        );
      }

      _messages.addAll(incomingMessages);
      _notify();

      if (shouldTranslateRx) {
        for (final ConversationMessage msg in incomingMessages) {
          if (msg.isTranslating) {
            unawaited(translateReceivedMessage(msg));
          }
        }
      }
    } catch (error) {
      onShowMessage(AnalyzeController.formatError(error));
    }
  }

  Future<void> translateReceivedMessage(ConversationMessage target) async {
    final int initialIdx =
        _messages.indexWhere((ConversationMessage m) => m.id == target.id);
    if (initialIdx != -1) {
      _messages[initialIdx] = _messages[initialIdx].copyWith(
        isTranslating: true,
        clearTranslationError: true,
      );
      _notify();
    }

    try {
      final TranslationResult translated =
          await translationService.translateForReceive(
        text: target.expandedSentence,
        morseLanguage: target.language,
        userLanguage: _translationSettings.userLanguage,
      );
      final int idx =
          _messages.indexWhere((ConversationMessage m) => m.id == target.id);
      if (idx == -1) {
        return;
      }
      _messages[idx] = _messages[idx].copyWith(
        translatedText: translated.translatedText,
        translatedLanguage: translated.targetLanguage,
        translationEngine: translated.engine,
        isTranslating: false,
        clearTranslationError: true,
      );
      _notify();
    } catch (error) {
      final int idx =
          _messages.indexWhere((ConversationMessage m) => m.id == target.id);
      if (idx == -1) {
        return;
      }
      _messages[idx] = _messages[idx].copyWith(
        isTranslating: false,
        translationError: AnalyzeController.formatError(error),
      );
      _notify();
    }
  }

  Future<void> translateTxPreview() async {
    final String text = composerController.text.trim();
    if (text.isEmpty) {
      onShowMessage(UiStrings.errorEmptyTransmitText);
      return;
    }

    _isTranslatingTx = true;
    _notify();

    try {
      final TranslationResult result =
          await translationService.translateForTransmit(
        text: text,
        userLanguage: _translationSettings.userLanguage,
        morseLanguage: _language,
      );
      final String previewText = result.morseReadyText ?? result.translatedText;
      _isTranslatingTx = false;
      _hasTxPreview = true;
      _txPreviewSourceText = text;
      txPreviewController.text = previewText;
      _txPreviewEngine = result.engine;
      _txPreviewUnencodableChars = result.unencodableWabunChars;
      _notify();
    } catch (error) {
      _isTranslatingTx = false;
      _notify();
      onShowMessage(
        '${UiStrings.translationFailedPrefix}${AnalyzeController.formatError(error)}',
      );
    }
  }

  Future<void> sendMessage() async {
    final String composerText = composerController.text.trim();
    if (composerText.isEmpty && !_hasTxPreview) {
      onShowMessage(UiStrings.errorEmptyTransmitText);
      return;
    }

    if (_hasTxPreview &&
        (composerText == _txPreviewSourceText || composerText.isEmpty)) {
      final String cwText = txPreviewController.text.trim();
      if (cwText.isEmpty) {
        onShowMessage(UiStrings.errorEmptyTransmitText);
        return;
      }
      await _encodeAndSend(
        cwText: cwText,
        originalInputText:
            composerText.isNotEmpty ? composerText : _txPreviewSourceText,
        engine: _txPreviewEngine,
      );
      return;
    }

    final TranslationLanguage userLang = _translationSettings.userLanguage;
    final bool isTranslationActive = userLang.isEnabled &&
        userLang != TranslationLanguageX.fromMorseLanguage(_language);

    if (isTranslationActive) {
      if (!_translationSettings.autoSendTranslatedTx) {
        await translateTxPreview();
        return;
      }
      await _translateAndMaybeSend(
        composerText: composerText,
        runTranslate: () => translationService.translateForTransmit(
          text: composerText,
          userLanguage: userLang,
          morseLanguage: _language,
        ),
      );
      return;
    }

    if (_language == MorseLanguage.japanese &&
        RomajiToKatakana.containsKanji(composerText)) {
      await _translateAndMaybeSend(
        composerText: composerText,
        runTranslate: () =>
            translationService.convertJapaneseToKatakana(composerText),
      );
      return;
    }

    await _encodeAndSend(cwText: composerText);
  }

  Future<void> _translateAndMaybeSend({
    required String composerText,
    required Future<TranslationResult> Function() runTranslate,
  }) async {
    _isTranslatingTx = true;
    _notify();
    try {
      final TranslationResult result = await runTranslate();
      final String readyText =
          (result.morseReadyText ?? result.translatedText).trim();
      if (result.hasUnencodableWabunChars) {
        _isTranslatingTx = false;
        _hasTxPreview = true;
        _txPreviewSourceText = composerText;
        txPreviewController.text = readyText;
        _txPreviewEngine = result.engine;
        _txPreviewUnencodableChars = result.unencodableWabunChars;
        _notify();
        return;
      }
      _isTranslatingTx = false;
      _notify();
      await _encodeAndSend(
        cwText: readyText,
        originalInputText: composerText,
        engine: result.engine,
      );
    } catch (error) {
      _isTranslatingTx = false;
      _notify();
      onShowMessage(
        '${UiStrings.translationFailedPrefix}${AnalyzeController.formatError(error)}',
      );
    }
  }

  Future<void> _encodeAndSend({
    required String cwText,
    String? originalInputText,
    TranslationEngine? engine,
  }) async {
    final TextCompressionResult compression = _autoAbbreviate
        ? AbbreviationService.compress(
            text: cwText,
            language: _language,
            entries: abbreviationRepo.entries,
          )
        : TextCompressionResult(
            originalText: cwText,
            compressedText: cwText,
            appliedMatches: const <AbbreviationMatch>[],
          );

    final EncodedMorseSequence encoded = MorseEncoder.encode(
      text: compression.compressedText,
      language: _language,
    );
    if (!encoded.hasPulses) {
      onShowMessage(UiStrings.errorNoEncodableSymbols);
      return;
    }

    _messageCounter += 1;
    final ConversationMessage sent = ConversationMessage(
      id: '${TransmitConstants.messageIdPrefix}$_messageCounter',
      direction: MessageDirection.sent,
      language: _language,
      timestamp: DateTime.now(),
      morsePattern: encoded.formattedPattern,
      rawText: compression.compressedText,
      expandedSentence: cwText,
      annotations: compression.appliedMatches,
      wavBytes: encoded.wavBytes,
      replayPulses: encoded.pulses,
      replayDurationSec: encoded.totalDurationSec,
      originalInputText: originalInputText,
      translationEngine: engine,
    );

    _messages.add(sent);
    composerController.clear();
    clearTxPreview();

    try {
      await transmitter.transmit(encoded);
    } catch (error) {
      onShowMessage('${UiStrings.errorAudioPlaybackPrefix}$error');
    }
  }

  Future<void> replayMessage(ConversationMessage msg) async {
    final Uint8List? bytes = msg.wavBytes;
    if (bytes == null) {
      return;
    }
    try {
      if (msg.replayPulses.isNotEmpty && msg.replayDurationSec > 0.0) {
        await transmitter.transmitAudio(
          wavBytes: bytes,
          pulses: msg.replayPulses,
          totalDurationSec: msg.replayDurationSec,
        );
      } else {
        await transmitter.playbackService.playBytes(
          bytes: bytes,
          track: PlaybackTrack.isolated,
        );
      }
    } catch (error) {
      onShowMessage('${UiStrings.errorAudioPlaybackPrefix}$error');
    }
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(_micLevelSub?.cancel());
    unawaited(_micCommitSub?.cancel());
    composerController.removeListener(_handleComposerTextChanged);
    composerController.dispose();
    txPreviewController.dispose();
    super.dispose();
  }
}
