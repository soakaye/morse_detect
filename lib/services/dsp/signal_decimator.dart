import 'dart:math' as math;
import 'dart:typed_data';

import '../../constants/math_constants.dart';
import '../../constants/signal_constants.dart';
import '../morse/pulse_extractor.dart';
import 'butterworth_filter.dart';
import 'hilbert_envelope.dart';

/// Sample-indexed active signal interval within an envelope array.
class SampleSpan {
  /// Creates a [SampleSpan].
  const SampleSpan({required this.startSample, required this.endSample});

  final int startSample;
  final int endSample;
}

/// Min/max decimated waveform buckets aligned with track timestamps.
class DecimatedMinMax {
  /// Creates a [DecimatedMinMax].
  const DecimatedMinMax({
    required this.timesSec,
    required this.minValues,
    required this.maxValues,
  });

  final Float64List timesSec;
  final Float64List minValues;
  final Float64List maxValues;
}

/// Peak-preserving decimated envelope line aligned with track timestamps.
class DecimatedLine {
  /// Creates a [DecimatedLine].
  const DecimatedLine({required this.timesSec, required this.values});

  final Float64List timesSec;
  final Float64List values;
}

/// Helper utilities for flank-subtracted envelope extraction, active span
/// localization, slicing, normalization, and visualization decimation.
abstract final class SignalDecimator {
  /// Extracts a flank-subtracted quadrature Hilbert envelope around [carrierHz].
  static Float64List extractSmoothedEnvelope({
    required Float64List samples,
    required int sampleRateHz,
    required double carrierHz,
    double bandpassHalfWidthHz = SignalConstants.defaultBandpassHalfWidthHz,
  }) {
    final Float64List narrowFiltered = ButterworthFilter.bandpassFiltfilt(
      signal: samples,
      sampleRateHz: sampleRateHz,
      lowCutHz: carrierHz - bandpassHalfWidthHz,
      highCutHz: carrierHz + bandpassHalfWidthHz,
    );
    final int smoothSamples = math.max(
      MathConstants.intOne,
      (SignalConstants.envelopeSmoothWindowSec * sampleRateHz).round(),
    );
    final Float64List onEnv = HilbertEnvelope.computeQuadratureEnvelope(
      signal: narrowFiltered,
      sampleRateHz: sampleRateHz,
      centerFreqHz: carrierHz,
      smoothSamples: smoothSamples,
    );

    final double nyquistHz = sampleRateHz / MathConstants.doubleTwo;
    final double lowFlankLow = carrierHz - SignalConstants.flankOuterOffsetHz;
    final double lowFlankHigh = carrierHz - SignalConstants.flankInnerOffsetHz;
    final double highFlankLow = carrierHz + SignalConstants.flankInnerOffsetHz;
    final double highFlankHigh = carrierHz + SignalConstants.flankOuterOffsetHz;
    final bool hasLowFlank =
        lowFlankLow >= SignalConstants.nyquistSafetyMarginHz;
    final bool hasHighFlank =
        highFlankHigh <= nyquistHz - SignalConstants.nyquistSafetyMarginHz;
    if (!hasLowFlank && !hasHighFlank) {
      return onEnv;
    }

    final int flankSmooth = math.max(
      MathConstants.intOne,
      (SignalConstants.flankSmoothWindowSec * sampleRateHz).round(),
    );
    final Float64List? lowEnv = hasLowFlank
        ? _flankEnvelope(samples, sampleRateHz, lowFlankLow, lowFlankHigh, flankSmooth)
        : null;
    final Float64List? highEnv = hasHighFlank
        ? _flankEnvelope(samples, sampleRateHz, highFlankLow, highFlankHigh, flankSmooth)
        : null;

    final Float64List cleaned = Float64List(onEnv.length);
    for (int i = 0; i < onEnv.length; i++) {
      final double flank = lowEnv != null && highEnv != null
          ? math.min(lowEnv[i], highEnv[i])
          : (lowEnv != null ? lowEnv[i] : highEnv![i]);
      cleaned[i] = math.max(
        0.0,
        onEnv[i] - SignalConstants.flankSubtractionGain * flank,
      );
    }
    return cleaned;
  }

  static Float64List _flankEnvelope(
    Float64List samples,
    int sampleRateHz,
    double lowHz,
    double highHz,
    int smoothSamples,
  ) {
    final Float64List filtered = ButterworthFilter.bandpassFiltfilt(
      signal: samples,
      sampleRateHz: sampleRateHz,
      lowCutHz: lowHz,
      highCutHz: highHz,
    );
    return HilbertEnvelope.computeQuadratureEnvelope(
      signal: filtered,
      sampleRateHz: sampleRateHz,
      centerFreqHz: (lowHz + highHz) * MathConstants.doubleHalf,
      smoothSamples: smoothSamples,
    );
  }

