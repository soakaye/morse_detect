import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../constants/app_constants.dart';
import '../../constants/chart_constants.dart';
import '../../constants/math_constants.dart';
import '../../constants/ui_strings.dart';
import '../../models/abbreviation_entry.dart';
import '../../models/analysis_result.dart';
import '../../models/morse_block_result.dart';
import '../../models/morse_language.dart';
import '../../services/audio/audio_playback_service.dart';
import '../../services/morse/abbreviation_service.dart';
import '../theme/app_l10n.dart';

/// Displays an interactive full-track timeline bar, selectable Morse block
/// cards, and a combined transcript summary across all extracted blocks.
class DetectedBlocksPanel extends StatefulWidget {
  /// Creates a [DetectedBlocksPanel].
  const DetectedBlocksPanel({
    super.key,
    required this.result,
    required this.selectedBlockIndex,
    required this.abbreviations,
    required this.onSelectBlock,
    required this.onCopyText,
    this.playbackSnapshot,
    this.onPlaySurrounding,
    this.onPlayIsolated,
    this.onStopAudio,
  });

  /// Multi-block analysis result covering the full input audio track.
  final AnalysisResult result;

  /// Currently selected zero-based block index.
  final int selectedBlockIndex;

  /// Active abbreviation definitions used for combined expanded transcripts.
  final List<AbbreviationEntry> abbreviations;

  /// Invoked when the user picks a block on the timeline or card strip.
  final ValueChanged<int> onSelectBlock;

  /// Invoked when the user copies combined English or Japanese text.
  final ValueChanged<String> onCopyText;

  /// Latest audio playback state for highlighting active play buttons.
  final PlaybackSnapshot? playbackSnapshot;

  /// Invoked when the user plays the surrounding audio clip for a block.
  final ValueChanged<int>? onPlaySurrounding;

  /// Invoked when the user plays the isolated Morse audio clip for a block.
  final ValueChanged<int>? onPlayIsolated;

  /// Invoked when the user stops the currently playing block clip.
  final VoidCallback? onStopAudio;

  @override
  State<DetectedBlocksPanel> createState() => _DetectedBlocksPanelState();
}

class _DetectedBlocksPanelState extends State<DetectedBlocksPanel> {
  final ScrollController _scrollController = ScrollController();
  final GlobalKey _viewportKey = GlobalKey();
  List<GlobalKey> _cardKeys = <GlobalKey>[];

  @override
  void initState() {
    super.initState();
    _syncCardKeys(widget.result.effectiveBlocks.length);
    if (widget.selectedBlockIndex > 0) {
      _scheduleCenterBlock(widget.selectedBlockIndex, animate: false);
    }
  }

