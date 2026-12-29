import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../constants/chart_constants.dart';
import '../../constants/math_constants.dart';
import '../../constants/ui_strings.dart';
import '../../models/waveform_plot_data.dart';

/// Shared geometry and drawing helpers for synchronized signal charts.
abstract final class ChartDrawingUtils {
  /// Returns the inner plotting rectangle inside [size].
  static Rect plotRect(Size size) {
    final double width = math.max(
      MathConstants.doubleOne,
      size.width -
          ChartConstants.plotPaddingLeft -
          ChartConstants.plotPaddingRight,
    );
    final double height = math.max(
      MathConstants.doubleOne,
      size.height -
          ChartConstants.plotPaddingTop -
          ChartConstants.plotPaddingBottom,
    );
    return Rect.fromLTWH(
      ChartConstants.plotPaddingLeft,
      ChartConstants.plotPaddingTop,
      width,
      height,
    );
  }

  /// Maps a track timestamp [timeSec] to horizontal canvas coordinate.
  static double timeToX(double timeSec, WaveformPlotData data, Rect rect) {
    final double duration = data.windowDurationSec;
    if (duration <= MathConstants.normEpsilon) {
      return rect.left;
    }
    final double ratio = ((timeSec - data.windowStartSec) / duration)
        .clamp(0.0, MathConstants.doubleOne);
    return rect.left + ratio * rect.width;
  }

  /// Maps a horizontal canvas position [dx] back to track timestamp in seconds.
  static double? xToTime(double dx, WaveformPlotData data, Size size) {
    final Rect rect = plotRect(size);
    if (dx < rect.left || dx > rect.right || rect.width <= 0.0) {
      return null;
    }
    final double ratio = (dx - rect.left) / rect.width;
    return data.windowStartSec + ratio * data.windowDurationSec;
  }

  /// Paints background fill, gridlines, border axes, and chart title.
  static void drawChartFrame({
    required Canvas canvas,
    required Size size,
    required Rect rect,
    required String title,
    required WaveformPlotData data,
    required bool showTimeTicks,
  }) {
    final Paint bgPaint = Paint()
      ..color = const Color(ChartConstants.colorCanvasBackground);
    canvas.drawRect(Offset.zero & size, bgPaint);

    final Paint gridPaint = Paint()
      ..color = const Color(ChartConstants.colorGridLine)
      ..strokeWidth = ChartConstants.strokeGrid;

    for (int i = 0; i <= ChartConstants.horizontalGridCount; i++) {
      final double y =
          rect.top + (rect.height * i) / ChartConstants.horizontalGridCount;
      canvas.drawLine(Offset(rect.left, y), Offset(rect.right, y), gridPaint);
    }

    for (int i = 0; i <= ChartConstants.verticalGridCount; i++) {
      final double x =
          rect.left + (rect.width * i) / ChartConstants.verticalGridCount;
      canvas.drawLine(Offset(x, rect.top), Offset(x, rect.bottom), gridPaint);

      if (showTimeTicks) {
        final double timeVal = data.windowStartSec +
            (data.windowDurationSec * i) / ChartConstants.verticalGridCount;
        final String label =
            '${timeVal.toStringAsFixed(MathConstants.decimalsTwo)}${UiStrings.unitSecondsCompact}';
        drawText(
          canvas: canvas,
          text: label,
          offset: Offset(x, rect.bottom + ChartConstants.tickLabelOffsetY),
          fontSize: ChartConstants.axisFontSize,
          color: const Color(ChartConstants.colorTextSecondaryDark),
          centerHorizontally: true,
        );
      }
    }

    final Paint axisPaint = Paint()
      ..color = const Color(ChartConstants.colorAxisLine)
      ..style = PaintingStyle.stroke
      ..strokeWidth = ChartConstants.strokeAxis;
    canvas.drawRect(rect, axisPaint);

    drawText(
      canvas: canvas,
      text: title,
      offset: Offset(rect.left, ChartConstants.tickLabelOffsetY),
      fontSize: ChartConstants.titleFontSize,
      color: const Color(ChartConstants.colorTextPrimaryDark),
      bold: true,
    );
  }

