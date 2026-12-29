import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../constants/app_constants.dart';
import '../../constants/ui_strings.dart';
import '../../models/abbreviation_entry.dart';
import '../../models/abbreviation_transform_result.dart';
import '../../models/analysis_result.dart';
import '../../models/morse_block_result.dart';
import '../../models/morse_language.dart';
import '../../services/audio/audio_playback_service.dart';
import '../../services/morse/abbreviation_service.dart';
import '../controllers/analyze_controller.dart';
import '../theme/app_l10n.dart';
import 'advanced_params_panel.dart';
import 'detected_blocks_panel.dart';
import 'input_source_panel.dart';
import 'morse_result_card.dart';
import 'pulse_timing_table.dart';
import 'signal_charts_panel.dart';

/// Responsive Analyze tab combining audio input controls, DSP parameter
/// tuning, multi-block timeline/cards, decoded results, charts, and timing.
class AnalyzeTab extends StatelessWidget {
  /// Creates an [AnalyzeTab].
  const AnalyzeTab({
    super.key,
    required this.controller,
    required this.abbreviations,
    required this.playbackSnapshot,
    required this.onCopyText,
    required this.onExportBytes,
  });

  final AnalyzeController controller;
  final List<AbbreviationEntry> abbreviations;
  final PlaybackSnapshot playbackSnapshot;
  final ValueChanged<String> onCopyText;
  final Future<void> Function({
    required Uint8List bytes,
    required String fileName,
    required String mimeType,
    required String dialogTitle,
  }) onExportBytes;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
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
                      child: _buildControlColumn(context, theme),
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
                  _buildControlColumn(context, theme),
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

  Widget _buildControlColumn(BuildContext context, ThemeData theme) {
    final AnalyzeController c = controller;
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
          _buildErrorBanner(theme, c.errorMessage!),
        ],
      ],
    );
  }

  Widget _buildResultsColumn(BuildContext context, ThemeData theme) {
    final AnalysisResult? result = controller.result;
    if (result == null) {
      return _buildEmptyState(context, theme);
    }

    final MorseBlockResult activeBlock =
        result.blockAt(controller.selectedBlockIndex);
    final TextExpansionResult englishExpansion = AbbreviationService.expand(
      text: activeBlock.decodeResult.internationalGrouped,
      language: MorseLanguage.english,
      entries: abbreviations,
    );
    final TextExpansionResult japaneseExpansion = AbbreviationService.expand(
      text: activeBlock.decodeResult.wabunComposed,
      language: MorseLanguage.japanese,
      entries: abbreviations,
    );
    final bool hasCachedBuffer = controller.cachedBuffer != null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        DetectedBlocksPanel(
          result: result,
          selectedBlockIndex: controller.selectedBlockIndex,
          abbreviations: abbreviations,
          playbackSnapshot: playbackSnapshot,
          isBusy: controller.isBusy,
          isRangeFiltered: controller.isRangeFiltered,
          onSelectBlock: controller.selectBlock,
          onPlaySurrounding: (int index) =>
              unawaited(controller.playSurroundingBlock(index)),
          onPlayIsolated: (int index) =>
              unawaited(controller.playIsolatedBlock(index)),
          onStopAudio: () => unawaited(controller.stopAudio()),
          onReanalyzeRange: hasCachedBuffer
              ? (double start, double end) =>
                  unawaited(controller.reanalyzeRange(start, end))
              : null,
          onResetFullTrack:
              hasCachedBuffer ? () => unawaited(controller.reanalyze()) : null,
          onCopyText: onCopyText,
        ),
        const SizedBox(height: AppConstants.spacingSm),
        MorseResultCard(
          block: activeBlock,
          sampleRateHz: result.sampleRateHz,
          totalBlockCount: result.blockCount,
          englishExpansion: englishExpansion,
          japaneseExpansion: japaneseExpansion,
          onCopyText: onCopyText,
        ),
        const SizedBox(height: AppConstants.spacingSm),
        SignalChartsPanel(
          block: activeBlock,
          playbackSnapshot: playbackSnapshot,
          isBusy: controller.isBusy,
          isRangeFiltered: controller.isRangeFiltered,
          onPlaySurrounding: () => unawaited(controller.playSurrounding()),
          onPlayIsolated: () => unawaited(controller.playIsolated()),
          onStopAudio: () => unawaited(controller.stopAudio()),
          onSeek: (double seconds) =>
              unawaited(controller.seekPlayback(seconds)),
          onReanalyzeRange: hasCachedBuffer
              ? (double start, double end) =>
                  unawaited(controller.reanalyzeRange(start, end))
              : null,
          onResetFullTrack:
              hasCachedBuffer ? () => unawaited(controller.reanalyze()) : null,
          onExportIsolatedWav: () =>
              unawaited(controller.exportIsolatedWav(onExportBytes)),
        ),
        const SizedBox(height: AppConstants.spacingSm),
        PulseTimingTable(pulses: activeBlock.pulses),
      ],
    );
  }

  Widget _buildEmptyState(BuildContext context, ThemeData theme) {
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
            const SizedBox(height: AppConstants.spacingSm),
            Text(
              context.tr(UiStrings.emptyStateTitle),
              style: theme.textTheme.titleMedium?.copyWith(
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

  Widget _buildErrorBanner(ThemeData theme, String message) {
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
}
