import 'dart:async';
import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../constants/app_constants.dart';
import '../../constants/audio_constants.dart';
import '../../constants/math_constants.dart';
import '../../constants/signal_constants.dart';
import '../../constants/ui_strings.dart';
import '../../models/abbreviation_entry.dart';
import '../../models/abbreviation_transform_result.dart';
import '../../models/analysis_config.dart';
import '../../models/analysis_result.dart';
import '../../models/audio_buffer.dart';
import '../../models/morse_block_result.dart';
import '../../models/morse_language.dart';
import '../../services/analysis_pipeline.dart';
import '../../services/audio/audio_loader.dart';
import '../../services/audio/audio_playback_service.dart';
import '../../services/audio/demo_morse_synthesizer.dart';
import '../../services/morse/abbreviation_service.dart';
import '../../services/platform_io.dart';
import '../widgets/input_source_panel.dart';

/// State and orchestration controller for the Analyze tab.
class AnalyzeController extends ChangeNotifier {
  /// Creates an [AnalyzeController].
  AnalyzeController({
    required this.audioLoader,
    required this.pipeline,
    required this.playbackService,
    required this.onShowMessage,
    AnalysisResult? initialResult,
    AudioBuffer? initialBuffer,
  })  : _result = initialResult,
        _cachedBuffer = initialBuffer {
    for (final TextEditingController ctrl in <TextEditingController>[
      carrierController,
      highPassController,
      lowPassController,
      windowStartController,
      windowEndController,
      minPulseController,
      dashThresholdController,
      charGapController,
      wordGapController,
    ]) {
      ctrl.addListener(_markPendingChanges);
    }
    if (kDebugMode) {
      unawaited(loadDebugDemoAssets());
    }
  }

  /// Audio loader handling files, bytes, and HTTPS URLs.
  final AudioLoader audioLoader;

  /// DSP analysis pipeline.
  final AnalysisPipeline pipeline;

  /// Shared audio playback service.
  final AudioPlaybackService playbackService;

  /// Transient message sink (e.g. SnackBar).
  final void Function(String message) onShowMessage;

  final TextEditingController urlController = TextEditingController();
  final TextEditingController clipStartController = TextEditingController();
  final TextEditingController clipDurationController = TextEditingController();
  final TextEditingController carrierController = TextEditingController();
  final TextEditingController highPassController = TextEditingController();
  final TextEditingController lowPassController = TextEditingController();
  final TextEditingController windowStartController = TextEditingController();
  final TextEditingController windowEndController = TextEditingController();
  final TextEditingController minPulseController = TextEditingController(
    text: SignalConstants.defaultMinPulseMs
        .toStringAsFixed(MathConstants.decimalsZero),
  );
  final TextEditingController dashThresholdController = TextEditingController(
    text: SignalConstants.defaultDashThresholdMs
        .toStringAsFixed(MathConstants.decimalsZero),
  );
  final TextEditingController charGapController = TextEditingController(
    text: SignalConstants.defaultCharGapMs
        .toStringAsFixed(MathConstants.decimalsZero),
  );
  final TextEditingController wordGapController = TextEditingController(
    text: SignalConstants.defaultWordGapMs
        .toStringAsFixed(MathConstants.decimalsZero),
  );

  InputSourceMode _inputMode = InputSourceMode.file;
  String? _selectedFilePath;
  String? _selectedFileLabel;
  Uint8List? _selectedFileBytes;
  List<DemoSampleOption> _demoOptions = DemoSampleOption.builtInOptions;
  String _selectedDemoId = SignalConstants.demoPresetIdWabunIntl;
  AnalysisConfig _config = const AnalysisConfig();
  AudioBuffer? _cachedBuffer;
  AnalysisResult? _result;
  int _selectedBlockIndex = 0;
  String? _errorMessage;
  bool _isBusy = false;
  bool _hasPendingChanges = false;
  bool _isRangeFiltered = false;
  bool _disposed = false;

  InputSourceMode get inputMode => _inputMode;
  String? get selectedFilePath => _selectedFilePath;
  String? get selectedFileLabel => _selectedFileLabel;
  List<DemoSampleOption> get demoOptions => _demoOptions;
  String get selectedDemoId => _selectedDemoId;
  AnalysisConfig get config => _config;
  AudioBuffer? get cachedBuffer => _cachedBuffer;
  AnalysisResult? get result => _result;
  int get selectedBlockIndex => _selectedBlockIndex;
  String? get errorMessage => _errorMessage;
  bool get isBusy => _isBusy;
  bool get hasPendingChanges => _hasPendingChanges && _cachedBuffer != null;
  bool get isRangeFiltered => _isRangeFiltered;
  MorseBlockResult? get activeBlock => _result?.blockAt(_selectedBlockIndex);

