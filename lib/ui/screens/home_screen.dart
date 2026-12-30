import 'dart:async';
import 'dart:convert';
import 'dart:ui';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../constants/app_constants.dart';
import '../../constants/audio_constants.dart';
import '../../constants/transmit_constants.dart';
import '../../constants/ui_strings.dart';
import '../../models/abbreviation_entry.dart';
import '../../models/analysis_result.dart';
import '../../models/audio_buffer.dart';
import '../../models/encoded_morse_sequence.dart';
import '../../models/morse_language.dart';
import '../../services/analysis_pipeline.dart';
import '../../services/audio/audio_loader.dart';
import '../../services/audio/audio_playback_service.dart';
import '../../services/audio/mic_recorder_service.dart';
import '../../services/audio/morse_transmitter.dart';
import '../../services/morse/abbreviation_repository.dart';
import '../../services/platform_io.dart';
import '../../services/translation/conversation_translation_service.dart';
import '../../services/translation/translation_settings_repository.dart';
import '../controllers/analyze_controller.dart';
import '../controllers/conversation_controller.dart';
import '../theme/app_l10n.dart';
import '../widgets/abbreviations_tab.dart';
import '../widgets/analyze_tab.dart';
import '../widgets/app_disclaimer_footer.dart';
import '../widgets/conversation_tab.dart';
import '../widgets/offline_models_dialog.dart';
import '../widgets/transmit_tab.dart';
import 'home_navigation.dart';

/// Main responsive 4-tab workbench delegating Analyze and Conversation state
/// to [AnalyzeController] and [ConversationController].
class HomeScreen extends StatefulWidget {
  /// Creates a [HomeScreen].
  const HomeScreen({
    super.key,
    required this.isDarkMode,
    required this.onToggleTheme,
    this.onToggleLocale,
    this.audioLoader,
    this.analysisPipeline,
    this.playbackService,
    this.micRecorderService,
    this.abbreviationRepository,
    this.translationService,
    this.translationSettingsRepository,
    this.initialResult,
    this.initialBuffer,
  });

  final bool isDarkMode;
  final VoidCallback onToggleTheme;
  final VoidCallback? onToggleLocale;
  final AudioLoader? audioLoader;
  final AnalysisPipeline? analysisPipeline;
  final AudioPlaybackService? playbackService;
  final MicRecorderService? micRecorderService;
  final AbbreviationRepository? abbreviationRepository;
  final ConversationTranslationService? translationService;
  final TranslationSettingsRepository? translationSettingsRepository;
  final AnalysisResult? initialResult;
  final AudioBuffer? initialBuffer;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late final AudioLoader _audioLoader;
  late final AnalysisPipeline _pipeline;
  late final AudioPlaybackService _playbackService;
  late final MorseTransmitter _transmitter;
  late final MicRecorderService _micRecorder;
  late final AbbreviationRepository _abbreviationRepo;
  late final ConversationTranslationService _translationService;
  late final TranslationSettingsRepository _translationSettingsRepo;
  late final AnalyzeController _analyzeController;
  late final ConversationController _conversationController;

  late final bool _ownsLoader;
  late final bool _ownsPlayback;
  late final bool _ownsMic;
  late final bool _ownsTranslationService;

  int _selectedTabIndex = TransmitConstants.tabAnalyze;
  PlaybackSnapshot _playbackSnapshot = const PlaybackSnapshot(
    activeTrack: PlaybackTrack.none,
    isPlaying: false,
    positionSeconds: 0.0,
  );
  TransmitVisualState _txVisualState = TransmitVisualState.idle;
  StreamSubscription<PlaybackSnapshot>? _playbackSub;
  StreamSubscription<TransmitVisualState>? _txSub;
  late final AppLifecycleListener _lifecycleListener;

  @override
  void initState() {
    super.initState();
    _initServices();
    _initControllers();
    _lifecycleListener = AppLifecycleListener(
      onExitRequested: () async {
        await PlatformIo.cleanupTempSessions();
        return AppExitResponse.exit;
      },
      onDetach: () => unawaited(PlatformIo.cleanupTempSessions()),
    );
    _playbackSub = _playbackService.stream.listen((PlaybackSnapshot snap) {
      if (mounted) setState(() => _playbackSnapshot = snap);
    });
    _txSub = _transmitter.stream.listen((TransmitVisualState state) {
      if (mounted) setState(() => _txVisualState = state);
    });
    unawaited(PlatformIo.cleanupTempSessions());
    unawaited(_loadAbbreviations());
  }

