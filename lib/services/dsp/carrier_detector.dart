import 'dart:math' as math;
import 'dart:typed_data';

import '../../constants/math_constants.dart';
import '../../constants/signal_constants.dart';
import '../../constants/ui_strings.dart';
import 'fft_engine.dart';
import 'morse_region_detector.dart';

/// Pure-Dart carrier tone estimator using FFT or Welch-averaged spectra with
/// optional steady-tone exclusion bands and narrowband purity ranking.
abstract final class CarrierDetector {
  /// Detects the dominant single-tone carrier frequency in [[minHz], [maxHz]].
  static double detect({
    required Float64List samples,
    required int sampleRateHz,
    double minHz = SignalConstants.defaultMinCarrierHz,
    double maxHz = SignalConstants.defaultMaxCarrierHz,
    List<FreqExclusionRange> excludedFreqRanges = const <FreqExclusionRange>[],
    bool preferNarrowbandPure = false,
  }) {
    if (samples.length < SignalConstants.minAnalysisSamples) {
      throw const FormatException(UiStrings.errorAudioTooShort);
    }

    final ({int fftSize, Float64List magnitudes}) spectrum =
        _computeSpectrum(samples);
    final double freqStep = sampleRateHz / spectrum.fftSize;
    final int minBin = math.max(
      MathConstants.intOne,
      (minHz / freqStep).ceil(),
    );
    final int maxBin = math.min(
      spectrum.magnitudes.length - MathConstants.intOne,
      (maxHz / freqStep).floor(),
    );
    if (minBin >= maxBin) {
      return minHz;
    }

    final int peakBin = preferNarrowbandPure
        ? _findNarrowbandPeakBin(
            magnitudes: spectrum.magnitudes,
            minBin: minBin,
            maxBin: maxBin,
            freqStep: freqStep,
            excludedFreqRanges: excludedFreqRanges,
          )
        : _findMaxMagnitudeBin(
            magnitudes: spectrum.magnitudes,
            minBin: minBin,
            maxBin: maxBin,
            freqStep: freqStep,
            excludedFreqRanges: excludedFreqRanges,
          );

    return _refinePeakFrequency(
      magnitudes: spectrum.magnitudes,
      peakBin: peakBin,
      minBin: minBin,
      maxBin: maxBin,
      freqStep: freqStep,
    );
  }

  static ({int fftSize, Float64List magnitudes}) _computeSpectrum(
    Float64List samples,
  ) {
    if (samples.length <= SignalConstants.carrierFftMaxSize) {
      final int fftSize = FftEngine.nextPowerOfTwo(samples.length);
      return (
        fftSize: fftSize,
        magnitudes: FftEngine.realMagnitudeSpectrum(samples, fftSize),
      );
    }
    const int fftSize = SignalConstants.carrierFftMaxSize;
    const int binCount =
        (fftSize ~/ MathConstants.intTwo) + MathConstants.intOne;
    final Float64List magnitudes = Float64List(binCount);
    final Float64List hann = FftEngine.hannWindow(fftSize);
    final Float64List realBuf = Float64List(fftSize);
    final Float64List imagBuf = Float64List(fftSize);
    final int maxStart = samples.length - fftSize;
    const int segCount = SignalConstants.carrierWelchMaxSegments;

    for (int seg = 0; seg < segCount; seg++) {
      final int offset = segCount > MathConstants.intOne
          ? (seg * maxStart) ~/ (segCount - MathConstants.intOne)
          : 0;
      for (int i = 0; i < fftSize; i++) {
        realBuf[i] = samples[offset + i] * hann[i];
        imagBuf[i] = 0.0;
      }
      FftEngine.transformInPlace(realBuf, imagBuf);
      for (int bin = 0; bin < binCount; bin++) {
        final double re = realBuf[bin];
        final double im = imagBuf[bin];
        magnitudes[bin] += math.sqrt(re * re + im * im);
      }
    }
    const double invSegs = MathConstants.doubleOne / segCount;
    for (int bin = 0; bin < binCount; bin++) {
      magnitudes[bin] *= invSegs;
    }
    return (fftSize: fftSize, magnitudes: magnitudes);
  }

  static int _findNarrowbandPeakBin({
    required Float64List magnitudes,
    required int minBin,
    required int maxBin,
    required double freqStep,
    required List<FreqExclusionRange> excludedFreqRanges,
  }) {
    int peakBin = MathConstants.intMinusOne;
    double peakScore = MathConstants.doubleMinusOne;
    final List<double> flankScratch = <double>[];

    for (int bin = minBin; bin <= maxBin; bin++) {
      if (_isExcludedFreq(bin * freqStep, excludedFreqRanges)) {
        continue;
      }
      final double flankMed =
          _localFlankMedian(magnitudes, bin, flankScratch);
      final double prom = magnitudes[bin] / flankMed;
      final double subRatio = _subharmonicPenaltyRatio(magnitudes, bin);
      final double score = prom /
          (MathConstants.doubleOne +
              SignalConstants.manualCarrierHarmonicPenaltyWeight * subRatio);
      if (score > peakScore) {
        peakScore = score;
        peakBin = bin;
      }
    }
    return peakBin >= 0
        ? peakBin
        : _findRawMaxBin(magnitudes, minBin, maxBin);
  }

