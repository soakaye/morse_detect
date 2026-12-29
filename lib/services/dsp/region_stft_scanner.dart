import 'dart:math' as math;
import 'dart:typed_data';

import '../../constants/math_constants.dart';
import '../../constants/signal_constants.dart';
import '../../models/analysis_config.dart';
import 'fft_engine.dart';
import 'morse_region_detector.dart';

/// Precomputed STFT magnitude, local prominence, instantaneous frequency, and
/// subharmonic mask matrices for constant-pitch region tracking.
class StftScanGrid {
  /// Creates an [StftScanGrid].
  const StftScanGrid({
    required this.decimFactor,
    required this.fftSize,
    required this.hopSize,
    required this.hopSec,
    required this.freqStep,
    required this.minBin,
    required this.bandBinCount,
    required this.frameCount,
    required this.globalMaxMag,
    required this.magMatrix,
    required this.promMatrix,
    required this.freqMatrix,
    required this.subMaskedMatrix,
    required this.frameMedians,
    required this.binPeakMags,
  });

  final int decimFactor;
  final int fftSize;
  final int hopSize;
  final double hopSec;
  final double freqStep;
  final int minBin;
  final int bandBinCount;
  final int frameCount;
  final double globalMaxMag;
  final Float64List magMatrix;
  final Float64List promMatrix;
  final Float64List freqMatrix;
  final Uint8List subMaskedMatrix;
  final Float64List frameMedians;
  final Float64List binPeakMags;
}

/// Computes the decimated STFT scan grid, subharmonic masks, and steady-tone
/// exclusion masks consumed by [MorseRegionDetector].
abstract final class RegionStftScanner {
  /// Computes an [StftScanGrid] for [samples] or returns `null` if too short.
  static StftScanGrid? buildGrid({
    required Float64List samples,
    required int sampleRateHz,
    required AnalysisConfig config,
  }) {
    final ({Float64List samples, double sr, int factor}) decimated =
        _decimateForScan(samples, sampleRateHz);
    if (decimated.samples.length < SignalConstants.minAnalysisSamples) {
      return null;
    }

    final int fftSize = FftEngine.nextPowerOfTwo(
      (SignalConstants.blockFrameTargetSec * decimated.sr).round(),
    ).clamp(SignalConstants.blockMinFftSize, SignalConstants.blockMaxFftSize);
    if (decimated.samples.length < fftSize) {
      return null;
    }

    final int hopSize =
        math.max(MathConstants.intOne, fftSize ~/ SignalConstants.blockHopDivisor);
    final double freqStep = decimated.sr / fftSize;
    final ({double low, double high}) range = _resolveSearchBand(config);
    final int maxBinLimit = fftSize ~/ MathConstants.intTwo;
    final int minBin =
        math.max(MathConstants.intOne, (range.low / freqStep).ceil());
    final int maxBin =
        math.min(maxBinLimit - MathConstants.intOne, (range.high / freqStep).floor());
    if (minBin >= maxBin) {
      return null;
    }

    final int bandBinCount = maxBin - minBin + MathConstants.intOne;
    final int frameCount =
        ((decimated.samples.length - fftSize) ~/ hopSize) + MathConstants.intOne;
    return _populateMatrices(
      scanSamples: decimated.samples,
      decimFactor: decimated.factor,
      fftSize: fftSize,
      hopSize: hopSize,
      hopSec: hopSize / decimated.sr,
      freqStep: freqStep,
      minBin: minBin,
      maxBinLimit: maxBinLimit,
      bandBinCount: bandBinCount,
      frameCount: frameCount,
      rejectHarmonics: config.enableHarmonicRejection,
    );
  }

