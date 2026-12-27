import 'dart:math' as math;
import 'dart:typed_data';

import '../../constants/math_constants.dart';
import '../../constants/signal_constants.dart';
import '../../models/analysis_config.dart';
import 'fft_engine.dart';

/// Frequency band in Hertz suppressed during carrier detection because it
/// behaves like a steady unkeyed continuous interference tone.
class FreqExclusionRange {
  /// Creates a [FreqExclusionRange].
  const FreqExclusionRange({
    required this.lowHz,
    required this.highHz,
  });

  /// Lower bound of the suppressed frequency band in Hertz.
  final double lowHz;

  /// Upper bound of the suppressed frequency band in Hertz.
  final double highHz;

  /// Returns true when [freqHz] lies within this suppressed band.
  bool contains(double freqHz) => freqHz >= lowHz && freqHz <= highHz;
}

/// Rough sample-aligned region flagged as containing keyed Morse-like energy.
class DetectedRegion {
  /// Creates a [DetectedRegion].
  const DetectedRegion({
    required this.startSample,
    required this.endSample,
    required this.estimatedCarrierHz,
    required this.peakTonality,
  });

  /// Starting sample index in the full audio buffer.
  final int startSample;

  /// Exclusive ending sample index in the full audio buffer.
  final int endSample;

  /// Median detected carrier tone frequency within this region in Hertz.
  final double estimatedCarrierHz;

  /// Highest narrowband peak-to-median spectral tonality score in this region.
  final double peakTonality;
}

/// Output of the STFT multi-block Morse region scanner.
class RegionDetectionOutput {
  /// Creates a [RegionDetectionOutput].
  const RegionDetectionOutput({
    required this.regions,
    required this.suppressedFreqRanges,
  });

  /// Chronologically ordered candidate Morse signal regions.
  final List<DetectedRegion> regions;

  /// Unkeyed steady tone bands excluded during per-block carrier estimation.
  final List<FreqExclusionRange> suppressedFreqRanges;
}