  void _initServices() {
    _ownsLoader = widget.audioLoader == null;
    _ownsPlayback = widget.playbackService == null;
    _ownsMic = widget.micRecorderService == null;
    _ownsTranslationService = widget.translationService == null;
    _audioLoader = widget.audioLoader ?? AudioLoader();
    _pipeline = widget.analysisPipeline ?? const AnalysisPipeline();
    _playbackService = widget.playbackService ?? AudioPlaybackService();
    _transmitter = MorseTransmitter(playbackService: _playbackService);
    _micRecorder = widget.micRecorderService ?? RecordMicRecorderService();
    _abbreviationRepo =
        widget.abbreviationRepository ?? AbbreviationRepository();
    _translationService =
        widget.translationService ?? ConversationTranslationService();
    _translationSettingsRepo =
        widget.translationSettingsRepository ?? TranslationSettingsRepository();
  }

  void _initControllers() {
    _analyzeController = AnalyzeController(
      audioLoader: _audioLoader,
      pipeline: _pipeline,
      playbackService: _playbackService,
      onShowMessage: _showMessage,
      initialResult: widget.initialResult,
      initialBuffer: widget.initialBuffer,
    )..addListener(_onControllerChanged);
    _conversationController = ConversationController(
      audioLoader: _audioLoader,
      pipeline: _pipeline,
      transmitter: _transmitter,
      micRecorder: _micRecorder,
      abbreviationRepo: _abbreviationRepo,
      translationService: _translationService,
      translationSettingsRepo: _translationSettingsRepo,
      buildEffectiveConfig: _analyzeController.buildEffectiveConfig,
      loadDemoBuffer: _analyzeController.loadDemoBuffer,
      onShowMessage: _showMessage,
    )..addListener(_onControllerChanged);
  }