  /// Locates the first and last active sample above the adaptive threshold.
  static SampleSpan locateActiveSpan({
    required Float64List envelope,
    required int sampleRateHz,
    required double thresholdRatio,
    required double minPulseMs,
    int? anchorStartSample,
    int? anchorEndSample,
  }) {
    if (envelope.isEmpty) {
      return const SampleSpan(startSample: 0, endSample: 0);
    }
    final int scanStart = anchorStartSample != null
        ? math.max(0, math.min(anchorStartSample, envelope.length))
        : 0;
    final int scanEnd = anchorEndSample != null
        ? math.max(scanStart, math.min(anchorEndSample, envelope.length))
        : envelope.length;
    final Float64List refEnvelope =
        (scanEnd - scanStart >= SignalConstants.minAnalysisSamples)
            ? Float64List.sublistView(envelope, scanStart, scanEnd)
            : envelope;

    final ({double highThreshold, double lowThreshold, double robustHigh})
        thresholds = PulseExtractor.computeEnvelopeThresholds(
      envelope: refEnvelope,
      thresholdRatio: math.min(
        thresholdRatio,
        SignalConstants.autoRegionActiveRatio,
      ),
    );
    if (thresholds.robustHigh <= MathConstants.normEpsilon) {
      return SampleSpan(startSample: scanStart, endSample: scanEnd);
    }

    final int minRunSamples = math.max(
      SignalConstants.autoRegionMinSamples,
      ((minPulseMs / MathConstants.millisecondsPerSecond) * sampleRateHz)
          .round(),
    );
    int firstActive = MathConstants.intMinusOne;
    int lastActive = MathConstants.intMinusOne;
    int runStart = MathConstants.intMinusOne;

    for (int i = scanStart; i < scanEnd; i++) {
      final bool isActive = envelope[i] > thresholds.highThreshold;
      if (isActive && runStart < 0) {
        runStart = i;
      } else if (!isActive && runStart >= 0) {
        if (i - runStart >= minRunSamples) {
          firstActive = firstActive < 0 ? runStart : firstActive;
          lastActive = i;
        }
        runStart = MathConstants.intMinusOne;
      }
    }
    if (runStart >= 0 && scanEnd - runStart >= minRunSamples) {
      firstActive = firstActive < 0 ? runStart : firstActive;
      lastActive = scanEnd;
    }
    if (firstActive < 0 || lastActive <= firstActive) {
      return SampleSpan(startSample: scanStart, endSample: scanEnd);
    }
    return SampleSpan(startSample: firstActive, endSample: lastActive);
  }

  /// Copies [[start], [end]] from [source] into a new [Float64List].
  static Float64List slice(Float64List source, int start, int end) {
    final int len = math.max(0, end - start);
    final Float64List out = Float64List(len);
    for (int i = 0; i < len; i++) {
      out[i] = source[start + i];
    }
    return out;
  }

  /// Normalizes [source] so its peak magnitude matches [targetGain].
  static Float64List normalizePeak(Float64List source, double targetGain) {
    double maxAbs = 0.0;
    for (int i = 0; i < source.length; i++) {
      final double absVal = source[i].abs();
      if (absVal > maxAbs) {
        maxAbs = absVal;
      }
    }
    final double scale = targetGain / (maxAbs + MathConstants.normEpsilon);
    final Float64List out = Float64List(source.length);
    for (int i = 0; i < source.length; i++) {
      out[i] = source[i] * scale;
    }
    return out;
  }

  /// Decimates raw samples into min/max peak buckets for crisp canvas rendering.
  static DecimatedMinMax decimateMinMax({
    required Float64List samples,
    required int sampleRateHz,
    required double startOffsetSec,
    required int maxBuckets,
  }) {
    final int n = samples.length;
    final int buckets = math.min(n, maxBuckets);
    final Float64List times = Float64List(buckets);
    final Float64List mins = Float64List(buckets);
    final Float64List maxs = Float64List(buckets);

    for (int b = 0; b < buckets; b++) {
      final int startIdx = (b * n) ~/ buckets;
      final int endIdx = math.max(
        startIdx + MathConstants.intOne,
        ((b + MathConstants.intOne) * n) ~/ buckets,
      );
      double minVal = samples[startIdx];
      double maxVal = samples[startIdx];
      for (int i = startIdx + MathConstants.intOne; i < endIdx && i < n; i++) {
        final double val = samples[i];
        if (val < minVal) {
          minVal = val;
        }
        if (val > maxVal) {
          maxVal = val;
        }
      }
      final double midSample = (startIdx + endIdx) * MathConstants.doubleHalf;
      times[b] = startOffsetSec + midSample / sampleRateHz;
      mins[b] = minVal;
      maxs[b] = maxVal;
    }
    return DecimatedMinMax(timesSec: times, minValues: mins, maxValues: maxs);
  }

  /// Decimates an envelope into peak-preserving points for line rendering.
  static DecimatedLine decimateMaxEnvelope({
    required Float64List samples,
    required int sampleRateHz,
    required double startOffsetSec,
    required int maxPoints,
  }) {
    final int n = samples.length;
    final int count = math.min(n, maxPoints);
    final Float64List times = Float64List(count);
    final Float64List values = Float64List(count);

    for (int b = 0; b < count; b++) {
      final int startIdx = (b * n) ~/ count;
      final int endIdx = math.max(
        startIdx + MathConstants.intOne,
        ((b + MathConstants.intOne) * n) ~/ count,
      );
      double maxVal = samples[startIdx];
      for (int i = startIdx + MathConstants.intOne; i < endIdx && i < n; i++) {
        if (samples[i] > maxVal) {
          maxVal = samples[i];
        }
      }
      final double midSample = (startIdx + endIdx) * MathConstants.doubleHalf;
      times[b] = startOffsetSec + midSample / sampleRateHz;
      values[b] = maxVal;
    }
    return DecimatedLine(timesSec: times, values: values);
  }
}
