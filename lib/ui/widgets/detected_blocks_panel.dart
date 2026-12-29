import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../constants/app_constants.dart';
import '../../../constants/math_constants.dart';
import '../../../constants/ui_strings.dart';
import '../../../models/abbreviation_entry.dart';
import '../../../models/analysis_result.dart';
import '../../../models/morse_block_result.dart';
import '../../../services/audio/audio_playback_service.dart';
import '../theme/app_l10n.dart';
import 'detected_blocks/block_card.dart';
import 'detected_blocks/block_timeline_bar.dart';
import 'detected_blocks/combined_blocks_summary.dart';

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
    this.isBusy = false,
    this.isRangeFiltered = false,
    this.onReanalyzeRange,
    this.onResetFullTrack,
  });

  final AnalysisResult result;
  final int selectedBlockIndex;
  final List<AbbreviationEntry> abbreviations;
  final ValueChanged<int> onSelectBlock;
  final ValueChanged<String> onCopyText;
  final PlaybackSnapshot? playbackSnapshot;
  final ValueChanged<int>? onPlaySurrounding;
  final ValueChanged<int>? onPlayIsolated;
  final VoidCallback? onStopAudio;
  final bool isBusy;
  final bool isRangeFiltered;
  final void Function(double startSec, double endSec)? onReanalyzeRange;
  final VoidCallback? onResetFullTrack;

  @override
  State<DetectedBlocksPanel> createState() => _DetectedBlocksPanelState();
}

class _DetectedBlocksPanelState extends State<DetectedBlocksPanel> {
  final ScrollController _scrollController = ScrollController();
  final GlobalKey _viewportKey = GlobalKey();
  List<GlobalKey> _cardKeys = <GlobalKey>[];
  double? _dragStartSec;
  double? _dragEndSec;

