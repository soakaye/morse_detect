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
import '../../constants/transmit_constants.dart';
import '../../constants/ui_strings.dart';
import '../../models/abbreviation_entry.dart';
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
import '../../services/translation/conversation_translation_service.dart';
import '../../services/translation/romaji_to_katakana.dart';
import '../../services/translation/translation_settings_repository.dart';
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

/// Main responsive 4-tab workbench for Morse signal analysis, transmission,
/// two-way QSO conversation, and abbreviation management.
class HomeScreen extends StatefulWidget {
  /// Creates a [HomeScreen].
  const HomeScreen({
    super.key,
    required this.isDarkMode,
    required this.onToggleTheme,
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

  /// Whether the dark color theme is currently active.
  final bool isDarkMode;

  /// Callback toggling between dark and light themes.
  final VoidCallback onToggleTheme;

  /// Optional injected audio loader (useful for tests).
  final AudioLoader? audioLoader;

  /// Optional injected analysis pipeline (useful for tests).
  final AnalysisPipeline? analysisPipeline;

  /// Optional injected audio playback service (useful for tests).
  final AudioPlaybackService? playbackService;

  /// Optional injected microphone recorder service (useful for tests).
  final MicRecorderService? micRecorderService;

  /// Optional injected abbreviation repository (useful for tests).
  final AbbreviationRepository? abbreviationRepository;

  /// Optional injected conversation translation service (useful for tests).
  final ConversationTranslationService? translationService;

  /// Optional injected translation settings repository (useful for tests).
  final TranslationSettingsRepository? translationSettingsRepository;

  /// Optional initial analysis result (useful for widget tests).
  final AnalysisResult? initialResult;

  /// Optional initial audio buffer (useful for widget tests).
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
  late final bool _ownsLoader;
  late final bool _ownsPlayback;
  late final bool _ownsMic;
  late final bool _ownsTranslationService;

  final TextEditingController _urlController = TextEditingController();
  final TextEditingController _clipStartController = TextEditingController();
  final TextEditingController _clipDurationController = TextEditingController();
  final TextEditingController _carrierController = TextEditingController();
  final TextEditingController _highPassController = TextEditingController();
  final TextEditingController _lowPassController = TextEditingController();
  final TextEditingController _windowStartController = TextEditingController();
  final TextEditingController _windowEndController = TextEditingController();
  final TextEditingController _minPulseController = TextEditingController(
    text: SignalConstants.defaultMinPulseMs
        .toStringAsFixed(MathConstants.decimalsZero),
  );
  final TextEditingController _dashThresholdController = TextEditingController(
    text: SignalConstants.defaultDashThresholdMs
        .toStringAsFixed(MathConstants.decimalsZero),
  );
  final TextEditingController _charGapController = TextEditingController(
    text: SignalConstants.defaultCharGapMs
        .toStringAsFixed(MathConstants.decimalsZero),
  );
  final TextEditingController _wordGapController = TextEditingController(
    text: SignalConstants.defaultWordGapMs
        .toStringAsFixed(MathConstants.decimalsZero),
  );
  final TextEditingController _composerController = TextEditingController();
  final TextEditingController _txPreviewController = TextEditingController();

  int _selectedTabIndex = TransmitConstants.tabAnalyze;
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

  MorseBlockResult? get _activeBlock => _result?.blockAt(_selectedBlockIndex);

  // Conversation tab state.
  MorseLanguage _conversationLanguage = MorseLanguage.english;
  TranslationSettings _translationSettings = const TranslationSettings();
  bool _conversationAutoAbbrev = true;
  bool _conversationAutoCommit = true;
  bool _isTranslatingTx = false;
  bool _hasTxPreview = false;
  String _txPreviewSourceText = '';
  TranslationEngine? _txPreviewEngine;
  List<String> _txPreviewUnencodableChars = const <String>[];
  final List<ConversationMessage> _conversationMessages =
      <ConversationMessage>[];
  double _micLevel = 0.0;
  bool _isRecordingMic = false;
  int _messageCounter = 0;

  PlaybackSnapshot _playbackSnapshot = const PlaybackSnapshot(
    activeTrack: PlaybackTrack.none,
    isPlaying: false,
    positionSeconds: 0.0,
  );
  TransmitVisualState _txVisualState = TransmitVisualState.idle;

  StreamSubscription<PlaybackSnapshot>? _playbackSub;
  StreamSubscription<TransmitVisualState>? _txSub;
  StreamSubscription<double>? _micLevelSub;
  StreamSubscription<AudioBuffer>? _micCommitSub;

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
    _translationSettings = _translationSettingsRepo.settings;
    _composerController.addListener(_handleComposerTextChanged);

    _cachedBuffer = widget.initialBuffer;
    _result = widget.initialResult;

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
    _micLevelSub = _micRecorder.levelStream.listen((double level) {
      if (mounted) {
        setState(() {
          _micLevel = level;
        });
      }
    });
    _micCommitSub = _micRecorder.autoCommitStream.listen((AudioBuffer buffer) {
      if (mounted) {
        setState(() {
          _isRecordingMic = false;
          _micLevel = 0.0;
        });
        unawaited(_decodeIncomingConversationBuffer(
          buffer,
          ReceiveSource.microphone,
        ));
      }
    });

    unawaited(_loadAbbreviations());
    unawaited(_loadTranslationSettings());
    if (kDebugMode) {
      unawaited(_loadDebugDemoAssets());
    }
  }

  Future<void> _loadDebugDemoAssets() async {
    try {
      final AssetManifest manifest =
          await AssetManifest.loadFromAssetBundle(rootBundle);
      final List<String> assetPaths = manifest
          .listAssets()
          .where((String path) {
            if (!path.startsWith(AudioConstants.demoAssetDirectoryPrefix)) {
              return false;
            }
            final int dotIdx = path.lastIndexOf(AudioConstants.extensionDot);
            if (dotIdx < 0 || dotIdx == path.length - MathConstants.intOne) {
              return false;
            }
            final String ext =
                path.substring(dotIdx + MathConstants.intOne).toLowerCase();
            return AudioConstants.supportedExtensions.contains(ext);
          })
          .toList()
        ..sort();
      if (!mounted || assetPaths.isEmpty) {
        return;
      }
      setState(() {
        _demoOptions = <DemoSampleOption>[
          ...DemoSampleOption.builtInOptions,
          ...assetPaths.map(DemoSampleOption.fromAssetPath),
        ];
      });
    } catch (_) {
      // Keep built-in synthetic demo options if the asset manifest is unavailable.
    }
  }

  Future<void> _loadAbbreviations() async {
    await _abbreviationRepo.load();
    if (mounted) {
      setState(() {});
    }
  }

  Future<void> _loadTranslationSettings() async {
    await _translationSettingsRepo.load();
    if (mounted) {
      setState(() {
        _translationSettings = _translationSettingsRepo.settings;
      });
    }
  }

  void _handleComposerTextChanged() {
    if (_hasTxPreview && _composerController.text.trim() != _txPreviewSourceText) {
      if (mounted) {
        setState(_clearTxPreviewState);
      }
    }
  }

  void _clearTxPreviewState() {
    _hasTxPreview = false;
    _txPreviewSourceText = '';
    _txPreviewEngine = null;
    _txPreviewUnencodableChars = const <String>[];
    _txPreviewController.clear();
  }

  @override
  void dispose() {
    unawaited(_playbackSub?.cancel());
    unawaited(_txSub?.cancel());
    unawaited(_micLevelSub?.cancel());
    unawaited(_micCommitSub?.cancel());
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
    _urlController.dispose();
    _clipStartController.dispose();
    _clipDurationController.dispose();
    _carrierController.dispose();
    _highPassController.dispose();
    _lowPassController.dispose();
    _windowStartController.dispose();
    _windowEndController.dispose();
    _minPulseController.dispose();
    _dashThresholdController.dispose();
    _charGapController.dispose();
    _wordGapController.dispose();
    _composerController.removeListener(_handleComposerTextChanged);
    _composerController.dispose();
    _txPreviewController.dispose();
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
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  UiStrings.appTitle,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  UiStrings.appSubtitle,
                  maxLines: AppConstants.maxLinesSingle,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurface
                        .withValues(alpha: AppConstants.opacityMuted),
                  ),
                ),
              ],
            ),
            actions: <Widget>[
              if (_selectedTabIndex == TransmitConstants.tabAnalyze &&
                  _result != null)
                IconButton(
                  onPressed: _handleExportJson,
                  icon: const Icon(Icons.data_object),
                  tooltip: UiStrings.exportJsonTooltip,
                ),
              IconButton(
                onPressed: widget.onToggleTheme,
                icon: Icon(
                  widget.isDarkMode ? Icons.light_mode : Icons.dark_mode,
                ),
                tooltip: UiStrings.toggleThemeTooltip,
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
                      destinations: const <NavigationRailDestination>[
                        NavigationRailDestination(
                          icon: Icon(Icons.graphic_eq_outlined),
                          selectedIcon: Icon(Icons.graphic_eq),
                          label: Text(UiStrings.tabAnalyze),
                        ),
                        NavigationRailDestination(
                          icon: Icon(Icons.podcasts_outlined),
                          selectedIcon: Icon(Icons.podcasts),
                          label: Text(UiStrings.tabTransmit),
                        ),
                        NavigationRailDestination(
                          icon: Icon(Icons.forum_outlined),
                          selectedIcon: Icon(Icons.forum),
                          label: Text(UiStrings.tabConversation),
                        ),
                        NavigationRailDestination(
                          icon: Icon(Icons.menu_book_outlined),
                          selectedIcon: Icon(Icons.menu_book),
                          label: Text(UiStrings.tabAbbreviations),
                        ),
                      ],
                    ),
                    const VerticalDivider(
                      width: AppConstants.borderWidthThin,
                      thickness: AppConstants.borderWidthThin,
                    ),
                    Expanded(child: _buildActiveTabBody(theme)),
                  ],
                )
              : _buildActiveTabBody(theme),
          bottomNavigationBar: isDesktop
              ? null
              : NavigationBar(
                  selectedIndex: _selectedTabIndex,
                  onDestinationSelected: _handleTabChanged,
                  destinations: const <NavigationDestination>[
                    NavigationDestination(
                      icon: Icon(Icons.graphic_eq_outlined),
                      selectedIcon: Icon(Icons.graphic_eq),
                      label: UiStrings.tabAnalyze,
                    ),
                    NavigationDestination(
                      icon: Icon(Icons.podcasts_outlined),
                      selectedIcon: Icon(Icons.podcasts),
                      label: UiStrings.tabTransmit,
                    ),
                    NavigationDestination(
                      icon: Icon(Icons.forum_outlined),
                      selectedIcon: Icon(Icons.forum),
                      label: UiStrings.tabConversation,
                    ),
                    NavigationDestination(
                      icon: Icon(Icons.menu_book_outlined),
                      selectedIcon: Icon(Icons.menu_book),
                      label: UiStrings.tabAbbreviations,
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

  Widget _buildActiveTabBody(ThemeData theme) {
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
          messages: _conversationMessages,
          language: _conversationLanguage,
          userLanguage: _translationSettings.userLanguage,
          autoAbbreviate: _conversationAutoAbbrev,
          autoCommitSilence: _conversationAutoCommit,
          autoSendTranslatedTx: _translationSettings.autoSendTranslatedTx,
          supportsOfflineModels: _translationService.supportsOfflineModels,
          silenceTimeoutSec: TransmitConstants.defaultSilenceCommitSec,
          isRecording: _isRecordingMic,
          isTranslatingTx: _isTranslatingTx,
          hasTxPreview: _hasTxPreview,
          micLevel: _micLevel,
          visualState: _txVisualState,
          composerController: _composerController,
          txPreviewController: _txPreviewController,
          txPreviewEngine: _txPreviewEngine,
          txPreviewUnencodableChars: _txPreviewUnencodableChars,
          onLanguageChanged: (MorseLanguage lang) {
            setState(() {
              _conversationLanguage = lang;
              _clearTxPreviewState();
            });
          },
          onUserLanguageChanged: (TranslationLanguage lang) {
            unawaited(_handleUserLanguageChanged(lang));
          },
          onAutoAbbreviateChanged: (bool val) {
            setState(() {
              _conversationAutoAbbrev = val;
            });
          },
          onAutoCommitChanged: (bool val) {
            setState(() {
              _conversationAutoCommit = val;
            });
          },
          onAutoSendTranslatedTxChanged: (bool val) {
            unawaited(_handleAutoSendTranslatedTxChanged(val));
          },
          onManageOfflineModels: () => unawaited(_handleManageOfflineModels()),
          onTranslateTxPreview: () => unawaited(_handleTranslateTxPreview()),
          onClearTxPreview: () {
            setState(_clearTxPreviewState);
          },
          onTxPreviewChanged: _handleTxPreviewChanged,
          onRetryReceiveTranslation: (ConversationMessage msg) =>
              unawaited(_translateReceivedMessage(msg)),
          onToggleMic: () => unawaited(_handleToggleConversationMic()),
          onReceiveFile: () => unawaited(_handleConversationReceiveFile()),
          onSendMessage: () => unawaited(_handleConversationSend()),
          onStopTransmit: () => unawaited(_transmitter.stop()),
          onReplayMessage: (ConversationMessage msg) =>
              unawaited(_handleReplayConversationMessage(msg)),
          onInspectWaveform: (AnalysisResult rxResult, int blockIndex) {
            setState(() {
              _result = rxResult;
              _selectedBlockIndex = blockIndex;
              _selectedTabIndex = TransmitConstants.tabAnalyze;
            });
          },
          onClearHistory: () {
            setState(() {
              _conversationMessages.clear();
            });
          },
          demoOptions:
              kDebugMode ? _demoOptions : const <DemoSampleOption>[],
          onReceiveDemoSample: kDebugMode
              ? (DemoSampleOption option) =>
                  unawaited(_handleConversationReceiveDemoSample(option))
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
              _showMessage(UiStrings.abbrevSavedNotice);
            }
          },
          onUpdate: (AbbreviationEntry updated) async {
            await _abbreviationRepo.updateEntry(updated);
            if (mounted) {
              setState(() {});
              _showMessage(UiStrings.abbrevSavedNotice);
            }
          },
          onDelete: (String id) async {
            await _abbreviationRepo.deleteEntry(id);
            if (mounted) {
              setState(() {});
              _showMessage(UiStrings.abbrevSavedNotice);
            }
          },
          onResetDefaults: () async {
            await _abbreviationRepo.resetToDefaults();
            if (mounted) {
              setState(() {});
              _showMessage(UiStrings.abbrevResetNotice);
            }
          },
          onImportJson: _handleImportAbbreviationsJson,
          onExportJson: _handleExportAbbreviationsJson,
        );
      case TransmitConstants.tabAnalyze:
      default:
        return _buildAnalyzeTab(theme);
    }
  }

  Widget _buildAnalyzeTab(ThemeData theme) {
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
              return Padding(
                padding: const EdgeInsets.all(AppConstants.spacingMd),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    SizedBox(
                      width: AppConstants.sidebarWidth,
                      child: SingleChildScrollView(
                        child: _buildControlColumn(),
                      ),
                    ),
                    const SizedBox(width: AppConstants.spacingMd),
                    Expanded(
                      child: SingleChildScrollView(
                        child: _buildResultsColumn(theme),
                      ),
                    ),
                  ],
                ),
              );
            }
            return SingleChildScrollView(
              padding: const EdgeInsets.all(AppConstants.spacingSm),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  _buildControlColumn(),
                  const SizedBox(height: AppConstants.spacingMd),
                  _buildResultsColumn(theme),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildControlColumn() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        InputSourcePanel(
          mode: _inputMode,
          selectedFileLabel: _selectedFileLabel ?? _selectedFilePath,
          urlController: _urlController,
          clipStartController: _clipStartController,
          clipDurationController: _clipDurationController,
          isBusy: _isBusy,
          onModeChanged: (InputSourceMode nextMode) {
            setState(() {
              _inputMode = nextMode;
              _errorMessage = null;
            });
          },
          onPickFile: _handlePickFile,
          onAnalyze: _handleAnalyzeFromSource,
          onLoadDemoSample: _handleLoadDemoSample,
          showDemoSelector: kDebugMode,
          demoOptions: _demoOptions,
          selectedDemoId: _selectedDemoId,
          onDemoSelected: (String nextDemoId) {
            setState(() {
              _selectedDemoId = nextDemoId;
            });
          },
        ),
        const SizedBox(height: AppConstants.spacingSm),
        AdvancedParamsPanel(
          config: _config,
          carrierController: _carrierController,
          highPassController: _highPassController,
          lowPassController: _lowPassController,
          windowStartController: _windowStartController,
          windowEndController: _windowEndController,
          minPulseController: _minPulseController,
          dashThresholdController: _dashThresholdController,
          charGapController: _charGapController,
          wordGapController: _wordGapController,
          canReanalyze: _cachedBuffer != null,
          isBusy: _isBusy,
          onConfigChanged: (AnalysisConfig nextConfig) {
            setState(() {
              _config = nextConfig;
            });
          },
          onReanalyze: _handleReanalyze,
          onResetDefaults: _handleResetDefaults,
        ),
        if (_errorMessage != null) ...<Widget>[
          const SizedBox(height: AppConstants.spacingSm),
          _buildErrorBanner(_errorMessage!),
        ],
      ],
    );
  }

  Widget _buildResultsColumn(ThemeData theme) {
    final AnalysisResult? result = _result;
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
                UiStrings.emptyStateTitle,
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppConstants.spacingXs),
              Text(
                UiStrings.emptyStateDescription,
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

    final MorseBlockResult activeBlock = result.blockAt(_selectedBlockIndex);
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
          selectedBlockIndex: _selectedBlockIndex,
          abbreviations: activeAbbrevs,
          onSelectBlock: (int nextIndex) {
            unawaited(_playbackService.stop());
            setState(() {
              _selectedBlockIndex = nextIndex;
            });
          },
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
          onPlaySurrounding: _handlePlaySurrounding,
          onPlayIsolated: _handlePlayIsolated,
          onStopAudio: _handleStopAudio,
          onExportIsolatedWav: _handleExportIsolatedWav,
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

  Future<void> _handleToggleConversationMic() async {
    if (_isRecordingMic) {
      final AudioBuffer buffer = await _micRecorder.stopAndCollect();
      if (mounted) {
        setState(() {
          _isRecordingMic = false;
          _micLevel = 0.0;
        });
      }
      await _decodeIncomingConversationBuffer(buffer, ReceiveSource.microphone);
      return;
    }

    try {
      await _transmitter.stop();
      await _micRecorder.startListening(
        autoCommitEnabled: _conversationAutoCommit,
        silenceTimeoutSec: TransmitConstants.defaultSilenceCommitSec,
      );
      if (mounted) {
        setState(() {
          _isRecordingMic = true;
        });
      }
    } catch (error) {
      _showMessage('${UiStrings.errorMicCaptureFailedPrefix}$error');
    }
  }

  Future<void> _handleConversationReceiveFile() async {
    final List<PlatformFile> picked = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: AudioConstants.supportedExtensions,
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
        buffer = await _audioLoader.loadFromBytes(
          bytes: bytes,
          sourceLabel: file.name,
        );
      } else {
        buffer = await _audioLoader.loadFromFile(filePath: nativePath);
      }
      await _decodeIncomingConversationBuffer(buffer, ReceiveSource.audioFile);
    } catch (error) {
      _showMessage(_formatError(error));
    }
  }

  Future<void> _handleConversationReceiveDemoSample(
    DemoSampleOption option,
  ) async {
    try {
      final AudioBuffer buffer = await _loadDemoBuffer(option);
      await _decodeIncomingConversationBuffer(
        buffer,
        ReceiveSource.demo,
        languageOverride: option.preferredLanguage,
      );
    } catch (error) {
      _showMessage(_formatError(error));
    }
  }

  Future<void> _decodeIncomingConversationBuffer(
    AudioBuffer buffer,
    ReceiveSource source, {
    MorseLanguage? languageOverride,
  }) async {
    if (buffer.samples.length < SignalConstants.minAnalysisSamples) {
      _showMessage(UiStrings.errorMicTooShort);
      return;
    }
    try {
      final MorseLanguage effectiveLanguage =
          languageOverride ?? _conversationLanguage;
      final AnalysisResult rxResult = await _pipeline.analyze(
        buffer: buffer,
        config: _buildEffectiveConfig(),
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
          entries: _abbreviationRepo.entries,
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

        _messageCounter += MathConstants.intOne;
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

      if (mounted) {
        setState(() {
          _conversationMessages.addAll(incomingMessages);
        });
      }

      if (shouldTranslateRx) {
        for (final ConversationMessage msg in incomingMessages) {
          if (msg.isTranslating) {
            unawaited(_translateReceivedMessage(msg));
          }
        }
      }
    } catch (error) {
      _showMessage(_formatError(error));
    }
  }

  Future<void> _handleUserLanguageChanged(TranslationLanguage lang) async {
    final TranslationSettings next =
        _translationSettings.copyWith(userLanguage: lang);
    setState(() {
      _translationSettings = next;
      _clearTxPreviewState();
    });
    await _translationSettingsRepo.save(next);
  }

  Future<void> _handleAutoSendTranslatedTxChanged(bool enabled) async {
    final TranslationSettings next =
        _translationSettings.copyWith(autoSendTranslatedTx: enabled);
    setState(() {
      _translationSettings = next;
    });
    await _translationSettingsRepo.save(next);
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

  void _handleTxPreviewChanged(String value) {
    if (_conversationLanguage != MorseLanguage.japanese) {
      return;
    }
    setState(() {
      _txPreviewUnencodableChars =
          RomajiToKatakana.findUnencodableWabunChars(value);
    });
  }

  Future<void> _translateReceivedMessage(ConversationMessage target) async {
    final int initialIdx = _conversationMessages
        .indexWhere((ConversationMessage m) => m.id == target.id);
    if (initialIdx != MathConstants.intMinusOne && mounted) {
      setState(() {
        _conversationMessages[initialIdx] =
            _conversationMessages[initialIdx].copyWith(
          isTranslating: true,
          clearTranslationError: true,
        );
      });
    }

    try {
      final TranslationResult translated =
          await _translationService.translateForReceive(
        text: target.expandedSentence,
        morseLanguage: target.language,
        userLanguage: _translationSettings.userLanguage,
      );
      if (!mounted) {
        return;
      }
      final int idx = _conversationMessages
          .indexWhere((ConversationMessage m) => m.id == target.id);
      if (idx == MathConstants.intMinusOne) {
        return;
      }
      setState(() {
        _conversationMessages[idx] = _conversationMessages[idx].copyWith(
          translatedText: translated.translatedText,
          translatedLanguage: translated.targetLanguage,
          translationEngine: translated.engine,
          isTranslating: false,
          clearTranslationError: true,
        );
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      final int idx = _conversationMessages
          .indexWhere((ConversationMessage m) => m.id == target.id);
      if (idx == MathConstants.intMinusOne) {
        return;
      }
      setState(() {
        _conversationMessages[idx] = _conversationMessages[idx].copyWith(
          isTranslating: false,
          translationError: _formatError(error),
        );
      });
    }
  }

  Future<void> _handleTranslateTxPreview() async {
    final String text = _composerController.text.trim();
    if (text.isEmpty) {
      _showMessage(UiStrings.errorEmptyTransmitText);
      return;
    }

    setState(() {
      _isTranslatingTx = true;
    });

    try {
      final TranslationResult result =
          await _translationService.translateForTransmit(
        text: text,
        userLanguage: _translationSettings.userLanguage,
        morseLanguage: _conversationLanguage,
      );
      if (!mounted) {
        return;
      }
      final String previewText = result.morseReadyText ?? result.translatedText;
      setState(() {
        _isTranslatingTx = false;
        _hasTxPreview = true;
        _txPreviewSourceText = text;
        _txPreviewController.text = previewText;
        _txPreviewEngine = result.engine;
        _txPreviewUnencodableChars = result.unencodableWabunChars;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _isTranslatingTx = false;
      });
      _showMessage('${UiStrings.translationFailedPrefix}${_formatError(error)}');
    }
  }

  Future<void> _handleConversationSend() async {
    final String composerText = _composerController.text.trim();
    if (composerText.isEmpty && !_hasTxPreview) {
      _showMessage(UiStrings.errorEmptyTransmitText);
      return;
    }

    // Case 1: User already has a TX translation preview matching the composer.
    if (_hasTxPreview &&
        (composerText == _txPreviewSourceText || composerText.isEmpty)) {
      final String cwText = _txPreviewController.text.trim();
      if (cwText.isEmpty) {
        _showMessage(UiStrings.errorEmptyTransmitText);
        return;
      }
      await _encodeAndSendConversationMessage(
        cwText: cwText,
        originalInputText:
            composerText.isNotEmpty ? composerText : _txPreviewSourceText,
        engine: _txPreviewEngine,
      );
      return;
    }

    final TranslationLanguage userLang = _translationSettings.userLanguage;
    final bool isTranslationActive = userLang.isEnabled &&
        userLang !=
            TranslationLanguageX.fromMorseLanguage(_conversationLanguage);

    // Case 2: Translation active between user's language and Morse language.
    if (isTranslationActive) {
      if (!_translationSettings.autoSendTranslatedTx) {
        await _handleTranslateTxPreview();
        return;
      }
      setState(() {
        _isTranslatingTx = true;
      });
      try {
        final TranslationResult result =
            await _translationService.translateForTransmit(
          text: composerText,
          userLanguage: userLang,
          morseLanguage: _conversationLanguage,
        );
        if (!mounted) {
          return;
        }
        final String readyText =
            (result.morseReadyText ?? result.translatedText).trim();
        if (result.hasUnencodableWabunChars) {
          setState(() {
            _isTranslatingTx = false;
            _hasTxPreview = true;
            _txPreviewSourceText = composerText;
            _txPreviewController.text = readyText;
            _txPreviewEngine = result.engine;
            _txPreviewUnencodableChars = result.unencodableWabunChars;
          });
          return;
        }
        setState(() {
          _isTranslatingTx = false;
        });
        await _encodeAndSendConversationMessage(
          cwText: readyText,
          originalInputText: composerText,
          engine: result.engine,
        );
      } catch (error) {
        if (!mounted) {
          return;
        }
        setState(() {
          _isTranslatingTx = false;
        });
        _showMessage(
          '${UiStrings.translationFailedPrefix}${_formatError(error)}',
        );
      }
      return;
    }

    // Case 3: Direct Japanese mixed Kanji-Kana input when translation is off or same language.
    if (_conversationLanguage == MorseLanguage.japanese &&
        RomajiToKatakana.containsKanji(composerText)) {
      setState(() {
        _isTranslatingTx = true;
      });
      try {
        final TranslationResult result =
            await _translationService.convertJapaneseToKatakana(composerText);
        if (!mounted) {
          return;
        }
        final String readyText =
            (result.morseReadyText ?? result.translatedText).trim();
        if (result.hasUnencodableWabunChars) {
          setState(() {
            _isTranslatingTx = false;
            _hasTxPreview = true;
            _txPreviewSourceText = composerText;
            _txPreviewController.text = readyText;
            _txPreviewEngine = result.engine;
            _txPreviewUnencodableChars = result.unencodableWabunChars;
          });
          return;
        }
        setState(() {
          _isTranslatingTx = false;
        });
        await _encodeAndSendConversationMessage(
          cwText: readyText,
          originalInputText: composerText,
          engine: result.engine,
        );
      } catch (error) {
        if (!mounted) {
          return;
        }
        setState(() {
          _isTranslatingTx = false;
        });
        _showMessage(
          '${UiStrings.translationFailedPrefix}${_formatError(error)}',
        );
      }
      return;
    }

    // Case 4: Translation disabled or same language — direct transmit.
    await _encodeAndSendConversationMessage(cwText: composerText);
  }

  Future<void> _encodeAndSendConversationMessage({
    required String cwText,
    String? originalInputText,
    TranslationEngine? engine,
  }) async {
    final TextCompressionResult compression = _conversationAutoAbbrev
        ? AbbreviationService.compress(
            text: cwText,
            language: _conversationLanguage,
            entries: _abbreviationRepo.entries,
          )
        : TextCompressionResult(
            originalText: cwText,
            compressedText: cwText,
            appliedMatches: const <AbbreviationMatch>[],
          );

    final EncodedMorseSequence encoded = MorseEncoder.encode(
      text: compression.compressedText,
      language: _conversationLanguage,
    );
    if (!encoded.hasPulses) {
      _showMessage(UiStrings.errorNoEncodableSymbols);
      return;
    }

    _messageCounter += MathConstants.intOne;
    final ConversationMessage message = ConversationMessage(
      id: '${TransmitConstants.messageIdPrefix}$_messageCounter',
      direction: MessageDirection.sent,
      language: _conversationLanguage,
      timestamp: DateTime.now(),
      morsePattern: encoded.formattedPattern,
      rawText: encoded.normalizedText,
      expandedSentence: cwText,
      annotations: compression.appliedMatches,
      wavBytes: encoded.wavBytes,
      replayPulses: encoded.pulses,
      replayDurationSec: encoded.totalDurationSec,
      originalInputText: originalInputText,
      translationEngine: engine,
    );

    setState(() {
      _conversationMessages.add(message);
      _clearTxPreviewState();
      _composerController.clear();
    });
    await _handleTransmitSequence(encoded);
  }

  Future<void> _handleReplayConversationMessage(
    ConversationMessage message,
  ) async {
    final Uint8List? wavBytes = message.wavBytes;
    if (wavBytes == null) {
      return;
    }
    try {
      if (message.replayPulses.isNotEmpty &&
          message.replayDurationSec > 0.0) {
        await _transmitter.transmitAudio(
          wavBytes: wavBytes,
          pulses: message.replayPulses,
          totalDurationSec: message.replayDurationSec,
        );
      } else {
        await _playbackService.playBytes(
          bytes: wavBytes,
          track: PlaybackTrack.isolated,
        );
      }
    } catch (error) {
      _showMessage('${UiStrings.errorAudioPlaybackPrefix}$error');
    }
  }

  Future<void> _handleImportAbbreviationsJson() async {
    final List<PlatformFile> picked = await FilePicker.pickFiles(
      type: FileType.any,
    );
    if (picked.isEmpty) {
      return;
    }
    try {
      final Uint8List bytes = await picked.first.readAsBytes();
      final String rawJson = utf8.decode(bytes);
      final int importedCount = await _abbreviationRepo.importJson(rawJson);
      if (mounted) {
        setState(() {});
        _showMessage('${UiStrings.abbrevImportedPrefix}$importedCount');
      }
    } catch (error) {
      _showMessage(_formatError(error));
    }
  }

  Future<void> _handleExportAbbreviationsJson() async {
    final String jsonText = _abbreviationRepo.exportJson();
    final Uint8List bytes = Uint8List.fromList(utf8.encode(jsonText));
    await _exportBytesWithPicker(
      bytes: bytes,
      fileName: AudioConstants.abbreviationsExportFileName,
      mimeType: AudioConstants.jsonMimeType,
      dialogTitle: UiStrings.exportAbbrevJsonButton,
    );
  }

  Future<void> _handlePickFile() async {
    final List<PlatformFile> picked = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: AudioConstants.supportedExtensions,
    );
    if (picked.isEmpty) {
      return;
    }
    final PlatformFile file = picked.first;
    final String? nativePath = kIsWeb ? null : file.path;
    final Uint8List? bytes =
        (kIsWeb || nativePath == null) ? await file.readAsBytes() : null;
    if (mounted) {
      setState(() {
        _selectedFilePath = nativePath;
        _selectedFileBytes = bytes;
        _selectedFileLabel = file.name.isNotEmpty ? file.name : nativePath;
        _errorMessage = null;
      });
    }
  }

  DemoSampleOption _resolveSelectedDemoOption() {
    for (final DemoSampleOption option in _demoOptions) {
      if (option.id == _selectedDemoId) {
        return option;
      }
    }
    return DemoSampleOption.builtInOptions.first;
  }

  Future<AudioBuffer> _loadDemoBuffer(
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
          ? _parseOptionalDouble(_clipStartController.text)
          : null;
      final double? clipDuration = applyClipBounds
          ? _parseOptionalDouble(_clipDurationController.text)
          : null;
      return _audioLoader.loadFromBytes(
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

  Future<void> _handleLoadDemoSample() async {
    await _playbackService.stop();
    final DemoSampleOption option = _resolveSelectedDemoOption();
    setState(() {
      _isBusy = true;
      _errorMessage = null;
      _selectedFileLabel = option.sourceLabel;
    });

    try {
      final AudioBuffer demoBuffer =
          await _loadDemoBuffer(option, applyClipBounds: true);
      final AnalysisConfig effectiveConfig = _buildEffectiveConfig();
      final AnalysisResult analysisResult = await _pipeline.analyze(
        buffer: demoBuffer,
        config: effectiveConfig,
      );
      if (mounted) {
        setState(() {
          _cachedBuffer = demoBuffer;
          _config = effectiveConfig;
          _result = analysisResult;
          _selectedBlockIndex = 0;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _errorMessage = _formatError(error);
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _isBusy = false;
        });
      }
    }
  }

  Future<void> _handleAnalyzeFromSource() async {
    await _playbackService.stop();
    setState(() {
      _isBusy = true;
      _errorMessage = null;
    });

    try {
      final double? clipStart = _parseOptionalDouble(_clipStartController.text);
      final double? clipDuration =
          _parseOptionalDouble(_clipDurationController.text);
      final AudioBuffer buffer;

      if (_inputMode == InputSourceMode.file) {
        if (_selectedFileBytes != null) {
          buffer = await _audioLoader.loadFromBytes(
            bytes: _selectedFileBytes!,
            sourceLabel: _selectedFileLabel ?? UiStrings.demoSampleSourceLabel,
            clipStartSec: clipStart,
            clipDurationSec: clipDuration,
          );
        } else {
          final String path = _selectedFilePath ?? '';
          buffer = await _audioLoader.loadFromFile(
            filePath: path,
            clipStartSec: clipStart,
            clipDurationSec: clipDuration,
          );
        }
      } else {
        buffer = await _audioLoader.loadFromUrl(
          url: _urlController.text,
          clipStartSec: clipStart,
          clipDurationSec: clipDuration,
        );
      }

      final AnalysisConfig effectiveConfig = _buildEffectiveConfig();
      final AnalysisResult analysisResult = await _pipeline.analyze(
        buffer: buffer,
        config: effectiveConfig,
      );

      if (mounted) {
        setState(() {
          _cachedBuffer = buffer;
          _config = effectiveConfig;
          _result = analysisResult;
          _selectedBlockIndex = 0;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _errorMessage = _formatError(error);
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _isBusy = false;
        });
      }
    }
  }

  Future<void> _handleReanalyze() async {
    final AudioBuffer? buffer = _cachedBuffer;
    if (buffer == null) {
      return;
    }
    await _playbackService.stop();
    setState(() {
      _isBusy = true;
      _errorMessage = null;
    });

    try {
      final AnalysisConfig effectiveConfig = _buildEffectiveConfig();
      final AnalysisResult analysisResult = await _pipeline.analyze(
        buffer: buffer,
        config: effectiveConfig,
      );
      if (mounted) {
        setState(() {
          _config = effectiveConfig;
          _result = analysisResult;
          _selectedBlockIndex = 0;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _errorMessage = _formatError(error);
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _isBusy = false;
        });
      }
    }
  }

  void _handleResetDefaults() {
    setState(() {
      _config = const AnalysisConfig();
      _carrierController.clear();
      _highPassController.clear();
      _lowPassController.clear();
      _windowStartController.clear();
      _windowEndController.clear();
      _minPulseController.text = SignalConstants.defaultMinPulseMs
          .toStringAsFixed(MathConstants.decimalsZero);
      _dashThresholdController.text = SignalConstants.defaultDashThresholdMs
          .toStringAsFixed(MathConstants.decimalsZero);
      _charGapController.text = SignalConstants.defaultCharGapMs
          .toStringAsFixed(MathConstants.decimalsZero);
      _wordGapController.text = SignalConstants.defaultWordGapMs
          .toStringAsFixed(MathConstants.decimalsZero);
    });
  }

  Future<void> _handlePlaySurrounding() async {
    final MorseBlockResult? block = _activeBlock;
    if (block == null) {
      return;
    }
    try {
      final String? path = block.surroundingWavPath;
      if (path != null && !kIsWeb) {
        await _playbackService.playFile(
          filePath: path,
          track: PlaybackTrack.surrounding,
        );
      } else {
        await _playbackService.playBytes(
          bytes: block.surroundingWavBytes,
          track: PlaybackTrack.surrounding,
        );
      }
    } catch (error) {
      _showMessage('${UiStrings.errorAudioPlaybackPrefix}$error');
    }
  }

  Future<void> _handlePlayIsolated() async {
    final MorseBlockResult? block = _activeBlock;
    if (block == null) {
      return;
    }
    try {
      final String? path = block.isolatedWavPath;
      if (path != null && !kIsWeb) {
        await _playbackService.playFile(
          filePath: path,
          track: PlaybackTrack.isolated,
        );
      } else {
        await _playbackService.playBytes(
          bytes: block.isolatedWavBytes,
          track: PlaybackTrack.isolated,
        );
      }
    } catch (error) {
      _showMessage('${UiStrings.errorAudioPlaybackPrefix}$error');
    }
  }

  Future<void> _handleStopAudio() async {
    await _playbackService.stop();
  }

  Future<void> _handleExportIsolatedWav() async {
    final MorseBlockResult? block = _activeBlock;
    if (block == null) {
      return;
    }
    await _exportBytesWithPicker(
      bytes: block.isolatedWavBytes,
      fileName: AudioConstants.isolatedAudioFileName,
      mimeType: AudioConstants.wavMimeType,
      dialogTitle: UiStrings.exportWavTooltip,
    );
  }

  Future<void> _handleExportJson() async {
    final AnalysisResult? result = _result;
    if (result == null) {
      return;
    }
    final List<AbbreviationEntry> activeAbbrevs = _abbreviationRepo.entries;
    final List<Map<String, Object>> enrichedBlocks = <Map<String, Object>>[];
    final List<String> expandedEnLines = <String>[];
    final List<String> expandedJaLines = <String>[];

    for (final MorseBlockResult block in result.effectiveBlocks) {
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
      result.toJson(),
    )
      ..[UiStrings.jsonKeyExpandedEnglish] =
          expandedEnLines.join(UiStrings.newlineSeparator)
      ..[UiStrings.jsonKeyExpandedJapanese] =
          expandedJaLines.join(UiStrings.newlineSeparator)
      ..[UiStrings.jsonKeyBlocks] = enrichedBlocks;

    final JsonEncoder encoder = JsonEncoder.withIndent(
      UiStrings.space * AppConstants.jsonIndentSpaces,
    );
    final String jsonText = encoder.convert(report);
    final Uint8List bytes = Uint8List.fromList(utf8.encode(jsonText));
    await _exportBytesWithPicker(
      bytes: bytes,
      fileName: AudioConstants.exportJsonFileName,
      mimeType: AudioConstants.jsonMimeType,
      dialogTitle: UiStrings.exportJsonTooltip,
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

  AnalysisConfig _buildEffectiveConfig() {
    final double? carrierOverride =
        _parseOptionalDouble(_carrierController.text);
    final double? highPassCutoff =
        _parseOptionalDouble(_highPassController.text);
    final double? lowPassCutoff =
        _parseOptionalDouble(_lowPassController.text);
    final double? windowStart =
        _parseOptionalDouble(_windowStartController.text);
    final double? windowEnd = _parseOptionalDouble(_windowEndController.text);
    final double minPulse = _parseOptionalDouble(_minPulseController.text) ??
        SignalConstants.defaultMinPulseMs;
    final double dashMs =
        _parseOptionalDouble(_dashThresholdController.text) ??
            SignalConstants.defaultDashThresholdMs;
    final double charGapMs = _parseOptionalDouble(_charGapController.text) ??
        SignalConstants.defaultCharGapMs;
    final double wordGapMs = _parseOptionalDouble(_wordGapController.text) ??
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

  double? _parseOptionalDouble(String raw) {
    final String trimmed = raw.trim();
    if (trimmed.isEmpty) {
      return null;
    }
    return double.tryParse(trimmed);
  }

  String _formatError(Object error) {
    if (error is FormatException) {
      return error.message;
    }
    return '${UiStrings.errorAnalysisFailedPrefix}$error';
  }

  void _showMessage(String message) {
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        duration: const Duration(seconds: AppConstants.snackbarDurationSecInt),
      ),
    );
  }
}
