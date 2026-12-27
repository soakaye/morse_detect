import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../constants/chart_constants.dart';
import '../../constants/math_constants.dart';
import '../../constants/signal_constants.dart';
import '../../constants/ui_strings.dart';
import '../../models/waveform_plot_data.dart';
import 'waveform_painter.dart';

/// CustomPainter rendering the STFT spectrogram heatmap with carrier indicator.
class SpectrogramPainter extends CustomPainter {
  /// Creates a [SpectrogramPainter].
  const SpectrogramPainter({
    required this.plotData,
    required this.carrierFrequencyHz,
    this.playheadSec,
    this.hoverTimeSec,
  });

  /// Spectrogram grid and window bounds.
  final WaveformPlotData plotData;

  /// Detected or overridden carrier tone frequency in Hertz.
  final double carrierFrequencyHz;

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
      title: UiStrings.chartTitleSpectrogram,
      data: plotData,
      showTimeTicks: false,
    );

    final int freqCount = plotData.spectrogramFreqsHz.length;
    final int timeCount = plotData.spectrogramTimesSec.length;
    final double maxFreqHz = plotData.spectrogramDisplayMaxHz;

    if (freqCount > 0 && timeCount > 0 && maxFreqHz > 0.0) {
      final double cellWidth = math.max(
        ChartConstants.spectrogramMinCellExtent,
        rect.width / timeCount,
      );
      final double cellHeight = math.max(
        ChartConstants.spectrogramMinCellExtent,
        rect.height / freqCount,
      );
      const double dbRange =
          SignalConstants.spectrogramMaxDb - SignalConstants.spectrogramMinDb;
      final Paint cellPaint = Paint()..style = PaintingStyle.fill;

      for (int fIdx = 0; fIdx < freqCount; fIdx++) {
        final double freqHz = plotData.spectrogramFreqsHz[fIdx];
        final double normFreq = (freqHz / maxFreqHz).clamp(
          0.0,
          MathConstants.doubleOne,
        );
        final double yBottom = rect.bottom - normFreq * rect.height;
        final double yTop = math.max(rect.top, yBottom - cellHeight);
        final int rowOffset = fIdx * timeCount;

        for (int tIdx = 0; tIdx < timeCount; tIdx++) {
          final double db = plotData.spectrogramDbMatrix[rowOffset + tIdx];
          final double normalized =
              ((db - SignalConstants.spectrogramMinDb) / dbRange)
                  .clamp(0.0, MathConstants.doubleOne);
          cellPaint.color = _sampleMagmaColor(normalized);

          final double xCenter = ChartDrawingUtils.timeToX(
            plotData.spectrogramTimesSec[tIdx],
            plotData,
            rect,
          );
          final double xLeft = math.max(
            rect.left,
            xCenter - cellWidth * MathConstants.doubleHalf,
          );
          final double drawWidth = math.min(rect.right - xLeft, cellWidth + MathConstants.doubleOne);
          if (drawWidth > 0.0) {
            canvas.drawRect(
              Rect.fromLTWH(xLeft, yTop, drawWidth, yBottom - yTop + MathConstants.doubleOne),
              cellPaint,
            );
          }
        }
      }
    }

    // Frequency axis labels.
    for (int i = 0; i <= ChartConstants.horizontalGridCount; i++) {
      final double frac = i / ChartConstants.horizontalGridCount;
      final double freqVal = maxFreqHz * (MathConstants.doubleOne - frac);
      final double y = rect.top + rect.height * frac;
      ChartDrawingUtils.drawText(
        canvas: canvas,
        text: freqVal.toStringAsFixed(MathConstants.decimalsZero),
        offset: Offset(
          rect.left - ChartConstants.tickLabelOffsetX,
          y - ChartConstants.axisFontSize * MathConstants.doubleHalf,
        ),
        fontSize: ChartConstants.axisFontSize,
        color: const Color(ChartConstants.colorTextSecondaryDark),
        rightAlign: true,
      );
    }

    // Draw carrier frequency dashed indicator line and badge.
    if (maxFreqHz > 0.0 && carrierFrequencyHz <= maxFreqHz) {
      final double carrierNorm =
          (carrierFrequencyHz / maxFreqHz).clamp(0.0, MathConstants.doubleOne);
      final double carrierY = rect.bottom - carrierNorm * rect.height;
      final Paint carrierPaint = Paint()
        ..color = const Color(ChartConstants.colorCarrierLine)
        ..strokeWidth = ChartConstants.strokeCarrier;
      ChartDrawingUtils.drawHorizontalDashedLine(
        canvas: canvas,
        rect: rect,
        y: carrierY,
        paint: carrierPaint,
      );

      final String badgeText =
          '${UiStrings.carrierBadgePrefix}${carrierFrequencyHz.toStringAsFixed(MathConstants.decimalsOne)}${UiStrings.unitHz}';
      final double badgeY = math.max(
        rect.top + ChartConstants.tickLabelOffsetY,
        carrierY - ChartConstants.carrierLabelOffsetY,
      );
      ChartDrawingUtils.drawText(
        canvas: canvas,
        text: badgeText,
        offset: Offset(rect.left + ChartConstants.carrierLabelOffsetX, badgeY),
        fontSize: ChartConstants.badgeFontSize,
        color: const Color(ChartConstants.colorCarrierLine),
        bold: true,
        backgroundColor: const Color(ChartConstants.colorLabelBackground),
      );
    }

    ChartDrawingUtils.drawOverlays(
      canvas: canvas,
      rect: rect,
      data: plotData,
      playheadSec: playheadSec,
      hoverTimeSec: hoverTimeSec,
    );
  }

  static Color _sampleMagmaColor(double t) {
    const List<List<int>> stops = ChartConstants.magmaColorStops;
    final int lastIndex = stops.length - MathConstants.intOne;
    final double scaled = t * lastIndex;
    final int lowIdx = scaled.floor().clamp(0, lastIndex);
    final int highIdx = math.min(lastIndex, lowIdx + MathConstants.intOne);
    final double localT = scaled - lowIdx;

    final List<int> c0 = stops[lowIdx];
    final List<int> c1 = stops[highIdx];
    final int red = _lerpChannel(
      c0[ChartConstants.rgbIndexRed],
      c1[ChartConstants.rgbIndexRed],
      localT,
    );
    final int green = _lerpChannel(
      c0[ChartConstants.rgbIndexGreen],
      c1[ChartConstants.rgbIndexGreen],
      localT,
    );
    final int blue = _lerpChannel(
      c0[ChartConstants.rgbIndexBlue],
      c1[ChartConstants.rgbIndexBlue],
      localT,
    );
    return Color.fromARGB(ChartConstants.alphaOpaque, red, green, blue);
  }

  static int _lerpChannel(int a, int b, double t) {
    return (a + (b - a) * t).round().clamp(0, MathConstants.intMaxByte);
  }

  @override
  bool shouldRepaint(covariant SpectrogramPainter oldDelegate) {
    return oldDelegate.plotData != plotData ||
        oldDelegate.carrierFrequencyHz != carrierFrequencyHz ||
        oldDelegate.playheadSec != playheadSec ||
        oldDelegate.hoverTimeSec != hoverTimeSec;
  }
}