  /// Draws a horizontal dashed line across [rect] at vertical coordinate [y].
  static void drawHorizontalDashedLine({
    required Canvas canvas,
    required Rect rect,
    required double y,
    required Paint paint,
  }) {
    double x = rect.left;
    const double step =
        ChartConstants.dashSegmentLength + ChartConstants.dashGapLength;
    while (x < rect.right) {
      final double xEnd = math.min(
        rect.right,
        x + ChartConstants.dashSegmentLength,
      );
      canvas.drawLine(Offset(x, y), Offset(xEnd, y), paint);
      x += step;
    }
  }

  /// Draws the vertical playhead line, optional hover crosshair line, and
  /// optional dragged time-range selection highlight.
  static void drawOverlays({
    required Canvas canvas,
    required Rect rect,
    required WaveformPlotData data,
    double? playheadSec,
    double? hoverTimeSec,
    double? rangeStartSec,
    double? rangeEndSec,
  }) {
    if (rangeStartSec != null && rangeEndSec != null) {
      final double low = math.min(rangeStartSec, rangeEndSec);
      final double high = math.max(rangeStartSec, rangeEndSec);
      if (high > data.windowStartSec && low < data.windowEndSec) {
        final double left = timeToX(low, data, rect);
        final double right = timeToX(high, data, rect);
        final Rect selRect = Rect.fromLTRB(left, rect.top, right, rect.bottom);
        final Paint selFill = Paint()
          ..color = const Color(ChartConstants.colorAccentCyan)
              .withValues(alpha: ChartConstants.selectionOverlayAlpha);
        final Paint selEdge = Paint()
          ..color = const Color(ChartConstants.colorAccentCyan)
          ..strokeWidth = ChartConstants.strokePlayhead;
        canvas.drawRect(selRect, selFill);
        canvas.drawLine(Offset(left, rect.top), Offset(left, rect.bottom), selEdge);
        canvas.drawLine(Offset(right, rect.top), Offset(right, rect.bottom), selEdge);
      }
    }

    if (hoverTimeSec != null &&
        hoverTimeSec >= data.windowStartSec &&
        hoverTimeSec <= data.windowEndSec) {
      final double hx = timeToX(hoverTimeSec, data, rect);
      final Paint hoverPaint = Paint()
        ..color = const Color(ChartConstants.colorHoverCrosshair)
        ..strokeWidth = ChartConstants.strokeCrosshair;
      canvas.drawLine(Offset(hx, rect.top), Offset(hx, rect.bottom), hoverPaint);
    }

    if (playheadSec != null &&
        playheadSec >= data.windowStartSec &&
        playheadSec <= data.windowEndSec) {
      final double px = timeToX(playheadSec, data, rect);
      final Paint playPaint = Paint()
        ..color = const Color(ChartConstants.colorPlayheadLine)
        ..strokeWidth = ChartConstants.strokePlayhead;
      canvas.drawLine(Offset(px, rect.top), Offset(px, rect.bottom), playPaint);
    }
  }