  void _onControllerChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  Future<void> _loadAbbreviations() async {
    await _abbreviationRepo.load();
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    _lifecycleListener.dispose();
    unawaited(PlatformIo.cleanupTempSessions());
    unawaited(_playbackSub?.cancel());
    unawaited(_txSub?.cancel());
    _analyzeController
      ..removeListener(_onControllerChanged)
      ..dispose();
    _conversationController
      ..removeListener(_onControllerChanged)
      ..dispose();
    unawaited(_transmitter.dispose());
    if (_ownsMic) unawaited(_micRecorder.dispose());
    if (_ownsTranslationService) unawaited(_translationService.dispose());
    if (_ownsPlayback) unawaited(_playbackService.dispose());
    if (_ownsLoader) _audioLoader.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final bool isDesktop =
            constraints.maxWidth >= AppConstants.desktopBreakpoint;
        return Scaffold(
          appBar: HomeAppBar(
            showExportJson: _selectedTabIndex == TransmitConstants.tabAnalyze &&
                _analyzeController.result != null,
            isDarkMode: widget.isDarkMode,
            onToggleTheme: widget.onToggleTheme,
            onToggleLocale: widget.onToggleLocale,
            onExportJson: () => unawaited(
              _analyzeController.exportJsonReport(
                _abbreviationRepo.entries,
                _exportBytesWithPicker,
              ),
            ),
          ),
          body: Column(
            children: <Widget>[
              Expanded(
                child: isDesktop
                    ? Row(children: <Widget>[
                        HomeNavigationRail(
                          selectedIndex: _selectedTabIndex,
                          onDestinationSelected: _handleTabChanged,
                        ),
                        const VerticalDivider(width: 1, thickness: 1),
                        Expanded(child: _buildActiveTabBody(context)),
                      ])
                    : _buildActiveTabBody(context),
              ),
              const AppDisclaimerFooter(),
            ],
          ),
          bottomNavigationBar: isDesktop
              ? null
              : HomeNavigationBar(
                  selectedIndex: _selectedTabIndex,
                  onDestinationSelected: _handleTabChanged,
                ),
        );
      },
    );
  }

  void _handleTabChanged(int index) {
    setState(() => _selectedTabIndex = index);
  }

  Widget _buildActiveTabBody(BuildContext context) {
    switch (_selectedTabIndex) {
      case TransmitConstants.tabTransmit:
        return TransmitTab(
          abbreviations: _abbreviationRepo.entries,
          visualState: _txVisualState,
          onTransmit: _handleTransmitSequence,
          onStopTransmit: () => unawaited(_transmitter.stop()),
          onExportWav: (Uint8List wavBytes) => unawaited(
            _exportBytesWithPicker(
              bytes: wavBytes,
              fileName: AudioConstants.transmitWavFileName,
              mimeType: AudioConstants.wavMimeType,
              dialogTitle: UiStrings.exportTransmitWavButton,
            ),
          ),
          onCopyText: _handleCopyText,
          onShowMessage: _showMessage,
          onConvertToKana: _translationService.convertJapaneseToKatakana,
        );
      case TransmitConstants.tabConversation:
        return _buildConversationTab();
      case TransmitConstants.tabAbbreviations:
        return _buildAbbreviationsTab(context);
      case TransmitConstants.tabAnalyze:
      default:
        return AnalyzeTab(
          controller: _analyzeController,
          abbreviations: _abbreviationRepo.entries,
          playbackSnapshot: _playbackSnapshot,
          onCopyText: _handleCopyText,
          onExportBytes: _exportBytesWithPicker,
        );
    }
  }

  Widget _buildConversationTab() {
    final ConversationController c = _conversationController;
    return ConversationTab(
      messages: c.messages,
      language: c.language,
      userLanguage: c.translationSettings.userLanguage,
      autoAbbreviate: c.autoAbbreviate,
      autoCommitSilence: c.autoCommitSilence,
      autoSendTranslatedTx: c.translationSettings.autoSendTranslatedTx,
      supportsOfflineModels: _translationService.supportsOfflineModels,
      silenceTimeoutSec: TransmitConstants.defaultSilenceCommitSec,
      isRecording: c.isRecordingMic,
      isTranslatingTx: c.isTranslatingTx,
      hasTxPreview: c.hasTxPreview,
      micLevel: c.micLevel,
      visualState: _txVisualState,
      composerController: c.composerController,
      txPreviewController: c.txPreviewController,
      txPreviewEngine: c.txPreviewEngine,
      txPreviewUnencodableChars: c.txPreviewUnencodableChars,
      onLanguageChanged: c.setLanguage,
      onUserLanguageChanged: (lang) => unawaited(c.setUserLanguage(lang)),
      onAutoAbbreviateChanged: c.setAutoAbbreviate,
      onAutoCommitChanged: c.setAutoCommitSilence,
      onAutoSendTranslatedTxChanged: (val) =>
          unawaited(c.setAutoSendTranslatedTx(val)),
      onManageOfflineModels: () => unawaited(_handleManageOfflineModels()),
      onTranslateTxPreview: () => unawaited(c.translateTxPreview()),
      onClearTxPreview: c.clearTxPreview,
      onTxPreviewChanged: c.handleTxPreviewChanged,
      onRetryReceiveTranslation: (msg) =>
          unawaited(c.translateReceivedMessage(msg)),
      onToggleMic: () => unawaited(c.toggleMic()),
      onReceiveFile: () => unawaited(c.receiveFile()),
      onSendMessage: () => unawaited(c.sendMessage()),
      onStopTransmit: () => unawaited(_transmitter.stop()),
      onReplayMessage: (msg) => unawaited(c.replayMessage(msg)),
      onInspectWaveform: (AnalysisResult rxResult, int blockIndex) {
        _analyzeController.inspectExternalResult(rxResult, blockIndex);
        setState(() => _selectedTabIndex = TransmitConstants.tabAnalyze);
      },
      onClearHistory: c.clearHistory,
      demoOptions: kDebugMode ? _analyzeController.demoOptions : const [],
      onReceiveDemoSample: kDebugMode
          ? (option) => unawaited(c.receiveDemoSample(option))
          : null,
    );
  }

  Widget _buildAbbreviationsTab(BuildContext context) {
    return AbbreviationsTab(
      entries: _abbreviationRepo.entries,
      onAdd: ({
        required MorseLanguage language,
        required String code,
        required String expansion,
        required List<String> aliases,
      }) async {
        await _abbreviationRepo.addEntry(
          language: language,
          code: code,
          expansion: expansion,
          aliases: aliases,
        );
        if (mounted) {
          setState(() {});
        }
      },
      onUpdate: (AbbreviationEntry updated) async {
        await _abbreviationRepo.updateEntry(updated);
        if (mounted) {
          setState(() {});
        }
      },
      onDelete: (String id) => _handleDeleteAbbreviation(context, id),
      onResetDefaults: () async {
        await _abbreviationRepo.resetToDefaults();
        if (mounted) {
          setState(() {});
        }
      },
      onImportJson: _handleImportAbbreviationsJson,
      onExportJson: _handleExportAbbreviationsJson,
    );
  }

  Future<void> _handleDeleteAbbreviation(
    BuildContext context,
    String id,
  ) async {
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    final String deletedPrefix = context.tr(UiStrings.deletedAbbrevPrefix);
    final String undoLabel = context.tr(UiStrings.undoButton);
    AbbreviationEntry? removed;
    for (final AbbreviationEntry entry in _abbreviationRepo.entries) {
      if (entry.id == id) {
        removed = entry;
        break;
      }
    }
    await _abbreviationRepo.deleteEntry(id);
    if (!mounted) {
      return;
    }
    setState(() {});
    if (removed != null) {
      final AbbreviationEntry snapshot = removed;
      messenger.showSnackBar(
        SnackBar(
          content: Text('$deletedPrefix${snapshot.code}'),
          action: SnackBarAction(
            label: undoLabel,
            onPressed: () => unawaited(_restoreAbbreviation(snapshot)),
          ),
        ),
      );
    }
  }

  Future<void> _restoreAbbreviation(AbbreviationEntry entry) async {
    await _abbreviationRepo.addEntry(
      language: entry.language,
      code: entry.code,
      expansion: entry.expansion,
      aliases: entry.aliases,
    );
    if (mounted) {
      setState(() {});
    }
  }

  Future<void> _handleTransmitSequence(EncodedMorseSequence sequence) async {
    try {
      await _transmitter.transmit(sequence);
    } catch (error) {
      _showMessage('${UiStrings.errorAudioPlaybackPrefix}$error');
    }
  }

  Future<void> _handleManageOfflineModels() async {
    if (!mounted) {
      return;
    }
    await showDialog<void>(
      context: context,
      builder: (BuildContext context) => OfflineModelsDialog(
        translationService: _translationService,
        onShowMessage: _showMessage,
      ),
    );
  }

  Future<void> _handleImportAbbreviationsJson() async {
    final List<PlatformFile> picked = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const <String>[AudioConstants.jsonExtension],
    );
    if (picked.isEmpty) return;
    try {
      final Uint8List bytes = await picked.first.readAsBytes();
      final int count = await _abbreviationRepo.importJson(utf8.decode(bytes));
      if (mounted) {
        setState(() {});
        _showMessage('${UiStrings.abbrevImportedPrefix}$count');
      }
    } catch (error) {
      _showMessage(AnalyzeController.formatError(error));
    }
  }

  Future<void> _handleExportAbbreviationsJson() async {
    final Uint8List bytes =
        Uint8List.fromList(utf8.encode(_abbreviationRepo.exportJson()));
    await _exportBytesWithPicker(
      bytes: bytes,
      fileName: AudioConstants.abbreviationsExportFileName,
      mimeType: AudioConstants.jsonMimeType,
      dialogTitle: UiStrings.exportAbbrevJsonButton,
    );
  }

  Future<void> _exportBytesWithPicker({
    required Uint8List bytes,
    required String fileName,
    required String mimeType,
    required String dialogTitle,
  }) async {
    final Uri? savedUri = await FilePicker.saveFile(
      dialogTitle: dialogTitle, fileName: fileName,
      bytes: bytes, mimeType: mimeType,
    );
    if (savedUri != null) _showMessage('${UiStrings.audioExportedPrefix}$savedUri');
  }

  void _handleCopyText(String text) {
    unawaited(Clipboard.setData(ClipboardData(text: text)));
    _showMessage(UiStrings.copiedNotification);
  }

  void _showMessage(String message) {
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(context.tr(message)),
        duration: const Duration(seconds: AppConstants.snackbarDurationSecInt),
      ),
    );
  }
}