  static double _localFlankMedian(
    Float64List magnitudes,
    int bin,
    List<double> scratch,
  ) {
    scratch.clear();
    final int leftOuter = math.max(
      MathConstants.intOne,
      bin - SignalConstants.manualCarrierFlankOuterBins,
    );
    final int leftInner = bin - SignalConstants.manualCarrierFlankExcludeBins;
    final int rightInner = bin + SignalConstants.manualCarrierFlankExcludeBins;
    final int rightOuter = math.min(
      magnitudes.length - MathConstants.intOne,
      bin + SignalConstants.manualCarrierFlankOuterBins,
    );
    for (int k = leftOuter; k < leftInner; k++) {
      scratch.add(magnitudes[k]);
    }
    for (int k = rightInner + MathConstants.intOne; k <= rightOuter; k++) {
      scratch.add(magnitudes[k]);
    }
    if (scratch.isEmpty) {
      return MathConstants.normEpsilon;
    }
    scratch.sort();
    return scratch[scratch.length ~/ MathConstants.intTwo] +
        MathConstants.normEpsilon;
  }

  static double _subharmonicPenaltyRatio(Float64List magnitudes, int bin) {
    final int subBin = bin ~/ MathConstants.intTwo;
    if (subBin < MathConstants.intTwo ||
        subBin + MathConstants.intOne >= magnitudes.length) {
      return 0.0;
    }
    final double subPeak = math.max(
      magnitudes[subBin],
      math.max(
        magnitudes[subBin - MathConstants.intOne],
        magnitudes[subBin + MathConstants.intOne],
      ),
    );
    final int subL = math.max(
      0,
      subBin - SignalConstants.blockSubharmonicFlankOffsetBins,
    );
    final int subR = math.min(
      magnitudes.length - MathConstants.intOne,
      subBin + SignalConstants.blockSubharmonicFlankOffsetBins,
    );
    final double subFlank =
        (magnitudes[subL] + magnitudes[subR]) * MathConstants.doubleHalf +
            MathConstants.normEpsilon;
    if (subPeak / subFlank >= SignalConstants.blockSubharmonicMinProminence) {
      return subPeak / (magnitudes[bin] + MathConstants.normEpsilon);
    }
    return 0.0;
  }

  static int _findMaxMagnitudeBin({
    required Float64List magnitudes,
    required int minBin,
    required int maxBin,
    required double freqStep,
    required List<FreqExclusionRange> excludedFreqRanges,
  }) {
    int peakBin = MathConstants.intMinusOne;
    double peakMag = MathConstants.doubleMinusOne;
    for (int bin = minBin; bin <= maxBin; bin++) {
      if (_isExcludedFreq(bin * freqStep, excludedFreqRanges)) {
        continue;
      }
      if (magnitudes[bin] > peakMag) {
        peakMag = magnitudes[bin];
        peakBin = bin;
      }
    }
    return peakBin >= 0
        ? peakBin
        : _findRawMaxBin(magnitudes, minBin, maxBin);
  }

  static int _findRawMaxBin(Float64List magnitudes, int minBin, int maxBin) {
    int best = minBin;
    double maxVal = magnitudes[minBin];
    for (int bin = minBin + MathConstants.intOne; bin <= maxBin; bin++) {
      if (magnitudes[bin] > maxVal) {
        maxVal = magnitudes[bin];
        best = bin;
      }
    }
    return best;
  }

  static double _refinePeakFrequency({
    required Float64List magnitudes,
    required int peakBin,
    required int minBin,
    required int maxBin,
    required double freqStep,
  }) {
    double fractionalBin = peakBin.toDouble();
    if (peakBin > minBin && peakBin < maxBin) {
      final double left = magnitudes[peakBin - MathConstants.intOne];
      final double center = magnitudes[peakBin];
      final double right = magnitudes[peakBin + MathConstants.intOne];
      final double denom = left - MathConstants.doubleTwo * center + right;
      if (denom.abs() > MathConstants.normEpsilon) {
        final double delta = (MathConstants.doubleHalf * (left - right) / denom)
            .clamp(-MathConstants.doubleHalf, MathConstants.doubleHalf);
        fractionalBin = peakBin + delta;
      }
    }
    return fractionalBin * freqStep;
  }

  static bool _isExcludedFreq(
    double freqHz,
    List<FreqExclusionRange> excludedFreqRanges,
  ) {
    for (final FreqExclusionRange range in excludedFreqRanges) {
      if (range.contains(freqHz)) {
        return true;
      }
    }
    return false;
  }
}
