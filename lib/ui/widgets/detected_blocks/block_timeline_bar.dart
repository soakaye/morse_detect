import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../constants/app_constants.dart';
import '../../../constants/chart_constants.dart';
import '../../../constants/math_constants.dart';
import '../../../models/morse_block_result.dart';

/// Interactive horizontal timeline showing detected Morse blocks and optional
/// dragged sub-range selection overlay.
class BlockTimelineBar extends StatelessWidget {
  /// Creates a [BlockTimelineBar].
  const BlockTimelineBar({
    super.key,
    required this.blocks,
    required this.selectedIndex,
    required this.totalDurationSec,
    required this.baseOffsetSec,
    required this.canDragRange,
    required this.onTapBlock,
    this.rangeStartSec,
    this.rangeEndSec,
    this.onDragStart,
    this.onDragUpdate,
    this.onDragEnd,
  });

  /// Extracted Morse blocks to render on the track timeline.
  final List<MorseBlockResult> blocks;

  /// Currently selected block index.
  final int selectedIndex;

  /// Total displayed track duration in seconds.
  final double totalDurationSec;

  /// Base track offset in seconds.
  final double baseOffsetSec;

  /// Whether horizontal dragging to select a range is enabled.
  final bool canDragRange;

  /// Callback invoked when the user taps a block segment.
  final ValueChanged<int> onTapBlock;

  /// Optional highlighted range start timestamp in seconds.
  final double? rangeStartSec;

  /// Optional highlighted range end timestamp in seconds.
  final double? rangeEndSec;

  /// Optional drag start callback with clamped track timestamp in seconds.
  final ValueChanged<double>? onDragStart;

  /// Optional drag update callback with clamped track timestamp in seconds.
  final ValueChanged<double>? onDragUpdate;

  /// Optional drag end callback.
  final VoidCallback? onDragEnd;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final Size barSize = Size(
          constraints.maxWidth,
          AppConstants.timelineBarHeight,
        );
        return MouseRegion(
          cursor: canDragRange
              ? SystemMouseCursors.precise
              : SystemMouseCursors.click,
          child: GestureDetector(
            onTapUp: (TapUpDetails details) => onTapBlock(
              hitTestBlock(
                dx: details.localPosition.dx,
                width: barSize.width,
                blocks: blocks,
                totalDuration: totalDurationSec,
                baseOffset: baseOffsetSec,
              ),
            ),
            onHorizontalDragStart: canDragRange && onDragStart != null
                ? (DragStartDetails d) => onDragStart!(
                      _dxToTimeSec(d.localPosition.dx, barSize.width),
                    )
                : null,
            onHorizontalDragUpdate: canDragRange && onDragUpdate != null
                ? (DragUpdateDetails d) => onDragUpdate!(
                      _dxToTimeSec(d.localPosition.dx, barSize.width),
                    )
                : null,
            onHorizontalDragEnd:
                canDragRange && onDragEnd != null ? (_) => onDragEnd!() : null,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(AppConstants.radiusSm),
              child: CustomPaint(
                size: barSize,
                painter: _BlockTimelinePainter(
                  blocks: blocks,
                  selectedIndex: selectedIndex,
                  totalDurationSec: totalDurationSec,
                  baseOffsetSec: baseOffsetSec,
                  rangeStartSec: rangeStartSec,
                  rangeEndSec: rangeEndSec,
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  double _dxToTimeSec(double dx, double width) {
    if (width <= 0.0) {
      return baseOffsetSec;
    }
    final double ratio = (dx / width).clamp(0.0, MathConstants.doubleOne);
    return baseOffsetSec + ratio * totalDurationSec;
  }

  /// Resolves the block index hit by horizontal tap position [dx].
  static int hitTestBlock({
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

class _BlockTimelinePainter extends CustomPainter {
  const _BlockTimelinePainter({
    required this.blocks,
    required this.selectedIndex,
    required this.totalDurationSec,
    required this.baseOffsetSec,
    this.rangeStartSec,
    this.rangeEndSec,
  });

  final List<MorseBlockResult> blocks;
  final int selectedIndex;
  final double totalDurationSec;
  final double baseOffsetSec;
  final double? rangeStartSec;
  final double? rangeEndSec;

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
      _drawSegment(canvas, size, blocks[i], i == selectedIndex, safeDur);
    }
    _drawRangeOverlay(canvas, size, safeDur);
  }

  void _drawSegment(
    Canvas canvas,
    Size size,
    MorseBlockResult block,
    bool selected,
    double safeDur,
  ) {
    final double startRatio =
        ((block.plotData.signalStartSec - baseOffsetSec) / safeDur)
            .clamp(0.0, MathConstants.doubleOne);
    final double endRatio =
        ((block.plotData.signalEndSec - baseOffsetSec) / safeDur)
            .clamp(0.0, MathConstants.doubleOne);
    final double left = startRatio * size.width;
    final double width = math.max(
      AppConstants.timelineMinSegmentWidth,
      (endRatio - startRatio) * size.width,
    );
    final RRect rrect = RRect.fromRectAndRadius(
      Rect.fromLTWH(
        left,
        AppConstants.spacingXxs,
        math.min(width, size.width - left),
        size.height - AppConstants.spacingXxs * MathConstants.doubleTwo,
      ),
      const Radius.circular(ChartConstants.labelBoxRadius),
    );
    final Color color = Color(
      selected
          ? ChartConstants.colorAccentCyan
          : ChartConstants.colorAccentEmerald,
    );
    canvas.drawRRect(
      rrect,
      Paint()
        ..color = color.withValues(
          alpha: selected
              ? AppConstants.opacityMuted
              : AppConstants.opacityBorder,
        ),
    );
    canvas.drawRRect(
      rrect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = selected
            ? AppConstants.borderWidthMedium
            : AppConstants.borderWidthThin
        ..color = color,
    );
  }

  void _drawRangeOverlay(Canvas canvas, Size size, double safeDur) {
    if (rangeStartSec == null || rangeEndSec == null) {
      return;
    }
    final double selStartRatio = ((rangeStartSec! - baseOffsetSec) / safeDur)
        .clamp(0.0, MathConstants.doubleOne);
    final double selEndRatio = ((rangeEndSec! - baseOffsetSec) / safeDur)
        .clamp(0.0, MathConstants.doubleOne);
    final double left = selStartRatio * size.width;
    final double right = selEndRatio * size.width;
    final Paint selEdge = Paint()
      ..color = const Color(ChartConstants.colorAccentCyan)
      ..strokeWidth = AppConstants.borderWidthMedium;
    canvas.drawRect(
      Rect.fromLTRB(left, 0.0, right, size.height),
      Paint()
        ..color = const Color(ChartConstants.colorAccentCyan)
            .withValues(alpha: AppConstants.opacityBorder),
    );
    canvas.drawLine(Offset(left, 0.0), Offset(left, size.height), selEdge);
    canvas.drawLine(Offset(right, 0.0), Offset(right, size.height), selEdge);
  }

  @override
  bool shouldRepaint(covariant _BlockTimelinePainter oldDelegate) {
    return oldDelegate.selectedIndex != selectedIndex ||
        oldDelegate.blocks.length != blocks.length ||
        oldDelegate.totalDurationSec != totalDurationSec ||
        oldDelegate.baseOffsetSec != baseOffsetSec ||
        oldDelegate.rangeStartSec != rangeStartSec ||
        oldDelegate.rangeEndSec != rangeEndSec;
  }
}
