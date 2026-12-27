import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../constants/chart_constants.dart';
import '../../constants/math_constants.dart';
import '../../constants/morse_tables.dart';
import '../../constants/ui_strings.dart';
import '../../models/pulse_event.dart';
import '../../models/waveform_plot_data.dart';
import 'waveform_painter.dart';

/// CustomPainter rendering the smoothed bandpass envelope, detection threshold,
/// and color-coded dot/dash pulse spans.
class EnvelopePainter extends CustomPainter {
  /// Creates an [EnvelopePainter].
  const EnvelopePainter({
    required this.plotData,
    required this.pulses,
    required this.showPulseLabels,
    this.playheadSec,
    this.hoverTimeSec,
  });

  /// Envelope curve and threshold data.
  final WaveformPlotData plotData;

  /// Detected and classified Morse pulses.
  final List<PulseEvent> pulses;

  /// Whether to render dot/dash duration tags above pulse spans.
  final bool showPulseLabels;

  /// Optional live playhead timestamp in seconds.
  final double? playheadSec;

  /// Optional hovered pointer timestamp in seconds.
  final double? hoverTimeSec;

  @override
  void paint(Canvas canvas, Size size) {
    final Rect rect = ChartDrawingUtils.plotRect(size);
    ChartDrawingUtils.drawChartFrame(
      canvas: canvas,
      size: size,
      rect: rect,
      title: UiStrings.chartTitleEnvelope,
      data: plotData,
      showTimeTicks: true,
    );

    final double yMax = math.max(
      MathConstants.normEpsilon,
      plotData.envelopePeak * ChartConstants.envelopeHeadroomFactor,
    );

    // Draw shaded dot/dash intervals behind the envelope curve.
    for (final PulseEvent pulse in pulses) {
      final double xStart =
          ChartDrawingUtils.timeToX(pulse.startSec, plotData, rect);
      final double xEnd =
          ChartDrawingUtils.timeToX(pulse.endSec, plotData, rect);
      final double spanWidth = math.max(MathConstants.doubleOne, xEnd - xStart);

      final Color fillColor = pulse.isDash
          ? const Color(ChartConstants.colorDashSpanFill)
          : const Color(ChartConstants.colorDotSpanFill);
      canvas.drawRect(
        Rect.fromLTWH(xStart, rect.top, spanWidth, rect.height),
        Paint()..color = fillColor,
      );

      if (showPulseLabels && spanWidth >= ChartConstants.pulseLabelMinWidth) {
        final String visualSymbol = pulse.isDash
            ? MorseTables.dashVisualSymbol
            : MorseTables.dotVisualSymbol;
        final String tag =
            '$visualSymbol${UiStrings.openParen}${pulse.durationMs.toStringAsFixed(MathConstants.decimalsZero)}${UiStrings.unitMilliseconds}${UiStrings.closeParen}';
        final double labelY = rect.bottom -
            ((plotData.envelopePeak * ChartConstants.pulseLabelHeightFactor) /
                    yMax) *
                rect.height;
        ChartDrawingUtils.drawText(
          canvas: canvas,
          text: tag,
          offset: Offset(
            (xStart + xEnd) * MathConstants.doubleHalf,
            math.max(rect.top + ChartConstants.tickLabelOffsetY, labelY - ChartConstants.badgeFontSize),
          ),
          fontSize: ChartConstants.badgeFontSize,
          color: pulse.isDash
              ? const Color(ChartConstants.colorDashSpanText)
              : const Color(ChartConstants.colorDotSpanText),
          bold: true,
          centerHorizontally: true,
        );
      }
    }

    // Draw horizontal detection threshold dashed line.
    final double thrY = rect.bottom -
        (plotData.envelopeThreshold / yMax).clamp(0.0, MathConstants.doubleOne) *
            rect.height;
    final Paint thrPaint = Paint()
      ..color = const Color(ChartConstants.colorThresholdLine)
      ..strokeWidth = ChartConstants.strokeThreshold;
    ChartDrawingUtils.drawHorizontalDashedLine(
      canvas: canvas,
      rect: rect,
      y: thrY,
      paint: thrPaint,
    );

    final double thresholdPercent = plotData.envelopePeak > MathConstants.normEpsilon
        ? (plotData.envelopeThreshold / plotData.envelopePeak) *
            MathConstants.doubleOneHundred
        : 0.0;
    ChartDrawingUtils.drawText(
      canvas: canvas,
      text:
          '${UiStrings.thresholdBadgePrefix}${thresholdPercent.toStringAsFixed(MathConstants.decimalsZero)}${UiStrings.unitPercent}',
      offset: Offset(
        rect.right - ChartConstants.carrierLabelOffsetX,
        math.max(
          rect.top + ChartConstants.tickLabelOffsetY,
          thrY - ChartConstants.carrierLabelOffsetY,
        ),
      ),
      fontSize: ChartConstants.badgeFontSize,
      color: const Color(ChartConstants.colorThresholdLine),
      bold: true,
      rightAlign: true,
      backgroundColor: const Color(ChartConstants.colorLabelBackground),
    );

    // Draw Y-axis labels.
    ChartDrawingUtils.drawText(
      canvas: canvas,
      text: yMax.toStringAsFixed(MathConstants.decimalsTwo),
      offset: Offset(rect.left - ChartConstants.tickLabelOffsetX, rect.top),
      fontSize: ChartConstants.axisFontSize,
      color: const Color(ChartConstants.colorTextSecondaryDark),
      rightAlign: true,
    );
    ChartDrawingUtils.drawText(
      canvas: canvas,
      text: 0.0.toStringAsFixed(MathConstants.decimalsOne),
      offset: Offset(
        rect.left - ChartConstants.tickLabelOffsetX,
        rect.bottom - ChartConstants.axisFontSize,
      ),
      fontSize: ChartConstants.axisFontSize,
      color: const Color(ChartConstants.colorTextSecondaryDark),
      rightAlign: true,
    );

    // Draw smoothed bandpass envelope line.
    if (plotData.envelopeTimesSec.isNotEmpty) {
      final Path path = Path();
      for (int i = 0; i < plotData.envelopeTimesSec.length; i++) {
        final double x = ChartDrawingUtils.timeToX(
          plotData.envelopeTimesSec[i],
          plotData,
          rect,
        );
        final double normVal =
            (plotData.envelopeValues[i] / yMax).clamp(0.0, MathConstants.doubleOne);
        final double y = rect.bottom - normVal * rect.height;
        if (i == 0) {
          path.moveTo(x, y);
        } else {
          path.lineTo(x, y);
        }
      }
      final Paint envPaint = Paint()
        ..color = const Color(ChartConstants.colorEnvelopeLine)
        ..style = PaintingStyle.stroke
        ..strokeWidth = ChartConstants.strokeEnvelope;
      canvas.drawPath(path, envPaint);
    }

    ChartDrawingUtils.drawOverlays(
      canvas: canvas,
      rect: rect,
      data: plotData,
      playheadSec: playheadSec,
      hoverTimeSec: hoverTimeSec,
    );
  }

  @override
  bool shouldRepaint(covariant EnvelopePainter oldDelegate) {
    return oldDelegate.plotData != plotData ||
        oldDelegate.pulses != pulses ||
        oldDelegate.showPulseLabels != showPulseLabels ||
        oldDelegate.playheadSec != playheadSec ||
        oldDelegate.hoverTimeSec != hoverTimeSec;
  }
}