  void _notify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  void _markPendingChanges() {
    if (_cachedBuffer != null && !_hasPendingChanges) {
      _hasPendingChanges = true;
      _notify();
    }
  }

  void setInputMode(InputSourceMode nextMode) {
    _inputMode = nextMode;
    _errorMessage = null;
    _notify();
  }

  void setSelectedDemoId(String nextDemoId) {
    _selectedDemoId = nextDemoId;
    _notify();
  }

  void updateConfig(AnalysisConfig nextConfig) {
    _config = nextConfig;
    if (_cachedBuffer != null) {
      _hasPendingChanges = true;
    }
    _notify();
  }

  void selectBlock(int nextIndex) {
    unawaited(playbackService.stop());
    _selectedBlockIndex = nextIndex;
    _notify();
  }

  void inspectExternalResult(AnalysisResult rxResult, int blockIndex) {
    _result = rxResult;
    _selectedBlockIndex = blockIndex;
    _hasPendingChanges = false;
    _isRangeFiltered = false;
    _notify();
  }

  /// Discovers supported demo audio files under `assets/demo/` in debug builds.
  Future<void> loadDebugDemoAssets() async {
    try {
      final AssetManifest manifest =
          await AssetManifest.loadFromAssetBundle(rootBundle);
      final List<String> assetPaths = manifest
          .listAssets()
          .where((String path) {
            if (!path.startsWith(AudioConstants.demoAssetDirectoryPrefix)) {
              return false;
            }
            final int dotIdx = path.lastIndexOf('.');
            if (dotIdx < 0 || dotIdx == path.length - 1) {
              return false;
            }
            final String ext = path.substring(dotIdx + 1).toLowerCase();
            return PlatformIo.supportedAudioExtensions.contains(ext);
          })
          .toList()
        ..sort();
      if (_disposed || assetPaths.isEmpty) {
        return;
      }
      _demoOptions = <DemoSampleOption>[
        ...DemoSampleOption.builtInOptions,
        ...assetPaths.map(DemoSampleOption.fromAssetPath),
      ];
      _notify();
    } catch (_) {
      // Keep built-in synthetic demo options if the asset manifest is unavailable.
    }
  }

  /// Resolves a demo option to an [AudioBuffer] (used by Analyze and Conversation).
  Future<AudioBuffer> loadDemoBuffer(
    DemoSampleOption option, {
    bool applyClipBounds = false,
  }) async {
    if (option.assetPath != null) {
      final ByteData assetData = await rootBundle.load(option.assetPath!);
      final Uint8List assetBytes = assetData.buffer.asUint8List(
        assetData.offsetInBytes,
        assetData.lengthInBytes,
      );
      final double? clipStart = applyClipBounds
          ? parseOptionalDouble(clipStartController.text)
          : null;
      final double? clipDuration = applyClipBounds
          ? parseOptionalDouble(clipDurationController.text)
          : null;
      return audioLoader.loadFromBytes(
        bytes: assetBytes,
        sourceLabel: option.sourceLabel,
        clipStartSec: clipStart,
        clipDurationSec: clipDuration,
      );
    }
    return DemoMorseSynthesizer.createBufferForPreset(
      option.synthPreset ?? DemoSamplePreset.wabunAndIntlQso,
    );
  }

  DemoSampleOption _resolveSelectedDemoOption() {
    for (final DemoSampleOption option in _demoOptions) {
      if (option.id == _selectedDemoId) {
        return option;
      }
    }
    return DemoSampleOption.builtInOptions.first;
  }

