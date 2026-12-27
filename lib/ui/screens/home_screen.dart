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
import '../../models/analysis_config.dart';
import '../../models/analysis_result.dart';
import '../../models/audio_buffer.dart';
import '../../services/analysis_pipeline.dart';
import '../../services/audio/audio_loader.dart';
import '../../services/audio/audio_playback_service.dart';
import '../../services/audio/demo_morse_synthesizer.dart';
import '../widgets/advanced_params_panel.dart';
import '../widgets/input_source_panel.dart';
import '../widgets/morse_result_card.dart';
import '../widgets/pulse_timing_table.dart';
import '../widgets/signal_charts_panel.dart';

/// Main responsive workbench screen for Morse audio signal detection.
class HomeScreen extends StatefulWidget {
  /// Creates a [HomeScreen].
  const HomeScreen({
    super.key,
    required this.isDarkMode,
    required this.onToggleTheme,
    this.audioLoader,
    this.analysisPipeline,
    this.playbackService,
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
  late final bool _ownsLoader;
  late final bool _ownsPlayback;

  final TextEditingController _urlController = TextEditingController();
  final TextEditingController _clipStartController = TextEditingController();
  final TextEditingController _clipDurationController = TextEditingController();
  final TextEditingController _carrierController = TextEditingController();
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

  InputSourceMode _inputMode = InputSourceMode.file;
  String? _selectedFilePath;
  String? _selectedFileLabel;
  Uint8List? _selectedFileBytes;
  AnalysisConfig _config = const AnalysisConfig();
  AudioBuffer? _cachedBuffer;
  AnalysisResult? _result;
  String? _errorMessage;
  bool _isBusy = false;
  PlaybackSnapshot _playbackSnapshot = const PlaybackSnapshot(
    activeTrack: PlaybackTrack.none,
    isPlaying: false,
    positionSeconds: 0.0,
  );
  StreamSubscription<PlaybackSnapshot>? _playbackSub;

  @override
  void initState() {
    super.initState();
    _ownsLoader = widget.audioLoader == null;
    _ownsPlayback = widget.playbackService == null;
    _audioLoader = widget.audioLoader ?? AudioLoader();
    _pipeline = widget.analysisPipeline ?? const AnalysisPipeline();
    _playbackService = widget.playbackService ?? AudioPlaybackService();
    _cachedBuffer = widget.initialBuffer;
    _result = widget.initialResult;

    _playbackSub = _playbackService.stream.listen((PlaybackSnapshot snap) {
      if (mounted) {
        setState(() {
          _playbackSnapshot = snap;
        });
      }
    });
  }

  @override
  void dispose() {
    unawaited(_playbackSub?.cancel());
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
    _windowStartController.dispose();
    _windowEndController.dispose();
    _minPulseController.dispose();
    _dashThresholdController.dispose();
    _charGapController.dispose();
    _wordGapController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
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
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurface
                    .withValues(alpha: AppConstants.opacityMuted),
              ),
            ),
          ],
        ),
        actions: <Widget>[
          if (_result != null)
            IconButton(
              onPressed: _handleExportJson,
              icon: const Icon(Icons.data_object),
              tooltip: UiStrings.exportJsonTooltip,
            ),
          IconButton(
            onPressed: widget.onToggleTheme,
            icon: Icon(widget.isDarkMode ? Icons.light_mode : Icons.dark_mode),
            tooltip: UiStrings.toggleThemeTooltip,
          ),
          const SizedBox(width: AppConstants.spacingXs),
        ],
      ),
      body: Center(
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
        ),
        const SizedBox(height: AppConstants.spacingSm),
        AdvancedParamsPanel(
          config: _config,
          carrierController: _carrierController,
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

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        MorseResultCard(
          result: result,
          onCopyText: _handleCopyText,
        ),
        const SizedBox(height: AppConstants.spacingSm),
        SignalChartsPanel(
          result: result,
          playbackSnapshot: _playbackSnapshot,
          onPlaySurrounding: _handlePlaySurrounding,
          onPlayIsolated: _handlePlayIsolated,
          onStopAudio: _handleStopAudio,
          onExportIsolatedWav: _handleExportIsolatedWav,
        ),
        const SizedBox(height: AppConstants.spacingSm),
        PulseTimingTable(pulses: result.pulses),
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

  Future<void> _handleLoadDemoSample() async {
    await _playbackService.stop();
    setState(() {
      _isBusy = true;
      _errorMessage = null;
      _selectedFileLabel = UiStrings.demoSampleSourceLabel;
    });

    try {
      final AudioBuffer demoBuffer = DemoMorseSynthesizer.createDemoBuffer();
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
    final AnalysisResult? result = _result;
    if (result == null) {
      return;
    }
    try {
      final String? path = result.surroundingWavPath;
      if (path != null && !kIsWeb) {
        await _playbackService.playFile(
          filePath: path,
          track: PlaybackTrack.surrounding,
        );
      } else {
        await _playbackService.playBytes(
          bytes: result.surroundingWavBytes,
          track: PlaybackTrack.surrounding,
        );
      }
    } catch (error) {
      _showMessage('${UiStrings.errorAudioPlaybackPrefix}$error');
    }
  }

  Future<void> _handlePlayIsolated() async {
    final AnalysisResult? result = _result;
    if (result == null) {
      return;
    }
    try {
      final String? path = result.isolatedWavPath;
      if (path != null && !kIsWeb) {
        await _playbackService.playFile(
          filePath: path,
          track: PlaybackTrack.isolated,
        );
      } else {
        await _playbackService.playBytes(
          bytes: result.isolatedWavBytes,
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
    final AnalysisResult? result = _result;
    if (result == null) {
      return;
    }
    final Uri? savedUri = await FilePicker.saveFile(
      dialogTitle: UiStrings.exportWavTooltip,
      fileName: AudioConstants.isolatedAudioFileName,
      bytes: result.isolatedWavBytes,
      mimeType: AudioConstants.wavMimeType,
    );
    if (savedUri != null) {
      _showMessage('${UiStrings.audioExportedPrefix}${savedUri.toString()}');
    }
  }

  Future<void> _handleExportJson() async {
    final AnalysisResult? result = _result;
    if (result == null) {
      return;
    }
    final JsonEncoder encoder = JsonEncoder.withIndent(
      UiStrings.space * AppConstants.jsonIndentSpaces,
    );
    final String jsonText = encoder.convert(result.toJson());
    final Uint8List bytes = Uint8List.fromList(utf8.encode(jsonText));
    final Uri? savedUri = await FilePicker.saveFile(
      dialogTitle: UiStrings.exportJsonTooltip,
      fileName: AudioConstants.exportJsonFileName,
      bytes: bytes,
      mimeType: AudioConstants.jsonMimeType,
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