  @override
  void didUpdateWidget(covariant DetectedBlocksPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    final int newCount = widget.result.effectiveBlocks.length;
    final bool listChanged =
        oldWidget.result != widget.result || _cardKeys.length != newCount;
    if (listChanged) {
      _syncCardKeys(newCount);
    }
    if (oldWidget.selectedBlockIndex != widget.selectedBlockIndex ||
        listChanged) {
      _scheduleCenterBlock(widget.selectedBlockIndex);
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _syncCardKeys(int count) {
    if (_cardKeys.length == count) {
      return;
    }
    _cardKeys = List<GlobalKey>.generate(count, (_) => GlobalKey());
  }

  void _scheduleCenterBlock(int index, {bool animate = true}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) {
        return;
      }
      if (index < 0 || index >= _cardKeys.length) {
        return;
      }
      final RenderObject? cardObject =
          _cardKeys[index].currentContext?.findRenderObject();
      final RenderObject? viewportObject =
          _viewportKey.currentContext?.findRenderObject();
      if (cardObject is! RenderBox || viewportObject is! RenderBox) {
        return;
      }
      final Offset cardTopLeft = cardObject.localToGlobal(
        Offset.zero,
        ancestor: viewportObject,
      );
      final double cardCenter =
          cardTopLeft.dx + cardObject.size.width * MathConstants.doubleHalf;
      final double viewportCenter =
          viewportObject.size.width * MathConstants.doubleHalf;
      final double targetOffset =
          (_scrollController.offset + (cardCenter - viewportCenter)).clamp(
        _scrollController.position.minScrollExtent,
        _scrollController.position.maxScrollExtent,
      );
      if ((targetOffset - _scrollController.offset).abs() <=
          MathConstants.normEpsilon) {
        return;
      }
      if (animate) {
        _scrollController.animateTo(
          targetOffset,
          duration: const Duration(
            milliseconds: AppConstants.blockScrollAnimationMs,
          ),
          curve: Curves.easeOutCubic,
        );
      } else {
        _scrollController.jumpTo(targetOffset);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final List<MorseBlockResult> blocks = widget.result.effectiveBlocks;
    _syncCardKeys(blocks.length);
    final int safeIndex = widget.selectedBlockIndex
        .clamp(0, blocks.length - MathConstants.intOne);
    final double totalDuration = widget.result.totalDurationSec > 0.0
        ? widget.result.totalDurationSec
        : math.max(
            MathConstants.normEpsilon,
            widget.result.plotData.windowDurationSec,
          );

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppConstants.spacingMd),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                Icon(
                  Icons.view_timeline_outlined,
                  size: AppConstants.iconSizeMd,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(width: AppConstants.spacingXs),
                Expanded(
                  child: Text(
                    '${UiStrings.detectedBlocksHeader}${UiStrings.openParen}${blocks.length}${UiStrings.closeParen}',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Text(
                  '${totalDuration.toStringAsFixed(MathConstants.decimalsTwo)}${UiStrings.unitSecondsCompact}',
                  style: theme.textTheme.labelMedium?.copyWith(
                    fontFamily: AppConstants.monospaceFontFamily,
                    color: theme.colorScheme.onSurface
                        .withValues(alpha: AppConstants.opacityMuted),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppConstants.spacingSm),
            Text(
              UiStrings.blockTimelineLabel,
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurface
                    .withValues(alpha: AppConstants.opacityMuted),
              ),
            ),
            const SizedBox(height: AppConstants.spacingXxs),
            _buildTimelineBar(blocks, safeIndex, totalDuration),
            const SizedBox(height: AppConstants.spacingSm),
            SingleChildScrollView(
              key: _viewportKey,
              controller: _scrollController,
              scrollDirection: Axis.horizontal,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  for (int i = 0; i < blocks.length; i++) ...<Widget>[
                    if (i > 0) const SizedBox(width: AppConstants.spacingXs),
                    _BlockCard(
                      key: _cardKeys[i],
                      block: blocks[i],
                      isSelected: i == safeIndex,
                      isPlayingSurrounding: i == safeIndex &&
                          (widget.playbackSnapshot?.isPlaying ?? false) &&
                          widget.playbackSnapshot?.activeTrack ==
                              PlaybackTrack.surrounding,
                      isPlayingIsolated: i == safeIndex &&
                          (widget.playbackSnapshot?.isPlaying ?? false) &&
                          widget.playbackSnapshot?.activeTrack ==
                              PlaybackTrack.isolated,
                      onTap: () {
                        widget.onSelectBlock(i);
                        _scheduleCenterBlock(i);
                      },
                      onPlaySurrounding: widget.onPlaySurrounding == null
                          ? null
                          : () {
                              final bool stopActive = i == safeIndex &&
                                  (widget.playbackSnapshot?.isPlaying ??
                                      false) &&
                                  widget.playbackSnapshot?.activeTrack ==
                                      PlaybackTrack.surrounding;
                              if (stopActive) {
                                widget.onStopAudio?.call();
                              } else {
                                widget.onPlaySurrounding!(i);
                                _scheduleCenterBlock(i);
                              }
                            },
                      onPlayIsolated: widget.onPlayIsolated == null
                          ? null
                          : () {
                              final bool stopActive = i == safeIndex &&
                                  (widget.playbackSnapshot?.isPlaying ??
                                      false) &&
                                  widget.playbackSnapshot?.activeTrack ==
                                      PlaybackTrack.isolated;
                              if (stopActive) {
                                widget.onStopAudio?.call();
                              } else {
                                widget.onPlayIsolated!(i);
                                _scheduleCenterBlock(i);
                              }
                            },
                    ),
                  ],
                ],
              ),
            ),
            if (widget.result.hasMultipleBlocks) ...<Widget>[
              const SizedBox(height: AppConstants.spacingSm),
              _buildCombinedSummary(theme, blocks),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildTimelineBar(
    List<MorseBlockResult> blocks,
    int safeIndex,
    double totalDuration,
  ) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final Size barSize = Size(
          constraints.maxWidth,
          AppConstants.timelineBarHeight,
        );
        return GestureDetector(
          onTapUp: (TapUpDetails details) {
            final int hitIndex = _hitTestBlock(
              dx: details.localPosition.dx,
              width: barSize.width,
              blocks: blocks,
              totalDuration: totalDuration,
              baseOffset: widget.result.baseOffsetSeconds,
            );
            widget.onSelectBlock(hitIndex);
            _scheduleCenterBlock(hitIndex);
          },
          child: ClipRRect(
            borderRadius: BorderRadius.circular(AppConstants.radiusSm),
            child: CustomPaint(
              size: barSize,
              painter: _BlockTimelinePainter(
                blocks: blocks,
                selectedIndex: safeIndex,
                totalDurationSec: totalDuration,
                baseOffsetSec: widget.result.baseOffsetSeconds,
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildCombinedSummary(
    ThemeData theme,
    List<MorseBlockResult> blocks,
  ) {
    final String combinedEn = blocks
        .map(
          (MorseBlockResult b) => AbbreviationService.expand(
            text: b.decodeResult.internationalGrouped,
            language: MorseLanguage.english,
            entries: widget.abbreviations,
          ).expandedSentence,
        )
        .where((String line) => line.isNotEmpty)
        .join(UiStrings.newlineSeparator);
    final String combinedJa = blocks
        .map(
          (MorseBlockResult b) => AbbreviationService.expand(
            text: b.decodeResult.wabunComposed,
            language: MorseLanguage.japanese,
            entries: widget.abbreviations,
          ).expandedSentence,
        )
        .where((String line) => line.isNotEmpty)
        .join(UiStrings.newlineSeparator);

    return Container(
      padding: const EdgeInsets.all(AppConstants.spacingSm),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(AppConstants.radiusSm),
        border: Border.all(
          color: theme.colorScheme.outline,
          width: AppConstants.borderWidthThin,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            UiStrings.allBlocksSummaryTitle,
            style: theme.textTheme.labelMedium?.copyWith(
              fontWeight: FontWeight.w600,
              color: theme.colorScheme.primary,
            ),
          ),
          const SizedBox(height: AppConstants.spacingXs),
          if (combinedEn.isNotEmpty)
            _SummaryRow(
              label: UiStrings.expandedEnglishLabel,
              value: combinedEn,
              tooltip: UiStrings.copyCombinedEnglishTooltip,
              onCopy: () => widget.onCopyText(combinedEn),
            ),
          if (combinedEn.isNotEmpty && combinedJa.isNotEmpty)
            const SizedBox(height: AppConstants.spacingXxs),
          if (combinedJa.isNotEmpty)
            _SummaryRow(
              label: UiStrings.expandedJapaneseLabel,
              value: combinedJa,
              tooltip: UiStrings.copyCombinedJapaneseTooltip,
              onCopy: () => widget.onCopyText(combinedJa),
            ),
        ],
      ),
    );
  }

  static int _hitTestBlock({
    required double dx,
    required double width,
    required List<MorseBlockResult> blocks,
    required double totalDuration,
    required double baseOffset,
  }) {
    if (width <= 0.0 || blocks.length <= MathConstants.intOne) {
      return 0;
    }
    final double ratio = (dx / width).clamp(0.0, MathConstants.doubleOne);
    final double tapTime = baseOffset + ratio * totalDuration;
    int bestIndex = 0;
    double bestDist = double.infinity;
    for (int i = 0; i < blocks.length; i++) {
      final double start = blocks[i].plotData.signalStartSec;
      final double end = blocks[i].plotData.signalEndSec;
      if (tapTime >= start && tapTime <= end) {
        return i;
      }
      final double mid = (start + end) * MathConstants.doubleHalf;
      final double dist = (tapTime - mid).abs();
      if (dist < bestDist) {
        bestDist = dist;
        bestIndex = i;
      }
    }
    return bestIndex;
  }
}

class _BlockCard extends StatelessWidget {
  const _BlockCard({
    super.key,
    required this.block,
    required this.isSelected,
    required this.isPlayingSurrounding,
    required this.isPlayingIsolated,
    required this.onTap,
    this.onPlaySurrounding,
    this.onPlayIsolated,
  });

  final MorseBlockResult block;
  final bool isSelected;
  final bool isPlayingSurrounding;
  final bool isPlayingIsolated;
  final VoidCallback onTap;
  final VoidCallback? onPlaySurrounding;
  final VoidCallback? onPlayIsolated;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final Color accent = isSelected
        ? const Color(ChartConstants.colorAccentCyan)
        : theme.colorScheme.outline;
    final String rangeText =
        '${block.plotData.signalStartSec.toStringAsFixed(MathConstants.decimalsTwo)}${UiStrings.blockTimeRangeSeparator}${block.plotData.signalEndSec.toStringAsFixed(MathConstants.decimalsTwo)}${UiStrings.unitSecondsCompact}';
    final String wpmText = block.decodeResult.estimatedWpm > 0.0
        ? '${block.decodeResult.estimatedWpm.toStringAsFixed(MathConstants.decimalsOne)}${UiStrings.unitWpm}'
        : UiStrings.notAvailable;
    final String preview = block.decodeResult.internationalGrouped.isNotEmpty
        ? block.decodeResult.internationalGrouped
        : block.decodeResult.wabunComposed;

    return ConstrainedBox(
      constraints: const BoxConstraints(
        minWidth: AppConstants.blockCardMinWidth,
        maxWidth: AppConstants.blockCardMaxWidth,
      ),
      child: Material(
        color: isSelected
            ? accent.withValues(alpha: AppConstants.opacitySubtle)
            : theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(AppConstants.radiusSm),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppConstants.radiusSm),
          child: Container(
            padding: const EdgeInsets.all(AppConstants.spacingSm),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppConstants.radiusSm),
              border: Border.all(
                color: accent,
                width: isSelected
                    ? AppConstants.borderWidthMedium
                    : AppConstants.borderWidthThin,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Text(
                      '${UiStrings.blockLabelPrefix}${block.blockIndex + MathConstants.intOne}',
                      style: theme.textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: isSelected
                            ? const Color(ChartConstants.colorAccentCyan)
                            : theme.colorScheme.onSurface,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      '${block.pulses.length}${UiStrings.pulseCountSuffix}',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.onSurface
                            .withValues(alpha: AppConstants.opacityMuted),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppConstants.spacingXxs),
                Text(
                  rangeText,
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontFamily: AppConstants.monospaceFontFamily,
                  ),
                ),
                Text(
                  '${block.carrierFrequencyHz.toStringAsFixed(MathConstants.decimalsOne)}${UiStrings.unitHz}${UiStrings.space}${UiStrings.midDotSeparator}${UiStrings.space}$wpmText',
                  style: theme.textTheme.labelSmall?.copyWith(
                    fontFamily: AppConstants.monospaceFontFamily,
                    color: theme.colorScheme.onSurface
                        .withValues(alpha: AppConstants.opacityMuted),
                  ),
                ),
                const SizedBox(height: AppConstants.spacingXxs),
                Text(
                  preview.isEmpty ? UiStrings.notAvailable : preview,
                  maxLines: AppConstants.maxLinesSingle,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (onPlaySurrounding != null ||
                    onPlayIsolated != null) ...<Widget>[
                  const SizedBox(height: AppConstants.spacingXs),
                  Row(
                    children: <Widget>[
                      if (onPlaySurrounding != null)
                        Expanded(
                          child: _CompactPlayButton(
                            icon: isPlayingSurrounding
                                ? Icons.stop
                                : Icons.play_arrow,
                            label: context.tr(UiStrings.shortPlaySurrounding),
                            tooltip: context.tr(
                              isPlayingSurrounding
                                  ? UiStrings.stopAudioButton
                                  : UiStrings.playSurroundingButton,
                            ),
                            isActive: isPlayingSurrounding,
                            onPressed: onPlaySurrounding!,
                          ),
                        ),
                      if (onPlaySurrounding != null && onPlayIsolated != null)
                        const SizedBox(width: AppConstants.spacingXxs),
                      if (onPlayIsolated != null)
                        Expanded(
                          child: _CompactPlayButton(
                            icon: isPlayingIsolated
                                ? Icons.stop
                                : Icons.graphic_eq,
                            label: context.tr(UiStrings.shortPlayIsolated),
                            tooltip: context.tr(
                              isPlayingIsolated
                                  ? UiStrings.stopAudioButton
                                  : UiStrings.playIsolatedButton,
                            ),
                            isActive: isPlayingIsolated,
                            onPressed: onPlayIsolated!,
                          ),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CompactPlayButton extends StatelessWidget {
  const _CompactPlayButton({
    required this.icon,
    required this.label,
    required this.tooltip,
    required this.isActive,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final String tooltip;
  final bool isActive;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final Color fgColor = isActive
        ? theme.colorScheme.onPrimaryContainer
        : theme.colorScheme.onSurface;
    final Color bgColor = isActive
        ? theme.colorScheme.primaryContainer
        : theme.colorScheme.surface;

    return Tooltip(
      message: tooltip,
      child: Material(
        color: bgColor,
        borderRadius: BorderRadius.circular(AppConstants.radiusSm),
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(AppConstants.radiusSm),
          child: Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppConstants.spacingXxs,
              vertical: AppConstants.spacingXxs,
            ),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppConstants.radiusSm),
              border: Border.all(
                color: isActive
                    ? theme.colorScheme.primary
                    : theme.colorScheme.outline,
                width: AppConstants.borderWidthThin,
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                Icon(icon, size: AppConstants.iconSizeSm, color: fgColor),
                const SizedBox(width: AppConstants.spacingXxs),
                Flexible(
                  child: Text(
                    label,
                    maxLines: AppConstants.maxLinesSingle,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: fgColor,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({
    required this.label,
    required this.value,
    required this.tooltip,
    required this.onCopy,
  });

  final String label;
  final String value;
  final String tooltip;
  final VoidCallback onCopy;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                label,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.onSurface
                      .withValues(alpha: AppConstants.opacityMuted),
                ),
              ),
              SelectableText(
                value,
                style: theme.textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
        IconButton(
          onPressed: onCopy,
          icon: const Icon(Icons.copy, size: AppConstants.iconSizeSm),
          tooltip: tooltip,
          visualDensity: VisualDensity.compact,
        ),
      ],
    );
  }
}

class _BlockTimelinePainter extends CustomPainter {
  const _BlockTimelinePainter({
    required this.blocks,
    required this.selectedIndex,
    required this.totalDurationSec,
    required this.baseOffsetSec,
  });

  final List<MorseBlockResult> blocks;
  final int selectedIndex;
  final double totalDurationSec;
  final double baseOffsetSec;

  @override
  void paint(Canvas canvas, Size size) {
    final Paint bgPaint = Paint()
      ..color = const Color(ChartConstants.colorCanvasBackground);
    canvas.drawRect(Offset.zero & size, bgPaint);

    final Paint axisPaint = Paint()
      ..color = const Color(ChartConstants.colorAxisLine)
      ..strokeWidth = ChartConstants.strokeAxis;
    final double midY = size.height * MathConstants.doubleHalf;
    canvas.drawLine(Offset(0.0, midY), Offset(size.width, midY), axisPaint);

    final double safeDur =
        math.max(MathConstants.normEpsilon, totalDurationSec);

    for (int i = 0; i < blocks.length; i++) {
      final MorseBlockResult block = blocks[i];
      final double startRatio =
          ((block.plotData.signalStartSec - baseOffsetSec) / safeDur)
              .clamp(0.0, MathConstants.doubleOne);
      final double endRatio =
          ((block.plotData.signalEndSec - baseOffsetSec) / safeDur)
              .clamp(0.0, MathConstants.doubleOne);
      final double left = startRatio * size.width;
      final double rawWidth = (endRatio - startRatio) * size.width;
      final double width = math.max(
        AppConstants.timelineMinSegmentWidth,
        rawWidth,
      );
      final Rect segRect = Rect.fromLTWH(
        left,
        AppConstants.spacingXxs,
        math.min(width, size.width - left),
        size.height - AppConstants.spacingXxs * MathConstants.doubleTwo,
      );
      final RRect rrect = RRect.fromRectAndRadius(
        segRect,
        const Radius.circular(ChartConstants.labelBoxRadius),
      );
      final bool selected = i == selectedIndex;
      final Paint fillPaint = Paint()
        ..color = Color(
          selected
              ? ChartConstants.colorAccentCyan
              : ChartConstants.colorAccentEmerald,
        ).withValues(
          alpha: selected
              ? AppConstants.opacityMuted
              : AppConstants.opacityBorder,
        );
      final Paint borderPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = selected
            ? AppConstants.borderWidthMedium
            : AppConstants.borderWidthThin
        ..color = Color(
          selected
              ? ChartConstants.colorAccentCyan
              : ChartConstants.colorAccentEmerald,
        );
      canvas.drawRRect(rrect, fillPaint);
      canvas.drawRRect(rrect, borderPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _BlockTimelinePainter oldDelegate) {
    return oldDelegate.selectedIndex != selectedIndex ||
        oldDelegate.blocks.length != blocks.length ||
        oldDelegate.totalDurationSec != totalDurationSec;
  }
}