  /// Paints left-aligned, centered, or right-aligned canvas text.
  static void drawText({
    required Canvas canvas,
    required String text,
    required Offset offset,
    required double fontSize,
    required Color color,
    bool bold = false,
    bool centerHorizontally = false,
    bool rightAlign = false,
    Color? backgroundColor,
  }) {
    final TextPainter painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: color,
          fontSize: fontSize,
          fontWeight: bold ? FontWeight.w600 : FontWeight.w400,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();

    double dx = offset.dx;
    if (centerHorizontally) {
      dx -= painter.width * MathConstants.doubleHalf;
    } else if (rightAlign) {
      dx -= painter.width;
    }

    if (backgroundColor != null) {
      final RRect bgRect = RRect.fromRectAndRadius(
        Rect.fromLTWH(
          dx - ChartConstants.labelBoxPaddingH,
          offset.dy - ChartConstants.labelBoxPaddingV,
          painter.width +
              ChartConstants.labelBoxPaddingH * MathConstants.doubleTwo,
          painter.height +
              ChartConstants.labelBoxPaddingV * MathConstants.doubleTwo,
        ),
        const Radius.circular(ChartConstants.labelBoxRadius),
      );
      canvas.drawRRect(bgRect, Paint()..color = backgroundColor);
    }

    painter.paint(canvas, Offset(dx, offset.dy));
  }
}

/// Lightweight overlay painter rendering only the live playhead and hover
/// crosshair above cached static signal chart canvases.
class ChartOverlayPainter extends CustomPainter {
  /// Creates a [ChartOverlayPainter].
  const ChartOverlayPainter({
    required this.plotData,
    this.playheadSec,
    this.hoverTimeSec,
    this.rangeStartSec,
    this.rangeEndSec,
  });

  /// Time bounds used to project timestamps onto the plot rectangle.
  final WaveformPlotData plotData;

  /// Optional live playback position on the track timeline in seconds.
  final double? playheadSec;

  /// Optional hovered pointer timestamp in seconds.
  final double? hoverTimeSec;

  /// Optional dragged selection range start timestamp in seconds.
  final double? rangeStartSec;

  /// Optional dragged selection range end timestamp in seconds.
  final double? rangeEndSec;

  @override
  void paint(Canvas canvas, Size size) {
    final Rect rect = ChartDrawingUtils.plotRect(size);
    ChartDrawingUtils.drawOverlays(
      canvas: canvas,
      rect: rect,
      data: plotData,
      playheadSec: playheadSec,
      hoverTimeSec: hoverTimeSec,
      rangeStartSec: rangeStartSec,
      rangeEndSec: rangeEndSec,
    );
  }

  @override
  bool shouldRepaint(covariant ChartOverlayPainter oldDelegate) {
    return oldDelegate.plotData != plotData ||
        oldDelegate.playheadSec != playheadSec ||
        oldDelegate.hoverTimeSec != hoverTimeSec ||
        oldDelegate.rangeStartSec != rangeStartSec ||
        oldDelegate.rangeEndSec != rangeEndSec;
  }
}

/// CustomPainter rendering the static raw surrounding audio waveform and span.
class WaveformPainter extends CustomPainter {
  /// Creates a [WaveformPainter].
  const WaveformPainter({required this.plotData});

  /// Decimated surrounding waveform data.
  final WaveformPlotData plotData;