  /// Identifies steady unkeyed continuous tones spanning most of the track.
  static ({List<bool> maskedBins, List<FreqExclusionRange> ranges})
      maskSteadyTones({
    required StftScanGrid grid,
    required double trackDurationSec,
    required bool enabled,
  }) {
    final List<bool> maskedBins = List<bool>.filled(grid.bandBinCount, false);
    final List<FreqExclusionRange> ranges = <FreqExclusionRange>[];
    if (!enabled ||
        trackDurationSec < SignalConstants.blockSteadyToneMinTrackSec ||
        grid.frameCount < SignalConstants.blockMinActiveFrames) {
      return (maskedBins: maskedBins, ranges: ranges);
    }

    for (int b = 0; b < grid.bandBinCount; b++) {
      int activeFrames = 0;
      double sum = 0.0;
      double sumSq = 0.0;
      for (int f = 0; f < grid.frameCount; f++) {
        final double mag = grid.magMatrix[f * grid.bandBinCount + b];
        sum += mag;
        sumSq += mag * mag;
        if (mag > grid.frameMedians[f] * SignalConstants.blockMinTonalityRatio &&
            mag > MathConstants.normEpsilon) {
          activeFrames += MathConstants.intOne;
        }
      }
      if (activeFrames / grid.frameCount <
          SignalConstants.blockSteadyToneOccupancyRatio) {
        continue;
      }
      final double mean = sum / grid.frameCount;
      final double variance =
          math.max(0.0, (sumSq / grid.frameCount) - mean * mean);
      final double cv =
          math.sqrt(variance) / (mean + MathConstants.normEpsilon);
      if (cv <= SignalConstants.blockSteadyToneMaxCv) {
        final int lowIdx =
            math.max(0, b - SignalConstants.blockSteadyToneMaskHalfBins);
        final int highIdx = math.min(
          grid.bandBinCount - MathConstants.intOne,
          b + SignalConstants.blockSteadyToneMaskHalfBins,
        );
        for (int k = lowIdx; k <= highIdx; k++) {
          maskedBins[k] = true;
        }
        ranges.add(
          FreqExclusionRange(
            lowHz: (grid.minBin + lowIdx) * grid.freqStep,
            highHz: (grid.minBin + highIdx) * grid.freqStep,
          ),
        );
      }
    }
    return (maskedBins: maskedBins, ranges: ranges);
  }

  static ({Float64List samples, double sr, int factor}) _decimateForScan(
    Float64List samples,
    int sampleRateHz,
  ) {
    final int decimFactor =
        sampleRateHz > SignalConstants.scanTargetMaxSampleRateHz
            ? math.max(
                MathConstants.intOne,
                sampleRateHz ~/ SignalConstants.scanDecimateTargetRateHz,
              )
            : MathConstants.intOne;
    if (decimFactor <= MathConstants.intOne) {
      return (samples: samples, sr: sampleRateHz.toDouble(), factor: 1);
    }
    final int outLen = samples.length ~/ decimFactor;
    final Float64List out = Float64List(outLen);
    final double invFactor = MathConstants.doubleOne / decimFactor;
    for (int i = 0; i < outLen; i++) {
      final int base = i * decimFactor;
      double acc = 0.0;
      for (int k = 0; k < decimFactor; k++) {
        acc += samples[base + k];
      }
      out[i] = acc * invFactor;
    }
    return (samples: out, sr: sampleRateHz / decimFactor, factor: decimFactor);
  }

  static ({double low, double high}) _resolveSearchBand(AnalysisConfig config) {
    if (config.carrierFreqOverrideHz != null) {
      return (
        low: config.carrierFreqOverrideHz! -
            SignalConstants.narrowBandpassHalfWidthHz,
        high: config.carrierFreqOverrideHz! +
            SignalConstants.narrowBandpassHalfWidthHz,
      );
    }
    double low = config.minCarrierHz;
    double high = config.maxCarrierHz;
    if (config.highPassCutoffHz != null && config.highPassCutoffHz! > 0.0) {
      low = math.max(low, config.highPassCutoffHz!);
    }
    if (config.lowPassCutoffHz != null && config.lowPassCutoffHz! > 0.0) {
      high = math.min(high, config.lowPassCutoffHz!);
    }
    if (high <= low + SignalConstants.manualCarrierMinSpanHz) {
      return (low: config.minCarrierHz, high: config.maxCarrierHz);
    }
    return (low: low, high: high);
  }