  Future<void> pickFile() async {
    final List<PlatformFile> picked = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: PlatformIo.supportedAudioExtensions,
    );
    if (picked.isEmpty) {
      return;
    }
    final PlatformFile file = picked.first;
    final String? nativePath = kIsWeb ? null : file.path;
    final Uint8List? bytes =
        (kIsWeb || nativePath == null) ? await file.readAsBytes() : null;
    _selectedFilePath = nativePath;
    _selectedFileBytes = bytes;
    _selectedFileLabel = file.name.isNotEmpty ? file.name : nativePath;
    _errorMessage = null;
    _notify();
  }

  void clearSelectedFile() {
    _selectedFilePath = null;
    _selectedFileBytes = null;
    _selectedFileLabel = null;
    _errorMessage = null;
    _notify();
  }

  Future<void> loadDemoSample() async {
    await playbackService.stop();
    final DemoSampleOption option = _resolveSelectedDemoOption();
    _isBusy = true;
    _errorMessage = null;
    _selectedFileLabel = option.sourceLabel;
    _notify();

    try {
      final AudioBuffer demoBuffer =
          await loadDemoBuffer(option, applyClipBounds: true);
      final AnalysisConfig effectiveConfig = buildEffectiveConfig();
      final AnalysisResult analysisResult = await pipeline.analyze(
        buffer: demoBuffer,
        config: effectiveConfig,
      );
      _cachedBuffer = demoBuffer;
      _config = effectiveConfig;
      _result = analysisResult;
      _selectedBlockIndex = 0;
      _hasPendingChanges = false;
      _isRangeFiltered = false;
    } catch (error) {
      _errorMessage = formatError(error);
    } finally {
      _isBusy = false;
      _notify();
    }
  }

  Future<void> analyzeFromSource() async {
    await playbackService.stop();
    _isBusy = true;
    _errorMessage = null;
    _notify();

    try {
      final double? clipStart = parseOptionalDouble(clipStartController.text);
      final double? clipDuration =
          parseOptionalDouble(clipDurationController.text);
      final AudioBuffer buffer;

      if (_inputMode == InputSourceMode.file) {
        if (_selectedFileBytes != null) {
          buffer = await audioLoader.loadFromBytes(
            bytes: _selectedFileBytes!,
            sourceLabel: _selectedFileLabel ?? UiStrings.demoSampleSourceLabel,
            clipStartSec: clipStart,
            clipDurationSec: clipDuration,
          );
        } else {
          buffer = await audioLoader.loadFromFile(
            filePath: _selectedFilePath ?? '',
            clipStartSec: clipStart,
            clipDurationSec: clipDuration,
          );
        }
      } else {
        buffer = await audioLoader.loadFromUrl(
          url: urlController.text,
          clipStartSec: clipStart,
          clipDurationSec: clipDuration,
        );
      }

      final AnalysisConfig effectiveConfig = buildEffectiveConfig();
      final AnalysisResult analysisResult = await pipeline.analyze(
        buffer: buffer,
        config: effectiveConfig,
      );
      _cachedBuffer = buffer;
      _config = effectiveConfig;
      _result = analysisResult;
      _selectedBlockIndex = 0;
      _hasPendingChanges = false;
      _isRangeFiltered = false;
    } catch (error) {
      _errorMessage = formatError(error);
    } finally {
      _isBusy = false;
      _notify();
    }
  }

  Future<void> reanalyze() async {
    final AudioBuffer? buffer = _cachedBuffer;
    if (buffer == null) {
      return;
    }
    await playbackService.stop();
    _isBusy = true;
    _errorMessage = null;
    _notify();

    try {
      final AnalysisConfig effectiveConfig = buildEffectiveConfig();
      final AnalysisResult analysisResult = await pipeline.analyze(
        buffer: buffer,
        config: effectiveConfig,
      );
      _config = effectiveConfig;
      _result = analysisResult;
      _selectedBlockIndex = 0;
      _hasPendingChanges = false;
      _isRangeFiltered = false;
    } catch (error) {
      _errorMessage = formatError(error);
    } finally {
      _isBusy = false;
      _notify();
    }
  }

  /// Slices the cached full audio buffer to [[startSec], [endSec]] and runs
  /// a fresh multi-block STFT scan restricted to that selected time range.
  Future<void> reanalyzeRange(double startSec, double endSec) async {
    final AudioBuffer? buffer = _cachedBuffer;
    if (buffer == null) {
      return;
    }
    final double low = startSec < endSec ? startSec : endSec;
    final double high = startSec < endSec ? endSec : startSec;
    final double relStart =
        (low - buffer.baseOffsetSeconds).clamp(0.0, buffer.durationSeconds);
    final double relEnd =
        (high - buffer.baseOffsetSeconds).clamp(relStart, buffer.durationSeconds);
    final int startSample = (relStart * buffer.sampleRateHz).floor();
    final int endSample = (relEnd * buffer.sampleRateHz)
        .ceil()
        .clamp(startSample, buffer.samples.length);
    if (endSample - startSample < SignalConstants.minAnalysisSamples) {
      onShowMessage(UiStrings.errorAudioTooShort);
      return;
    }

    await playbackService.stop();
    _isBusy = true;
    _errorMessage = null;
    _notify();

    try {
      final AudioBuffer sliced = AudioBuffer(
        samples: Float64List.fromList(
          buffer.samples.sublist(startSample, endSample),
        ),
        sampleRateHz: buffer.sampleRateHz,
        sourceLabel: buffer.sourceLabel,
        baseOffsetSeconds:
            buffer.baseOffsetSeconds + (startSample / buffer.sampleRateHz),
      );
      final AnalysisConfig rangeConfig = buildEffectiveConfig().copyWith(
        autoDetectWindow: true,
        clearWindowStart: true,
        clearWindowEnd: true,
      );
      final AnalysisResult analysisResult = await pipeline.analyze(
        buffer: sliced,
        config: rangeConfig,
      );
      _result = analysisResult;
      _selectedBlockIndex = 0;
      _hasPendingChanges = false;
      _isRangeFiltered = true;
    } catch (error) {
      _errorMessage = formatError(error);
    } finally {
      _isBusy = false;
      _notify();
    }
  }

  void resetDefaults() {
    _config = const AnalysisConfig();
    carrierController.clear();
    highPassController.clear();
    lowPassController.clear();
    windowStartController.clear();
    windowEndController.clear();
    minPulseController.text = SignalConstants.defaultMinPulseMs
        .toStringAsFixed(MathConstants.decimalsZero);
    dashThresholdController.text = SignalConstants.defaultDashThresholdMs
        .toStringAsFixed(MathConstants.decimalsZero);
    charGapController.text = SignalConstants.defaultCharGapMs
        .toStringAsFixed(MathConstants.decimalsZero);
    wordGapController.text = SignalConstants.defaultWordGapMs
        .toStringAsFixed(MathConstants.decimalsZero);
    _hasPendingChanges = _cachedBuffer != null;
    _notify();
  }

  Future<void> playSurrounding() => playSurroundingBlock(_selectedBlockIndex);

  Future<void> playSurroundingBlock(int blockIndex) async {
    final AnalysisResult? current = _result;
    if (current == null) {
      return;
    }
    final int safeIndex =
        blockIndex.clamp(0, current.effectiveBlocks.length - 1);
    final MorseBlockResult block = current.blockAt(safeIndex);
    if (_selectedBlockIndex != safeIndex) {
      _selectedBlockIndex = safeIndex;
      _notify();
    }
    try {
      final String? path = block.surroundingWavPath;
      if (path != null && !kIsWeb) {
        await playbackService.playFile(
          filePath: path,
          track: PlaybackTrack.surrounding,
        );
      } else {
        await playbackService.playBytes(
          bytes: block.surroundingWavBytes,
          track: PlaybackTrack.surrounding,
        );
      }
    } catch (error) {
      onShowMessage('${UiStrings.errorAudioPlaybackPrefix}$error');
    }
  }

  Future<void> playIsolated() => playIsolatedBlock(_selectedBlockIndex);

  Future<void> playIsolatedBlock(int blockIndex) async {
    final AnalysisResult? current = _result;
    if (current == null) {
      return;
    }
    final int safeIndex =
        blockIndex.clamp(0, current.effectiveBlocks.length - 1);
    final MorseBlockResult block = current.blockAt(safeIndex);
    if (_selectedBlockIndex != safeIndex) {
      _selectedBlockIndex = safeIndex;
      _notify();
    }
    try {
      final String? path = block.isolatedWavPath;
      if (path != null && !kIsWeb) {
        await playbackService.playFile(
          filePath: path,
          track: PlaybackTrack.isolated,
        );
      } else {
        await playbackService.playBytes(
          bytes: block.isolatedWavBytes,
          track: PlaybackTrack.isolated,
        );
      }
    } catch (error) {
      onShowMessage('${UiStrings.errorAudioPlaybackPrefix}$error');
    }
  }

  Future<void> seekPlayback(double seconds) async {
    try {
      await playbackService.seek(seconds);
    } catch (_) {
      // Ignore seek errors on unsupported runtimes or stopped tracks.
    }
  }

  Future<void> stopAudio() => playbackService.stop();

  Future<void> exportIsolatedWav(
    Future<void> Function({
      required Uint8List bytes,
      required String fileName,
      required String mimeType,
      required String dialogTitle,
    }) exportBytes,
  ) async {
    final MorseBlockResult? block = activeBlock;
    if (block == null) {
      return;
    }
    await exportBytes(
      bytes: block.isolatedWavBytes,
      fileName: AudioConstants.isolatedAudioFileName,
      mimeType: AudioConstants.wavMimeType,
      dialogTitle: UiStrings.exportWavTooltip,
    );
  }

  Future<void> exportJsonReport(
    List<AbbreviationEntry> activeAbbrevs,
    Future<void> Function({
      required Uint8List bytes,
      required String fileName,
      required String mimeType,
      required String dialogTitle,
    }) exportBytes,
  ) async {
    final AnalysisResult? current = _result;
    if (current == null) {
      return;
    }
    final List<Map<String, Object>> enrichedBlocks = <Map<String, Object>>[];
    final List<String> expandedEnLines = <String>[];
    final List<String> expandedJaLines = <String>[];

    for (final MorseBlockResult block in current.effectiveBlocks) {
      final TextExpansionResult enExp = AbbreviationService.expand(
        text: block.decodeResult.internationalGrouped,
        language: MorseLanguage.english,
        entries: activeAbbrevs,
      );
      final TextExpansionResult jaExp = AbbreviationService.expand(
        text: block.decodeResult.wabunComposed,
        language: MorseLanguage.japanese,
        entries: activeAbbrevs,
      );
      if (enExp.expandedSentence.isNotEmpty) {
        expandedEnLines.add(enExp.expandedSentence);
      }
      if (jaExp.expandedSentence.isNotEmpty) {
        expandedJaLines.add(jaExp.expandedSentence);
      }
      enrichedBlocks.add(
        Map<String, Object>.from(block.toJson())
          ..[UiStrings.jsonKeyExpandedEnglish] = enExp.expandedSentence
          ..[UiStrings.jsonKeyExpandedJapanese] = jaExp.expandedSentence,
      );
    }

    final Map<String, Object> report = Map<String, Object>.from(
      current.toJson(),
    )
      ..[UiStrings.jsonKeyExpandedEnglish] = expandedEnLines.join('\n')
      ..[UiStrings.jsonKeyExpandedJapanese] = expandedJaLines.join('\n')
      ..[UiStrings.jsonKeyBlocks] = enrichedBlocks;

    final JsonEncoder encoder = JsonEncoder.withIndent(
      ' ' * AppConstants.jsonIndentSpaces,
    );
    final Uint8List bytes =
        Uint8List.fromList(utf8.encode(encoder.convert(report)));
    await exportBytes(
      bytes: bytes,
      fileName: AudioConstants.exportJsonFileName,
      mimeType: AudioConstants.jsonMimeType,
      dialogTitle: UiStrings.exportJsonTooltip,
    );
  }

  AnalysisConfig buildEffectiveConfig() {
    final double? carrierOverride = parseOptionalDouble(carrierController.text);
    final double? highPassCutoff = parseOptionalDouble(highPassController.text);
    final double? lowPassCutoff = parseOptionalDouble(lowPassController.text);
    final double? windowStart = parseOptionalDouble(windowStartController.text);
    final double? windowEnd = parseOptionalDouble(windowEndController.text);
    final double minPulse = parseOptionalDouble(minPulseController.text) ??
        SignalConstants.defaultMinPulseMs;
    final double dashMs = parseOptionalDouble(dashThresholdController.text) ??
        SignalConstants.defaultDashThresholdMs;
    final double charGapMs = parseOptionalDouble(charGapController.text) ??
        SignalConstants.defaultCharGapMs;
    final double wordGapMs = parseOptionalDouble(wordGapController.text) ??
        SignalConstants.defaultWordGapMs;

    return _config.copyWith(
      carrierFreqOverrideHz: carrierOverride,
      clearCarrierOverride: carrierOverride == null,
      highPassCutoffHz: highPassCutoff,
      clearHighPassCutoff: highPassCutoff == null,
      lowPassCutoffHz: lowPassCutoff,
      clearLowPassCutoff: lowPassCutoff == null,
      windowStartSec: windowStart,
      clearWindowStart: windowStart == null,
      windowEndSec: windowEnd,
      clearWindowEnd: windowEnd == null,
      minPulseMs: minPulse,
      dashThresholdMs: dashMs,
      charGapMs: charGapMs,
      wordGapMs: wordGapMs,
    );
  }

  static double? parseOptionalDouble(String raw) {
    final String trimmed = raw.trim();
    if (trimmed.isEmpty) {
      return null;
    }
    return double.tryParse(trimmed);
  }

  static String formatError(Object error) {
    if (error is FormatException) {
      return error.message;
    }
    return '${UiStrings.errorAnalysisFailedPrefix}$error';
  }

  @override
  void dispose() {
    _disposed = true;
    urlController.dispose();
    clipStartController.dispose();
    clipDurationController.dispose();
    carrierController.dispose();
    highPassController.dispose();
    lowPassController.dispose();
    windowStartController.dispose();
    windowEndController.dispose();
    minPulseController.dispose();
    dashThresholdController.dispose();
    charGapController.dispose();
    wordGapController.dispose();
    super.dispose();
  }
}