  @override
  void paint(Canvas canvas, Size size) {
    final Rect rect = ChartDrawingUtils.plotRect(size);
    final String rangeText =
        '${UiStrings.chartTitleRawWaveform}${UiStrings.openParen}${plotData.windowStartSec.toStringAsFixed(MathConstants.decimalsTwo)}${UiStrings.unitSecondsCompact}${UiStrings.dashRangeSeparator}${plotData.windowEndSec.toStringAsFixed(MathConstants.decimalsTwo)}${UiStrings.unitSecondsCompact}${UiStrings.closeParen}';

    ChartDrawingUtils.drawChartFrame(
      canvas: canvas,
      size: size,
      rect: rect,
      title: rangeText,
      data: plotData,
      showTimeTicks: false,
    );

    // Highlight detected Morse burst span inside the surrounding window.
    final double sigStartX = ChartDrawingUtils.timeToX(
      plotData.signalStartSec,
      plotData,
      rect,
    );
    final double sigEndX = ChartDrawingUtils.timeToX(
      plotData.signalEndSec,
      plotData,
      rect,
    );
    if (sigEndX > sigStartX) {
      final Rect spanRect = Rect.fromLTRB(
        sigStartX,
        rect.top,
        sigEndX,
        rect.bottom,
      );
      canvas.drawRect(
        spanRect,
        Paint()..color = const Color(ChartConstants.colorWaveformRegionFill),
      );
      final Paint borderPaint = Paint()
        ..color = const Color(ChartConstants.colorWaveformRegionBorder)
        ..strokeWidth = ChartConstants.strokeAxis;
      canvas.drawLine(
        Offset(sigStartX, rect.top),
        Offset(sigStartX, rect.bottom),
        borderPaint,
      );
      canvas.drawLine(
        Offset(sigEndX, rect.top),
        Offset(sigEndX, rect.bottom),
        borderPaint,
      );
    }

    double maxAbs = MathConstants.normEpsilon;
    for (int i = 0; i < plotData.waveformMinValues.length; i++) {
      final double absMin = plotData.waveformMinValues[i].abs();
      final double absMax = plotData.waveformMaxValues[i].abs();
      if (absMin > maxAbs) {
        maxAbs = absMin;
      }
      if (absMax > maxAbs) {
        maxAbs = absMax;
      }
    }
    final double yLimit = math.max(
      ChartConstants.zeroLineAmpMax * MathConstants.doubleQuarter,
      maxAbs * ChartConstants.waveformAmpPadding,
    );

    // Draw Y-axis min, zero, and max amplitude labels.
    ChartDrawingUtils.drawText(
      canvas: canvas,
      text: yLimit.toStringAsFixed(MathConstants.decimalsTwo),
      offset: Offset(
        rect.left - ChartConstants.tickLabelOffsetX,
        rect.top,
      ),
      fontSize: ChartConstants.axisFontSize,
      color: const Color(ChartConstants.colorTextSecondaryDark),
      rightAlign: true,
    );
    ChartDrawingUtils.drawText(
      canvas: canvas,
      text: 0.0.toStringAsFixed(MathConstants.decimalsOne),
      offset: Offset(
        rect.left - ChartConstants.tickLabelOffsetX,
        rect.center.dy - ChartConstants.axisFontSize * MathConstants.doubleHalf,
      ),
      fontSize: ChartConstants.axisFontSize,
      color: const Color(ChartConstants.colorTextSecondaryDark),
      rightAlign: true,
    );
    ChartDrawingUtils.drawText(
      canvas: canvas,
      text: (-yLimit).toStringAsFixed(MathConstants.decimalsTwo),
      offset: Offset(
        rect.left - ChartConstants.tickLabelOffsetX,
        rect.bottom - ChartConstants.axisFontSize,
      ),
      fontSize: ChartConstants.axisFontSize,
      color: const Color(ChartConstants.colorTextSecondaryDark),
      rightAlign: true,
    );

    // Draw vertical min-to-max peak sticks for crisp high-frequency waveforms.
    final Paint wavePaint = Paint()
      ..color = const Color(ChartConstants.colorWaveformLine)
      ..strokeWidth = ChartConstants.strokeWaveform;

    final int count = plotData.waveformTimesSec.length;
    final double centerY = rect.center.dy;
    final double halfHeight = rect.height * MathConstants.doubleHalf;

    for (int i = 0; i < count; i++) {
      final double x = ChartDrawingUtils.timeToX(
        plotData.waveformTimesSec[i],
        plotData,
        rect,
      );
      final double yTop =
          centerY - (plotData.waveformMaxValues[i] / yLimit) * halfHeight;
      final double yBottom =
          centerY - (plotData.waveformMinValues[i] / yLimit) * halfHeight;
      canvas.drawLine(
        Offset(x, yTop.clamp(rect.top, rect.bottom)),
        Offset(x, yBottom.clamp(rect.top, rect.bottom)),
        wavePaint,
      );
    }

  }

  @override
  bool shouldRepaint(covariant WaveformPainter oldDelegate) {
    return oldDelegate.plotData != plotData;
  }
}