  ({double startSec, double endSec})? get _selectedRange {
    final double? a = _dragStartSec;
    final double? b = _dragEndSec;
    if (a == null || b == null) {
      return null;
    }
    final double start = math.min(a, b);
    final double end = math.max(a, b);
    if (end - start < AppConstants.minTimelineRangeSec) {
      return null;
    }
    return (startSec: start, endSec: end);
  }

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
    if (oldWidget.result != widget.result) {
      _dragStartSec = null;
      _dragEndSec = null;
    }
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
    if (_cardKeys.length != count) {
      _cardKeys = List<GlobalKey>.generate(count, (_) => GlobalKey());
    }
  }

  void _scheduleCenterBlock(int index, {bool animate = true}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted ||
          !_scrollController.hasClients ||
          index < 0 ||
          index >= _cardKeys.length) {
        return;
      }
      final RenderObject? cardObject =
          _cardKeys[index].currentContext?.findRenderObject();
      final RenderObject? viewportObject =
          _viewportKey.currentContext?.findRenderObject();
      if (cardObject is! RenderBox || viewportObject is! RenderBox) {
        return;
      }
      final Offset topLeft =
          cardObject.localToGlobal(Offset.zero, ancestor: viewportObject);
      final double cardCenter =
          topLeft.dx + cardObject.size.width * MathConstants.doubleHalf;
      final double viewportCenter =
          viewportObject.size.width * MathConstants.doubleHalf;
      final double target =
          (_scrollController.offset + (cardCenter - viewportCenter)).clamp(
        _scrollController.position.minScrollExtent,
        _scrollController.position.maxScrollExtent,
      );
      if ((target - _scrollController.offset).abs() <=
          MathConstants.normEpsilon) {
        return;
      }
      if (animate) {
        _scrollController.animateTo(
          target,
          duration:
              const Duration(milliseconds: AppConstants.blockScrollAnimationMs),
          curve: Curves.easeOutCubic,
        );
      } else {
        _scrollController.jumpTo(target);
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
            _buildHeader(theme, blocks.length, totalDuration),
            const SizedBox(height: AppConstants.spacingSm),
            Text(
              UiStrings.blockTimelineLabel,
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurface
                    .withValues(alpha: AppConstants.opacityMuted),
              ),
            ),
            const SizedBox(height: AppConstants.spacingXxs),
            BlockTimelineBar(
              blocks: blocks,
              selectedIndex: safeIndex,
              totalDurationSec: totalDuration,
              baseOffsetSec: widget.result.baseOffsetSeconds,
              canDragRange: !widget.isBusy && widget.onReanalyzeRange != null,
              rangeStartSec: _dragStartSec != null && _dragEndSec != null
                  ? math.min(_dragStartSec!, _dragEndSec!)
                  : null,
              rangeEndSec: _dragStartSec != null && _dragEndSec != null
                  ? math.max(_dragStartSec!, _dragEndSec!)
                  : null,
              onTapBlock: (int hitIndex) {
                widget.onSelectBlock(hitIndex);
                _scheduleCenterBlock(hitIndex);
              },
              onDragStart: (double t) => setState(() {
                _dragStartSec = t;
                _dragEndSec = t;
              }),
              onDragUpdate: (double t) => setState(() => _dragEndSec = t),
              onDragEnd: () {
                if (_selectedRange == null) {
                  setState(() {
                    _dragStartSec = null;
                    _dragEndSec = null;
                  });
                }
              },
            ),
            _buildRangeControls(context, theme),
            const SizedBox(height: AppConstants.spacingSm),
            _buildCardStrip(blocks, safeIndex),
            if (widget.result.hasMultipleBlocks) ...<Widget>[
              const SizedBox(height: AppConstants.spacingSm),
              CombinedBlocksSummary(
                blocks: blocks,
                abbreviations: widget.abbreviations,
                onCopyText: widget.onCopyText,
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(ThemeData theme, int count, double totalDuration) {
    return Row(
      children: <Widget>[
        Icon(
          Icons.view_timeline_outlined,
          size: AppConstants.iconSizeMd,
          color: theme.colorScheme.primary,
        ),
        const SizedBox(width: AppConstants.spacingXs),
        Expanded(
          child: Text(
            '${UiStrings.detectedBlocksHeader}${UiStrings.openParen}$count${UiStrings.closeParen}',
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
    );
  }

  Widget _buildCardStrip(List<MorseBlockResult> blocks, int safeIndex) {
    final bool isPlaying = widget.playbackSnapshot?.isPlaying ?? false;
    final PlaybackTrack? activeTrack = widget.playbackSnapshot?.activeTrack;
    return SingleChildScrollView(
      key: _viewportKey,
      controller: _scrollController,
      scrollDirection: Axis.horizontal,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          for (int i = 0; i < blocks.length; i++) ...<Widget>[
            if (i > 0) const SizedBox(width: AppConstants.spacingXs),
            BlockCard(
              key: _cardKeys[i],
              block: blocks[i],
              isSelected: i == safeIndex,
              isPlayingSurrounding: isPlaying &&
                  i == safeIndex &&
                  activeTrack == PlaybackTrack.surrounding,
              isPlayingIsolated: isPlaying &&
                  i == safeIndex &&
                  activeTrack == PlaybackTrack.isolated,
              onTap: () {
                widget.onSelectBlock(i);
                _scheduleCenterBlock(i);
              },
              onPlaySurrounding: widget.onPlaySurrounding == null
                  ? null
                  : () => _handlePlayAction(
                        i,
                        i == safeIndex &&
                            isPlaying &&
                            activeTrack == PlaybackTrack.surrounding,
                        widget.onPlaySurrounding!,
                      ),
              onPlayIsolated: widget.onPlayIsolated == null
                  ? null
                  : () => _handlePlayAction(
                        i,
                        i == safeIndex &&
                            isPlaying &&
                            activeTrack == PlaybackTrack.isolated,
                        widget.onPlayIsolated!,
                      ),
            ),
          ],
        ],
      ),
    );
  }

  void _handlePlayAction(int index, bool shouldStop, ValueChanged<int> onPlay) {
    if (shouldStop) {
      widget.onStopAudio?.call();
    } else {
      onPlay(index);
      _scheduleCenterBlock(index);
    }
  }

  Widget _buildRangeControls(BuildContext context, ThemeData theme) {
    final ({double startSec, double endSec})? range = _selectedRange;
    final bool canEdit = !widget.isBusy;
    if (range == null && !widget.isRangeFiltered) {
      if (widget.onReanalyzeRange == null) {
        return const SizedBox.shrink();
      }
      return Padding(
        padding: const EdgeInsets.only(top: AppConstants.spacingXxs),
        child: Text(
          context.tr(UiStrings.timelineDragHint),
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.onSurface
                .withValues(alpha: AppConstants.opacityMuted),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(top: AppConstants.spacingXs),
      child: Wrap(
        spacing: AppConstants.spacingXs,
        runSpacing: AppConstants.spacingXxs,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: <Widget>[
          if (range != null) ...<Widget>[
            Chip(
              visualDensity: VisualDensity.compact,
              avatar: const Icon(
                Icons.timelapse,
                size: AppConstants.iconSizeSm,
              ),
              label: Text(
                '${range.startSec.toStringAsFixed(MathConstants.decimalsTwo)}${UiStrings.blockTimeRangeSeparator}${range.endSec.toStringAsFixed(MathConstants.decimalsTwo)}${UiStrings.unitSecondsCompact}',
                style: theme.textTheme.labelSmall?.copyWith(
                  fontFamily: AppConstants.monospaceFontFamily,
                ),
              ),
              onDeleted: canEdit
                  ? () => setState(() {
                        _dragStartSec = null;
                        _dragEndSec = null;
                      })
                  : null,
              deleteButtonTooltipMessage:
                  context.tr(UiStrings.clearRangeTooltip),
            ),
            FilledButton.tonalIcon(
              onPressed: canEdit && widget.onReanalyzeRange != null
                  ? () =>
                      widget.onReanalyzeRange!(range.startSec, range.endSec)
                  : null,
              icon: const Icon(
                Icons.analytics_outlined,
                size: AppConstants.iconSizeSm,
              ),
              label: Text(context.tr(UiStrings.reanalyzeRangeButton)),
            ),
          ],
          if (widget.isRangeFiltered && widget.onResetFullTrack != null)
            OutlinedButton.icon(
              onPressed: canEdit ? widget.onResetFullTrack : null,
              icon: const Icon(
                Icons.zoom_out_map,
                size: AppConstants.iconSizeSm,
              ),
              label: Text(context.tr(UiStrings.resetFullTrackButton)),
            ),
        ],
      ),
    );
  }
}