  static StftScanGrid _populateMatrices({
    required Float64List scanSamples,
    required int decimFactor,
    required int fftSize,
    required int hopSize,
    required double hopSec,
    required double freqStep,
    required int minBin,
    required int maxBinLimit,
    required int bandBinCount,
    required int frameCount,
    required bool rejectHarmonics,
  }) {
    final Float64List hann = FftEngine.hannWindow(fftSize);
    final Float64List realBuf = Float64List(fftSize);
    final Float64List imagBuf = Float64List(fftSize);
    final Float64List fullMags = Float64List(maxBinLimit + MathConstants.intOne);
    final Float64List magMatrix = Float64List(frameCount * bandBinCount);
    final Float64List promMatrix = Float64List(frameCount * bandBinCount);
    final Float64List freqMatrix = Float64List(frameCount * bandBinCount);
    final Uint8List subMasked = Uint8List(frameCount * bandBinCount);
    final Float64List frameMedians = Float64List(frameCount);
    final Float64List binPeakMags = Float64List(bandBinCount);
    final List<double> rowScratch = List<double>.filled(bandBinCount, 0.0);
    final Float64List flankScratch = Float64List(
      MathConstants.intTwo * SignalConstants.blockFlankOuterHalfBins,
    );
    double globalMaxMag = 0.0;

    for (int f = 0; f < frameCount; f++) {
      final int offset = f * hopSize;
      for (int i = 0; i < fftSize; i++) {
        realBuf[i] = scanSamples[offset + i] * hann[i];
        imagBuf[i] = 0.0;
      }
      FftEngine.transformInPlace(realBuf, imagBuf);
      for (int bin = 0; bin <= maxBinLimit; bin++) {
        fullMags[bin] = math.sqrt(
          realBuf[bin] * realBuf[bin] + imagBuf[bin] * imagBuf[bin],
        );
      }

      final int rowStart = f * bandBinCount;
      for (int b = 0; b < bandBinCount; b++) {
        final double mag = fullMags[minBin + b];
        magMatrix[rowStart + b] = mag;
        rowScratch[b] = mag;
        binPeakMags[b] = math.max(binPeakMags[b], mag);
        globalMaxMag = math.max(globalMaxMag, mag);
      }
      rowScratch.sort();
      frameMedians[f] = rowScratch[bandBinCount ~/ MathConstants.intTwo];

      _scoreFrameRow(
        rowStart: rowStart,
        minBin: minBin,
        maxBinLimit: maxBinLimit,
        bandBinCount: bandBinCount,
        freqStep: freqStep,
        frameMedian: frameMedians[f],
        fullMags: fullMags,
        magMatrix: magMatrix,
        promMatrix: promMatrix,
        freqMatrix: freqMatrix,
        subMasked: subMasked,
        flankScratch: flankScratch,
        rejectHarmonics: rejectHarmonics,
      );
    }
    return StftScanGrid(
      decimFactor: decimFactor, fftSize: fftSize, hopSize: hopSize,
      hopSec: hopSec, freqStep: freqStep, minBin: minBin,
      bandBinCount: bandBinCount, frameCount: frameCount,
      globalMaxMag: globalMaxMag, magMatrix: magMatrix,
      promMatrix: promMatrix, freqMatrix: freqMatrix,
      subMaskedMatrix: subMasked, frameMedians: frameMedians,
      binPeakMags: binPeakMags,
    );
  }

  static void _scoreFrameRow({
    required int rowStart,
    required int minBin,
    required int maxBinLimit,
    required int bandBinCount,
    required double freqStep,
    required double frameMedian,
    required Float64List fullMags,
    required Float64List magMatrix,
    required Float64List promMatrix,
    required Float64List freqMatrix,
    required Uint8List subMasked,
    required Float64List flankScratch,
    required bool rejectHarmonics,
  }) {
    for (int b = 0; b < bandBinCount; b++) {
      final int bin = minBin + b;
      final double mag = magMatrix[rowStart + b];
      final int leftOuter =
          math.max(0, b - SignalConstants.blockFlankOuterHalfBins);
      final int leftInner =
          b - SignalConstants.blockFlankExcludeHalfBins - MathConstants.intOne;
      final int rightInner =
          b + SignalConstants.blockFlankExcludeHalfBins + MathConstants.intOne;
      final int rightOuter = math.min(
        bandBinCount - MathConstants.intOne,
        b + SignalConstants.blockFlankOuterHalfBins,
      );
      int flankCount = 0;
      for (int k = leftOuter; k <= leftInner; k++) {
        flankScratch[flankCount++] = magMatrix[rowStart + k];
      }
      for (int k = rightInner; k <= rightOuter; k++) {
        flankScratch[flankCount++] = magMatrix[rowStart + k];
      }
      final double flankMed = flankCount > 0
          ? _medianInPlace(flankScratch, flankCount)
          : frameMedian;
      final double prom = mag / (flankMed + MathConstants.normEpsilon);
      promMatrix[rowStart + b] = prom;
      final double instFreqHz = _parabolicBinFreq(fullMags, bin, freqStep);
      freqMatrix[rowStart + b] = instFreqHz;
      if (rejectHarmonics &&
          prom >= SignalConstants.blockMinLocalProminence &&
          _hasStrongSubharmonic(fullMags, maxBinLimit, bin, mag, instFreqHz, freqStep)) {
        subMasked[rowStart + b] = MathConstants.intOne;
      }
    }
  }

