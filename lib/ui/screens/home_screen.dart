import 'dart:async';
import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../constants/app_constants.dart';
import '../../constants/audio_constants.dart';
import '../../constants/transmit_constants.dart';
import '../../constants/ui_strings.dart';
import '../../models/abbreviation_entry.dart';
import '../../models/abbreviation_transform_result.dart';
import '../../models/analysis_result.dart';
import '../../models/audio_buffer.dart';
import '../../models/encoded_morse_sequence.dart';
import '../../models/morse_block_result.dart';
import '../../models/morse_language.dart';
import '../../services/analysis_pipeline.dart';
import '../../services/audio/audio_loader.dart';
import '../../services/audio/audio_playback_service.dart';
import '../../services/audio/mic_recorder_service.dart';
import '../../services/audio/morse_transmitter.dart';
import '../../services/morse/abbreviation_repository.dart';
import '../../services/morse/abbreviation_service.dart';
import '../../services/platform_io.dart';
import '../../services/translation/conversation_translation_service.dart';
import '../../services/translation/translation_settings_repository.dart';
import '../controllers/analyze_controller.dart';
import '../controllers/conversation_controller.dart';
import '../theme/app_l10n.dart';
import '../widgets/abbreviations_tab.dart';
import '../widgets/advanced_params_panel.dart';
import '../widgets/conversation_tab.dart';
import '../widgets/detected_blocks_panel.dart';
import '../widgets/input_source_panel.dart';
import '../widgets/morse_result_card.dart';
import '../widgets/offline_models_dialog.dart';
import '../widgets/pulse_timing_table.dart';
import '../widgets/signal_charts_panel.dart';
import '../widgets/transmit_tab.dart';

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

  @override
  void initState() {
    super.initState();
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

    _playbackSub = _playbackService.stream.listen((PlaybackSnapshot snap) {
      if (mounted) {
        setState(() {
          _playbackSnapshot = snap;
        });
      }
    });
    _txSub = _transmitter.stream.listen((TransmitVisualState state) {
      if (mounted) {
        setState(() {
          _txVisualState = state;
        });
      }
    });

    unawaited(PlatformIo.cleanupTempSessions());
    unawaited(_loadAbbreviations());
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
    unawaited(_playbackSub?.cancel());
    unawaited(_txSub?.cancel());
    _analyzeController
      ..removeListener(_onControllerChanged)
      ..dispose();
    _conversationController
      ..removeListener(_onControllerChanged)
      ..dispose();
    unawaited(_transmitter.dispose());
    if (_ownsMic) {
      unawaited(_micRecorder.dispose());
    }
    if (_ownsTranslationService) {
      unawaited(_translationService.dispose());
    }
    if (_ownsPlayback) {
      unawaited(_playbackService.dispose());
    }
    if (_ownsLoader) {
      _audioLoader.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints rootConstraints) {
        final bool isDesktop =
            rootConstraints.maxWidth >= AppConstants.desktopBreakpoint;

        return Scaffold(
          appBar: AppBar(
            title: Text(
              context.tr(UiStrings.appTitle),
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            actions: <Widget>[
              if (_selectedTabIndex == TransmitConstants.tabAnalyze &&
                  _analyzeController.result != null)
                IconButton(
                  onPressed: () => unawaited(
                    _analyzeController.exportJsonReport(
                      _abbreviationRepo.entries,
                      _exportBytesWithPicker,
                    ),
                  ),
                  icon: const Icon(Icons.data_object),
                  tooltip: context.tr(UiStrings.exportJsonTooltip),
                ),
              if (widget.onToggleLocale != null)
                IconButton(
                  onPressed: widget.onToggleLocale,
                  icon: const Icon(Icons.language),
                  tooltip: context.tr(UiStrings.toggleLanguageTooltip),
                ),
              IconButton(
                onPressed: widget.onToggleTheme,
                icon: Icon(
                  widget.isDarkMode ? Icons.light_mode : Icons.dark_mode,
                ),
                tooltip: context.tr(UiStrings.toggleThemeTooltip),
              ),
              const SizedBox(width: AppConstants.spacingXs),
            ],
          ),
          body: isDesktop
              ? Row(
                  children: <Widget>[
                    NavigationRail(
                      selectedIndex: _selectedTabIndex,
                      labelType: NavigationRailLabelType.all,
                      onDestinationSelected: _handleTabChanged,
                      destinations: <NavigationRailDestination>[
                        NavigationRailDestination(
                          icon: const Icon(Icons.graphic_eq_outlined),
                          selectedIcon: const Icon(Icons.graphic_eq),
                          label: Text(context.tr(UiStrings.tabAnalyze)),
                        ),
                        NavigationRailDestination(
                          icon: const Icon(Icons.podcasts_outlined),
                          selectedIcon: const Icon(Icons.podcasts),
                          label: Text(context.tr(UiStrings.tabTransmit)),
                        ),
                        NavigationRailDestination(
                          icon: const Icon(Icons.forum_outlined),
                          selectedIcon: const Icon(Icons.forum),
                          label: Text(context.tr(UiStrings.tabConversation)),
                        ),
                        NavigationRailDestination(
                          icon: const Icon(Icons.menu_book_outlined),
                          selectedIcon: const Icon(Icons.menu_book),
                          label: Text(context.tr(UiStrings.tabAbbreviations)),
                        ),
                      ],
                    ),
                    const VerticalDivider(width: 1, thickness: 1),
                    Expanded(child: _buildActiveTabBody(context, theme)),
                  ],
                )
              : _buildActiveTabBody(context, theme),
          bottomNavigationBar: isDesktop
              ? null
              : NavigationBar(
                  selectedIndex: _selectedTabIndex,
                  onDestinationSelected: _handleTabChanged,
                  destinations: <NavigationDestination>[
                    NavigationDestination(
                      icon: const Icon(Icons.graphic_eq_outlined),
                      selectedIcon: const Icon(Icons.graphic_eq),
                      label: context.tr(UiStrings.tabAnalyze),
                    ),
                    NavigationDestination(
                      icon: const Icon(Icons.podcasts_outlined),
                      selectedIcon: const Icon(Icons.podcasts),
                      label: context.tr(UiStrings.tabTransmit),
                    ),
                    NavigationDestination(
                      icon: const Icon(Icons.forum_outlined),
                      selectedIcon: const Icon(Icons.forum),
                      label: context.tr(UiStrings.tabConversation),
                    ),
                    NavigationDestination(
                      icon: const Icon(Icons.menu_book_outlined),
                      selectedIcon: const Icon(Icons.menu_book),
                      label: context.tr(UiStrings.tabAbbreviations),
                    ),
                  ],
                ),
        );
      },
    );
  }

  void _handleTabChanged(int index) {
    setState(() {
      _selectedTabIndex = index;
    });
  }

  Widget _buildActiveTabBody(BuildContext context, ThemeData theme) {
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
        return ConversationTab(
          messages: _conversationController.messages,
          language: _conversationController.language,
          userLanguage: _conversationController.translationSettings.userLanguage,
          autoAbbreviate: _conversationController.autoAbbreviate,
          autoCommitSilence: _conversationController.autoCommitSilence,
          autoSendTranslatedTx:
              _conversationController.translationSettings.autoSendTranslatedTx,
          supportsOfflineModels: _translationService.supportsOfflineModels,
          silenceTimeoutSec: TransmitConstants.defaultSilenceCommitSec,
          isRecording: _conversationController.isRecordingMic,
          isTranslatingTx: _conversationController.isTranslatingTx,
          hasTxPreview: _conversationController.hasTxPreview,
          micLevel: _conversationController.micLevel,
          visualState: _txVisualState,
          composerController: _conversationController.composerController,
          txPreviewController: _conversationController.txPreviewController,
          txPreviewEngine: _conversationController.txPreviewEngine,
          txPreviewUnencodableChars:
              _conversationController.txPreviewUnencodableChars,
          onLanguageChanged: _conversationController.setLanguage,
          onUserLanguageChanged: (lang) =>
              unawaited(_conversationController.setUserLanguage(lang)),
          onAutoAbbreviateChanged: _conversationController.setAutoAbbreviate,
          onAutoCommitChanged: _conversationController.setAutoCommitSilence,
          onAutoSendTranslatedTxChanged: (val) =>
              unawaited(_conversationController.setAutoSendTranslatedTx(val)),
          onManageOfflineModels: () => unawaited(_handleManageOfflineModels()),
          onTranslateTxPreview: () =>
              unawaited(_conversationController.translateTxPreview()),
          onClearTxPreview: _conversationController.clearTxPreview,
          onTxPreviewChanged: _conversationController.handleTxPreviewChanged,
          onRetryReceiveTranslation: (msg) =>
              unawaited(_conversationController.translateReceivedMessage(msg)),
          onToggleMic: () => unawaited(_conversationController.toggleMic()),
          onReceiveFile: () => unawaited(_conversationController.receiveFile()),
          onSendMessage: () => unawaited(_conversationController.sendMessage()),
          onStopTransmit: () => unawaited(_transmitter.stop()),
          onReplayMessage: (msg) =>
              unawaited(_conversationController.replayMessage(msg)),
          onInspectWaveform: (AnalysisResult rxResult, int blockIndex) {
            _analyzeController.inspectExternalResult(rxResult, blockIndex);
            setState(() {
              _selectedTabIndex = TransmitConstants.tabAnalyze;
            });
          },
          onClearHistory: _conversationController.clearHistory,
          demoOptions:
              kDebugMode ? _analyzeController.demoOptions : const [],
          onReceiveDemoSample: kDebugMode
              ? (option) =>
                  unawaited(_conversationController.receiveDemoSample(option))
              : null,
        );
      case TransmitConstants.tabAbbreviations:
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
          onDelete: (String id) async {
            final ScaffoldMessengerState messenger =
                ScaffoldMessenger.of(context);
            final String deletedPrefix =
                context.tr(UiStrings.deletedAbbrevPrefix);
            final String undoLabel = context.tr(UiStrings.undoButton);
            AbbreviationEntry? removed;
            for (final AbbreviationEntry entry in _abbreviationRepo.entries) {
              if (entry.id == id) {
                removed = entry;
                break;
              }
            }
            await _abbreviationRepo.deleteEntry(id);
            if (mounted) {
              setState(() {});
              if (removed != null) {
                final AbbreviationEntry snapshot = removed;
                messenger.showSnackBar(
                  SnackBar(
                    content: Text('$deletedPrefix${snapshot.code}'),
                    action: SnackBarAction(
                      label: undoLabel,
                      onPressed: () => unawaited(
                        _restoreAbbreviation(snapshot),
                      ),
                    ),
                  ),
                );
              }
            }
          },
          onResetDefaults: () async {
            await _abbreviationRepo.resetToDefaults();
            if (mounted) {
              setState(() {});
            }
          },
          onImportJson: _handleImportAbbreviationsJson,
          onExportJson: _handleExportAbbreviationsJson,
        );
      case TransmitConstants.tabAnalyze:
      default:
        return _buildAnalyzeTab(context, theme);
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

  Widget _buildAnalyzeTab(BuildContext context, ThemeData theme) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          maxWidth: AppConstants.maxContentWidth,
        ),
        child: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            final bool isDesktop =
                constraints.maxWidth >= AppConstants.desktopBreakpoint;
            if (isDesktop) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  SizedBox(
                    width: AppConstants.sidebarWidth,
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(AppConstants.spacingSm),
                      child: _buildControlColumn(),
                    ),
                  ),
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(
                        0.0,
                        AppConstants.spacingSm,
                        AppConstants.spacingSm,
                        AppConstants.spacingSm,
                      ),
                      child: _buildResultsColumn(context, theme),
                    ),
                  ),
                ],
              );
            }
            return SingleChildScrollView(
              padding: const EdgeInsets.all(AppConstants.spacingSm),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  _buildControlColumn(),
                  const SizedBox(height: AppConstants.spacingMd),
                  _buildResultsColumn(context, theme),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildControlColumn() {
    final AnalyzeController c = _analyzeController;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        InputSourcePanel(
          mode: c.inputMode,
          selectedFileLabel: c.selectedFileLabel ?? c.selectedFilePath,
          urlController: c.urlController,
          clipStartController: c.clipStartController,
          clipDurationController: c.clipDurationController,
          isBusy: c.isBusy,
          onModeChanged: c.setInputMode,
          onPickFile: () => unawaited(c.pickFile()),
          onClearFile: c.clearSelectedFile,
          onAnalyze: () => unawaited(c.analyzeFromSource()),
          onLoadDemoSample: () => unawaited(c.loadDemoSample()),
          showDemoSelector: kDebugMode,
          demoOptions: c.demoOptions,
          selectedDemoId: c.selectedDemoId,
          onDemoSelected: c.setSelectedDemoId,
        ),
        const SizedBox(height: AppConstants.spacingSm),
        AdvancedParamsPanel(
          config: c.config,
          carrierController: c.carrierController,
          highPassController: c.highPassController,
          lowPassController: c.lowPassController,
          windowStartController: c.windowStartController,
          windowEndController: c.windowEndController,
          minPulseController: c.minPulseController,
          dashThresholdController: c.dashThresholdController,
          charGapController: c.charGapController,
          wordGapController: c.wordGapController,
          canReanalyze: c.cachedBuffer != null,
          hasPendingChanges: c.hasPendingChanges,
          isBusy: c.isBusy,
          onConfigChanged: c.updateConfig,
          onReanalyze: () => unawaited(c.reanalyze()),
          onResetDefaults: c.resetDefaults,
        ),
        if (c.errorMessage != null) ...<Widget>[
          const SizedBox(height: AppConstants.spacingSm),
          _buildErrorBanner(c.errorMessage!),
        ],
      ],
    );
  }

  Widget _buildResultsColumn(BuildContext context, ThemeData theme) {
    final AnalysisResult? result = _analyzeController.result;
    if (result == null) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(AppConstants.spacingXl),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Icon(
                Icons.waves,
                size: AppConstants.iconSizeLg,
                color: theme.colorScheme.primary,
              ),
              const SizedBox(height: AppConstants.spacingMd),
              Text(
                context.tr(UiStrings.emptyStateTitle),
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppConstants.spacingXs),
              Text(
                context.tr(UiStrings.emptyStateDescription),
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurface
                      .withValues(alpha: AppConstants.opacityMuted),
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    }

    final MorseBlockResult activeBlock =
        result.blockAt(_analyzeController.selectedBlockIndex);
    final List<AbbreviationEntry> activeAbbrevs = _abbreviationRepo.entries;
    final TextExpansionResult englishExpansion = AbbreviationService.expand(
      text: activeBlock.decodeResult.internationalGrouped,
      language: MorseLanguage.english,
      entries: activeAbbrevs,
    );
    final TextExpansionResult japaneseExpansion = AbbreviationService.expand(
      text: activeBlock.decodeResult.wabunComposed,
      language: MorseLanguage.japanese,
      entries: activeAbbrevs,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        DetectedBlocksPanel(
          result: result,
          selectedBlockIndex: _analyzeController.selectedBlockIndex,
          abbreviations: activeAbbrevs,
          playbackSnapshot: _playbackSnapshot,
          onSelectBlock: _analyzeController.selectBlock,
          onPlaySurrounding: (int index) =>
              unawaited(_analyzeController.playSurroundingBlock(index)),
          onPlayIsolated: (int index) =>
              unawaited(_analyzeController.playIsolatedBlock(index)),
          onStopAudio: () => unawaited(_analyzeController.stopAudio()),
          onCopyText: _handleCopyText,
        ),
        const SizedBox(height: AppConstants.spacingSm),
        MorseResultCard(
          block: activeBlock,
          sampleRateHz: result.sampleRateHz,
          totalBlockCount: result.blockCount,
          englishExpansion: englishExpansion,
          japaneseExpansion: japaneseExpansion,
          onCopyText: _handleCopyText,
        ),
        const SizedBox(height: AppConstants.spacingSm),
        SignalChartsPanel(
          block: activeBlock,
          playbackSnapshot: _playbackSnapshot,
          onPlaySurrounding: () => unawaited(_analyzeController.playSurrounding()),
          onPlayIsolated: () => unawaited(_analyzeController.playIsolated()),
          onStopAudio: () => unawaited(_analyzeController.stopAudio()),
          onSeek: (double seconds) =>
              unawaited(_analyzeController.seekPlayback(seconds)),
          onExportIsolatedWav: () => unawaited(
            _analyzeController.exportIsolatedWav(_exportBytesWithPicker),
          ),
        ),
        const SizedBox(height: AppConstants.spacingSm),
        PulseTimingTable(pulses: activeBlock.pulses),
      ],
    );
  }

  Widget _buildErrorBanner(String message) {
    final ThemeData theme = Theme.of(context);
    return Card(
      color: theme.colorScheme.errorContainer,
      child: Padding(
        padding: const EdgeInsets.all(AppConstants.spacingSm),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Icon(
              Icons.error_outline,
              color: theme.colorScheme.onErrorContainer,
              size: AppConstants.iconSizeMd,
            ),
            const SizedBox(width: AppConstants.spacingXs),
            Expanded(
              child: SelectableText(
                message,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onErrorContainer,
                ),
              ),
            ),
          ],
        ),
      ),
    );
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
    if (picked.isEmpty) {
      return;
    }
    try {
      final Uint8List bytes = await picked.first.readAsBytes();
      final int importedCount =
          await _abbreviationRepo.importJson(utf8.decode(bytes));
      if (mounted) {
        setState(() {});
        _showMessage('${UiStrings.abbrevImportedPrefix}$importedCount');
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
      dialogTitle: dialogTitle,
      fileName: fileName,
      bytes: bytes,
      mimeType: mimeType,
    );
    if (savedUri != null) {
      _showMessage('${UiStrings.audioExportedPrefix}${savedUri.toString()}');
    }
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