/// Pure-Dart STFT scanner that locates multiple keyed Morse-like regions while
/// rejecting broadband noise, speech/music, and steady continuous tones.
abstract final class MorseRegionDetector {
  /// Scans [samples] and returns candidate Morse blocks segmented by time gaps
  /// and sustained carrier frequency shifts.
  static RegionDetectionOutput detectRegions({
    required Float64List samples,
    required int sampleRateHz,
    required AnalysisConfig config,
  }) {
    if (samples.length < SignalConstants.minAnalysisSamples ||
        sampleRateHz <= 0) {
      return const RegionDetectionOutput(
        regions: <DetectedRegion>[],
        suppressedFreqRanges: <FreqExclusionRange>[],
      );
    }

    final int targetFrameSamples =
        (SignalConstants.blockFrameTargetSec * sampleRateHz).round();
    final int fftSize = FftEngine.nextPowerOfTwo(targetFrameSamples).clamp(
      SignalConstants.blockMinFftSize,
      SignalConstants.blockMaxFftSize,
    );
    if (samples.length < fftSize) {
      return const RegionDetectionOutput(
        regions: <DetectedRegion>[],
        suppressedFreqRanges: <FreqExclusionRange>[],
      );
    }

    final int hopSize = math.max(
      MathConstants.intOne,
      fftSize ~/ MathConstants.intTwo,
    );
    final double hopSec = hopSize / sampleRateHz;
    final double freqStep = sampleRateHz / fftSize;
    final int frameCount =
        ((samples.length - fftSize) ~/ hopSize) + MathConstants.intOne;

    final double searchLowHz = config.carrierFreqOverrideHz != null
        ? config.carrierFreqOverrideHz! -
            SignalConstants.narrowBandpassHalfWidthHz
        : config.minCarrierHz;
    final double searchHighHz = config.carrierFreqOverrideHz != null
        ? config.carrierFreqOverrideHz! +
            SignalConstants.narrowBandpassHalfWidthHz
        : config.maxCarrierHz;

    final int maxBinLimit = fftSize ~/ MathConstants.intTwo;
    final int minBin = math.max(
      MathConstants.intOne,
      (searchLowHz / freqStep).ceil(),
    );
    final int maxBin = math.min(
      maxBinLimit,
      (searchHighHz / freqStep).floor(),
    );
    if (minBin >= maxBin) {
      return const RegionDetectionOutput(
        regions: <DetectedRegion>[],
        suppressedFreqRanges: <FreqExclusionRange>[],
      );
    }

    final int bandBinCount = maxBin - minBin + MathConstants.intOne;
    final Float64List hann = FftEngine.hannWindow(fftSize);
    final Float64List realBuf = Float64List(fftSize);
    final Float64List imagBuf = Float64List(fftSize);
    final Float64List bandMatrix = Float64List(frameCount * bandBinCount);
    final Float64List frameMedians = Float64List(frameCount);
    final List<double> sortScratch = List<double>.filled(bandBinCount, 0.0);

    for (int f = 0; f < frameCount; f++) {
      final int offset = f * hopSize;
      for (int i = 0; i < fftSize; i++) {
        realBuf[i] = samples[offset + i] * hann[i];
        imagBuf[i] = 0.0;
      }
      FftEngine.transformInPlace(realBuf, imagBuf);

      final int rowStart = f * bandBinCount;
      for (int b = 0; b < bandBinCount; b++) {
        final int bin = minBin + b;
        final double re = realBuf[bin];
        final double im = imagBuf[bin];
        final double mag = math.sqrt(re * re + im * im);
        bandMatrix[rowStart + b] = mag;
        sortScratch[b] = mag;
      }
      sortScratch.sort();
      frameMedians[f] = sortScratch[bandBinCount ~/ MathConstants.intTwo];
    }

    final List<bool> maskedBins = List<bool>.filled(bandBinCount, false);
    final List<FreqExclusionRange> suppressedRanges = <FreqExclusionRange>[];
    final double trackDurationSec = samples.length / sampleRateHz;

    if (config.carrierFreqOverrideHz == null &&
        trackDurationSec >= SignalConstants.blockSteadyToneMinTrackSec &&
        frameCount >= SignalConstants.blockMinActiveFrames) {
      for (int b = 0; b < bandBinCount; b++) {
        int activeFramesForBin = 0;
        double sum = 0.0;
        double sumSq = 0.0;
        for (int f = 0; f < frameCount; f++) {
          final double mag = bandMatrix[f * bandBinCount + b];
          sum += mag;
          sumSq += mag * mag;
          final double floor =
              frameMedians[f] * SignalConstants.blockMinTonalityRatio;
          if (mag > floor && mag > MathConstants.normEpsilon) {
            activeFramesForBin += MathConstants.intOne;
          }
        }
        final double occupancy = activeFramesForBin / frameCount;
        if (occupancy >= SignalConstants.blockSteadyToneOccupancyRatio) {
          final double mean = sum / frameCount;
          final double variance =
              math.max(0.0, (sumSq / frameCount) - (mean * mean));
          final double cv =
              math.sqrt(variance) / (mean + MathConstants.normEpsilon);
          if (cv <= SignalConstants.blockSteadyToneMaxCv) {
            final int lowIdx =
                math.max(0, b - SignalConstants.blockSteadyToneMaskHalfBins);
            final int highIdx = math.min(
              bandBinCount - MathConstants.intOne,
              b + SignalConstants.blockSteadyToneMaskHalfBins,
            );
            for (int k = lowIdx; k <= highIdx; k++) {
              maskedBins[k] = true;
            }
            suppressedRanges.add(
              FreqExclusionRange(
                lowHz: (minBin + lowIdx) * freqStep,
                highHz: (minBin + highIdx) * freqStep,
              ),
            );
          }
        }
      }
    }

    final Float64List peakMags = Float64List(frameCount);
    final Float64List peakTonality = Float64List(frameCount);
    final Float64List peakFreqs = Float64List(frameCount);
    double globalPeakMag = 0.0;

    final List<double> bgScratch = <double>[];
    for (int f = 0; f < frameCount; f++) {
      final int rowStart = f * bandBinCount;
      int bestLocalBin = MathConstants.intMinusOne;
      double bestMag = 0.0;
      for (int b = 0; b < bandBinCount; b++) {
        if (maskedBins[b]) {
          continue;
        }
        final double mag = bandMatrix[rowStart + b];
        if (mag > bestMag) {
          bestMag = mag;
          bestLocalBin = b;
        }
      }
      if (bestLocalBin < 0 || bestMag <= MathConstants.normEpsilon) {
        continue;
      }

      bgScratch.clear();
      for (int b = 0; b < bandBinCount; b++) {
        if (maskedBins[b]) {
          continue;
        }
        if ((b - bestLocalBin).abs() <=
            SignalConstants.blockPeakExcludeHalfBins) {
          continue;
        }
        bgScratch.add(bandMatrix[rowStart + b]);
      }

      final double bgMedian = bgScratch.isEmpty
          ? MathConstants.normEpsilon
          : _medianOf(bgScratch);
      final double ratio = bestMag / (bgMedian + MathConstants.normEpsilon);

      peakMags[f] = bestMag;
      peakTonality[f] = ratio;
      peakFreqs[f] = (minBin + bestLocalBin) * freqStep;
      if (ratio >= SignalConstants.blockMinTonalityRatio &&
          bestMag > globalPeakMag) {
        globalPeakMag = bestMag;
      }
    }

    if (globalPeakMag <= MathConstants.normEpsilon) {
      return RegionDetectionOutput(
        regions: const <DetectedRegion>[],
        suppressedFreqRanges: suppressedRanges,
      );
    }

    final double ampThreshold =
        globalPeakMag * SignalConstants.blockMinRelativeAmplitude;
    final List<int> activeFrameIndices = <int>[];
    for (int f = 0; f < frameCount; f++) {
      if (peakTonality[f] >= SignalConstants.blockMinTonalityRatio &&
          peakMags[f] >= ampThreshold) {
        activeFrameIndices.add(f);
      }
    }

    if (activeFrameIndices.length < SignalConstants.blockMinActiveFrames) {
      return RegionDetectionOutput(
        regions: const <DetectedRegion>[],
        suppressedFreqRanges: suppressedRanges,
      );
    }

    final List<DetectedRegion> regions = <DetectedRegion>[];
    int blockStartFrame = activeFrameIndices.first;
    int blockEndFrame = activeFrameIndices.first;
    int blockActiveCount = MathConstants.intOne;
    double blockPeakTonality = peakTonality[blockStartFrame];
    final List<double> blockFreqs = <double>[peakFreqs[blockStartFrame]];

    for (int idx = MathConstants.intOne;
        idx < activeFrameIndices.length;
        idx++) {
      final int frameIdx = activeFrameIndices[idx];
      final double gapSec = (frameIdx - blockEndFrame) * hopSec;
      final double currentCarrierHz = _recentMedian(
        blockFreqs,
        SignalConstants.blockCarrierHistoryWindow,
      );
      final double nextHz = peakFreqs[frameIdx];

      final bool timeSplit = gapSec >= config.blockMinGapSec;
      bool pitchSplit = false;
      if (!timeSplit &&
          config.carrierFreqOverrideHz == null &&
          gapSec >= SignalConstants.blockPitchShiftMinGapSec &&
          (nextHz - currentCarrierHz).abs() >
              SignalConstants.blockCarrierShiftHz) {
        int consistentAhead = 0;
        final int lookEnd = math.min(
          activeFrameIndices.length,
          idx + SignalConstants.blockMinActiveFrames,
        );
        for (int look = idx; look < lookEnd; look++) {
          if ((peakFreqs[activeFrameIndices[look]] - nextHz).abs() <=
              SignalConstants.blockCarrierShiftHz) {
            consistentAhead += MathConstants.intOne;
          }
        }
        pitchSplit = consistentAhead >= SignalConstants.blockMinActiveFrames;
      }

      if (timeSplit || pitchSplit) {
        if (blockActiveCount >= SignalConstants.blockMinActiveFrames) {
          regions.add(
            DetectedRegion(
              startSample: blockStartFrame * hopSize,
              endSample: math.min(
                samples.length,
                blockEndFrame * hopSize + fftSize,
              ),
              estimatedCarrierHz: _medianOf(blockFreqs),
              peakTonality: blockPeakTonality,
            ),
          );
        }
        blockStartFrame = frameIdx;
        blockEndFrame = frameIdx;
        blockActiveCount = MathConstants.intOne;
        blockPeakTonality = peakTonality[frameIdx];
        blockFreqs
          ..clear()
          ..add(nextHz);
      } else {
        blockEndFrame = frameIdx;
        blockActiveCount += MathConstants.intOne;
        if (peakTonality[frameIdx] > blockPeakTonality) {
          blockPeakTonality = peakTonality[frameIdx];
        }
        blockFreqs.add(nextHz);
      }
    }

    if (blockActiveCount >= SignalConstants.blockMinActiveFrames) {
      regions.add(
        DetectedRegion(
          startSample: blockStartFrame * hopSize,
          endSample: math.min(
            samples.length,
            blockEndFrame * hopSize + fftSize,
          ),
          estimatedCarrierHz: _medianOf(blockFreqs),
          peakTonality: blockPeakTonality,
        ),
      );
    }

    return RegionDetectionOutput(
      regions: regions,
      suppressedFreqRanges: suppressedRanges,
    );
  }

  static double _medianOf(List<double> values) {
    final List<double> sorted = List<double>.from(values)..sort();
    return sorted[sorted.length ~/ MathConstants.intTwo];
  }

  static double _recentMedian(List<double> values, int window) {
    final int start = math.max(0, values.length - window);
    return _medianOf(values.sublist(start));
  }
}