  static double _parabolicBinFreq(
    Float64List fullMags,
    int bin,
    double freqStep,
  ) {
    final double left = fullMags[bin - MathConstants.intOne];
    final double center = fullMags[bin];
    final double right = fullMags[bin + MathConstants.intOne];
    final double denom = left - MathConstants.doubleTwo * center + right;
    final double delta = denom.abs() > MathConstants.normEpsilon
        ? (MathConstants.doubleHalf * (left - right) / denom)
            .clamp(-MathConstants.doubleHalf, MathConstants.doubleHalf)
        : 0.0;
    return (bin + delta) * freqStep;
  }

  static bool _hasStrongSubharmonic(
    Float64List fullMags,
    int maxBinLimit,
    int bin,
    double mag,
    double instFreqHz,
    double freqStep,
  ) {
    for (final int divisor in const <int>[
      SignalConstants.blockSubharmonicDivisorTwo,
      SignalConstants.blockSubharmonicDivisorThree,
    ]) {
      final int approxBin = (bin / divisor).round();
      if (approxBin < MathConstants.intTwo || approxBin >= maxBinLimit) {
        continue;
      }
      int subPeakBin = approxBin;
      double subPeak = fullMags[approxBin];
      if (fullMags[approxBin - MathConstants.intOne] > subPeak) {
        subPeakBin = approxBin - MathConstants.intOne;
        subPeak = fullMags[subPeakBin];
      }
      if (fullMags[approxBin + MathConstants.intOne] > subPeak) {
        subPeakBin = approxBin + MathConstants.intOne;
        subPeak = fullMags[subPeakBin];
      }
      if (subPeakBin < MathConstants.intOne || subPeakBin >= maxBinLimit) {
        continue;
      }
      final double expectedSubHz = instFreqHz / divisor;
      if ((_parabolicBinFreq(fullMags, subPeakBin, freqStep) - expectedSubHz)
              .abs() >
          SignalConstants.blockSubharmonicFreqToleranceRatio * expectedSubHz) {
        continue;
      }
      final int leftIdx =
          subPeakBin - SignalConstants.blockSubharmonicFlankOffsetBins;
      final int rightIdx =
          subPeakBin + SignalConstants.blockSubharmonicFlankOffsetBins;
      final double flankAvg =
          ((leftIdx >= 0 ? fullMags[leftIdx] : 0.0) +
                  (rightIdx <= maxBinLimit ? fullMags[rightIdx] : 0.0)) *
              MathConstants.doubleHalf +
          MathConstants.normEpsilon;
      if (subPeak / flankAvg >= SignalConstants.blockSubharmonicMinProminence &&
          subPeak / (mag + MathConstants.normEpsilon) >=
              SignalConstants.blockSubharmonicMaxAmpRatio) {
        return true;
      }
    }
    return false;
  }

  static double _medianInPlace(Float64List buffer, int count) {
    for (int i = MathConstants.intOne; i < count; i++) {
      final double key = buffer[i];
      int j = i - MathConstants.intOne;
      while (j >= 0 && buffer[j] > key) {
        buffer[j + MathConstants.intOne] = buffer[j];
        j -= MathConstants.intOne;
      }
      buffer[j + MathConstants.intOne] = key;
    }
    return buffer[count ~/ MathConstants.intTwo];
  }
}
