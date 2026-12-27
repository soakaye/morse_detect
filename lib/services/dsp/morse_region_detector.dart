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

/// Sample-aligned region containing a constant-pitch keyed Morse-like track.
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

  /// Estimated constant carrier tone frequency for this track in Hertz.
  final double estimatedCarrierHz;

  /// Highest narrowband local spectral prominence observed on this track.
  final double peakTonality;
}

/// Output of the 2D STFT constant-pitch Morse region scanner.
class RegionDetectionOutput {
  /// Creates a [RegionDetectionOutput].
  const RegionDetectionOutput({
    required this.regions,
    required this.suppressedFreqRanges,
  });

  /// Chronologically ordered candidate Morse signal tracks.
  final List<DetectedRegion> regions;

  /// Unkeyed steady tone bands excluded during per-block carrier estimation.
  final List<FreqExclusionRange> suppressedFreqRanges;
}

/// Pure-Dart 2D STFT tracker that extracts constant-pitch keyed Morse tracks
/// even when buried under louder overlapping speech, music, chords, broadband
/// noise, transient spikes, or steady interference tones.
abstract final class MorseRegionDetector {
  /// Scans [samples] using per-bin local spectral prominence and temporal
  /// keying validation followed by 2D time-frequency non-maximum suppression.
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

    final int decimFactor =
        sampleRateHz > SignalConstants.scanTargetMaxSampleRateHz
            ? math.max(
                MathConstants.intOne,
                sampleRateHz ~/ SignalConstants.scanDecimateTargetRateHz,
              )
            : MathConstants.intOne;
    final Float64List scanSamples;
    final double effectiveSr;
    if (decimFactor > MathConstants.intOne) {
      final int outLen = samples.length ~/ decimFactor;
      if (outLen < SignalConstants.minAnalysisSamples) {
        return const RegionDetectionOutput(
          regions: <DetectedRegion>[],
          suppressedFreqRanges: <FreqExclusionRange>[],
        );
      }
      scanSamples = Float64List(outLen);
      final double invFactor = MathConstants.doubleOne / decimFactor;
      for (int i = 0; i < outLen; i++) {
        final int base = i * decimFactor;
        double acc = 0.0;
        for (int k = 0; k < decimFactor; k++) {
          acc += samples[base + k];
        }
        scanSamples[i] = acc * invFactor;
      }
      effectiveSr = sampleRateHz / decimFactor;
    } else {
      scanSamples = samples;
      effectiveSr = sampleRateHz.toDouble();
    }

    final int targetFrameSamples =
        (SignalConstants.blockFrameTargetSec * effectiveSr).round();
    final int fftSize = FftEngine.nextPowerOfTwo(targetFrameSamples).clamp(
      SignalConstants.blockMinFftSize,
      SignalConstants.blockMaxFftSize,
    );
    if (scanSamples.length < fftSize) {
      return const RegionDetectionOutput(
        regions: <DetectedRegion>[],
        suppressedFreqRanges: <FreqExclusionRange>[],
      );
    }

    final int hopSize = math.max(
      MathConstants.intOne,
      fftSize ~/ SignalConstants.blockHopDivisor,
    );
    final double hopSec = hopSize / effectiveSr;
    final double freqStep = effectiveSr / fftSize;
    final int frameCount =
        ((scanSamples.length - fftSize) ~/ hopSize) + MathConstants.intOne;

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
    final Float64List magMatrix = Float64List(frameCount * bandBinCount);
    final Float64List promMatrix = Float64List(frameCount * bandBinCount);
    final Float64List frameMedians = Float64List(frameCount);
    final Float64List binPeakMags = Float64List(bandBinCount);
    final List<double> rowSortScratch = List<double>.filled(bandBinCount, 0.0);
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

      final int rowStart = f * bandBinCount;
      for (int b = 0; b < bandBinCount; b++) {
        final int bin = minBin + b;
        final double re = realBuf[bin];
        final double im = imagBuf[bin];
        final double mag = math.sqrt(re * re + im * im);
        magMatrix[rowStart + b] = mag;
        rowSortScratch[b] = mag;
        if (mag > binPeakMags[b]) {
          binPeakMags[b] = mag;
        }
        if (mag > globalMaxMag) {
          globalMaxMag = mag;
        }
      }
      rowSortScratch.sort();
      frameMedians[f] = rowSortScratch[bandBinCount ~/ MathConstants.intTwo];

      for (int b = 0; b < bandBinCount; b++) {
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
          flankScratch[flankCount] = magMatrix[rowStart + k];
          flankCount += MathConstants.intOne;
        }
        for (int k = rightInner; k <= rightOuter; k++) {
          flankScratch[flankCount] = magMatrix[rowStart + k];
          flankCount += MathConstants.intOne;
        }

        final double flankMedian = flankCount > 0
            ? _medianInPlace(flankScratch, flankCount)
            : frameMedians[f];
        promMatrix[rowStart + b] =
            magMatrix[rowStart + b] / (flankMedian + MathConstants.normEpsilon);
      }
    }

    if (globalMaxMag <= MathConstants.normEpsilon) {
      return const RegionDetectionOutput(
        regions: <DetectedRegion>[],
        suppressedFreqRanges: <FreqExclusionRange>[],
      );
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
          final double mag = magMatrix[f * bandBinCount + b];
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

    final double globalFloor =
        globalMaxMag * SignalConstants.blockMinBinGlobalAmpRatio;
    final List<_CandidateTrack> candidates = <_CandidateTrack>[];
    final int bridgeMaxGapFrames = math.min(
      SignalConstants.blockKeyingMaxDropFrames,
      ((SignalConstants.minGapBridgeMs / MathConstants.millisecondsPerSecond) /
              hopSec)
          .floor(),
    );

    for (int b = 0; b < bandBinCount; b++) {
      if (maskedBins[b] || binPeakMags[b] < globalFloor) {
        continue;
      }

      final double binThreshold = math.max(
        globalFloor,
        binPeakMags[b] * SignalConstants.blockMinBinSelfAmpRatio,
      );
      final List<_FrameRun> runs = _extractBinRuns(
        magMatrix: magMatrix,
        promMatrix: promMatrix,
        bandBinCount: bandBinCount,
        frameCount: frameCount,
        binOffset: b,
        binThreshold: binThreshold,
        bridgeMaxGapFrames: bridgeMaxGapFrames,
      );
      if (runs.isEmpty) {
        continue;
      }

      final double binFreqHz = (minBin + b) * freqStep;
      int groupStartIdx = 0;
      for (int r = MathConstants.intOne; r <= runs.length; r++) {
        final bool isBoundary = r == runs.length ||
            ((runs[r].startFrame - runs[r - MathConstants.intOne].endFrame) *
                    hopSec) >=
                config.blockMinGapSec;
        if (!isBoundary) {
          continue;
        }

        final _CandidateTrack? candidate = _evaluateCandidateBlock(
          runs: runs,
          startRunIdx: groupStartIdx,
          endRunIdx: r - MathConstants.intOne,
          freqHz: binFreqHz,
          hopSec: hopSec,
          config: config,
        );
        if (candidate != null) {
          candidates.add(candidate);
        }
        groupStartIdx = r;
      }
    }

    if (candidates.isEmpty) {
      return RegionDetectionOutput(
        regions: const <DetectedRegion>[],
        suppressedFreqRanges: suppressedRanges,
      );
    }

    candidates.sort(
      (_CandidateTrack a, _CandidateTrack b) => b.score.compareTo(a.score),
    );

    final List<_CandidateTrack> accepted = <_CandidateTrack>[];
    for (final _CandidateTrack cand in candidates) {
      bool suppressed = false;
      for (final _CandidateTrack kept in accepted) {
        final double overlapRatio = _timeOverlapRatio(cand, kept);
        if (overlapRatio < SignalConstants.blockNmsOverlapRatio) {
          continue;
        }
        final double freqDiff = (cand.freqHz - kept.freqHz).abs();
        final double secondHarmonicDiff =
            (cand.freqHz - MathConstants.doubleTwo * kept.freqHz).abs();
        final double thirdHarmonicDiff =
            (cand.freqHz - MathConstants.doubleThree * kept.freqHz).abs();
        final double subHarmonicDiff =
            (kept.freqHz - MathConstants.doubleTwo * cand.freqHz).abs();

        if (freqDiff <= SignalConstants.blockNmsFreqToleranceHz ||
            secondHarmonicDiff <= SignalConstants.blockNmsHarmonicToleranceHz ||
            thirdHarmonicDiff <= SignalConstants.blockNmsHarmonicToleranceHz ||
            subHarmonicDiff <= SignalConstants.blockNmsHarmonicToleranceHz) {
          suppressed = true;
          break;
        }
      }
      if (!suppressed) {
        accepted.add(cand);
        if (accepted.length >= SignalConstants.maxDetectedBlocks) {
          break;
        }
      }
    }

    accepted.sort((_CandidateTrack a, _CandidateTrack b) {
      final int byStart = a.startFrame.compareTo(b.startFrame);
      if (byStart != 0) {
        return byStart;
      }
      return a.freqHz.compareTo(b.freqHz);
    });

    final List<DetectedRegion> regions = accepted
        .map(
          (_CandidateTrack c) => DetectedRegion(
            startSample:
                math.min(samples.length, c.startFrame * hopSize * decimFactor),
            endSample: math.min(
              samples.length,
              (c.endFrame * hopSize + fftSize) * decimFactor,
            ),
            estimatedCarrierHz: c.freqHz,
            peakTonality: c.peakProminence,
          ),
        )
        .toList(growable: false);

    return RegionDetectionOutput(
      regions: regions,
      suppressedFreqRanges: suppressedRanges,
    );
  }

  static List<_FrameRun> _extractBinRuns({
    required Float64List magMatrix,
    required Float64List promMatrix,
    required int bandBinCount,
    required int frameCount,
    required int binOffset,
    required double binThreshold,
    required int bridgeMaxGapFrames,
  }) {
    final List<_FrameRun> rawRuns = <_FrameRun>[];
    int runStart = MathConstants.intMinusOne;
    double excessPromSum = 0.0;
    double peakProm = 0.0;
    int onCount = 0;

    for (int f = 0; f < frameCount; f++) {
      final int idx = f * bandBinCount + binOffset;
      final double prom = promMatrix[idx];
      final bool isActive = prom >= SignalConstants.blockMinLocalProminence &&
          magMatrix[idx] >= binThreshold;
      if (isActive) {
        if (runStart < 0) {
          runStart = f;
          excessPromSum = 0.0;
          peakProm = 0.0;
          onCount = 0;
        }
        excessPromSum += prom - SignalConstants.blockMinLocalProminence;
        if (prom > peakProm) {
          peakProm = prom;
        }
        onCount += MathConstants.intOne;
      } else if (runStart >= 0) {
        rawRuns.add(
          _FrameRun(
            startFrame: runStart,
            endFrame: f - MathConstants.intOne,
            onFrames: onCount,
            excessPromSum: excessPromSum,
            peakProm: peakProm,
          ),
        );
        runStart = MathConstants.intMinusOne;
      }
    }
    if (runStart >= 0) {
      rawRuns.add(
        _FrameRun(
          startFrame: runStart,
          endFrame: frameCount - MathConstants.intOne,
          onFrames: onCount,
          excessPromSum: excessPromSum,
          peakProm: peakProm,
        ),
      );
    }

    if (bridgeMaxGapFrames <= 0 || rawRuns.length <= MathConstants.intOne) {
      return rawRuns;
    }

    final List<_FrameRun> merged = <_FrameRun>[rawRuns.first];
    for (int i = MathConstants.intOne; i < rawRuns.length; i++) {
      final _FrameRun prev = merged.last;
      final _FrameRun curr = rawRuns[i];
      final int gapFrames = curr.startFrame - prev.endFrame - MathConstants.intOne;
      if (gapFrames <= bridgeMaxGapFrames) {
        merged[merged.length - MathConstants.intOne] = _FrameRun(
          startFrame: prev.startFrame,
          endFrame: curr.endFrame,
          onFrames: prev.onFrames + curr.onFrames,
          excessPromSum: prev.excessPromSum + curr.excessPromSum,
          peakProm: math.max(prev.peakProm, curr.peakProm),
        );
      } else {
        merged.add(curr);
      }
    }
    return merged;
  }

  static _CandidateTrack? _evaluateCandidateBlock({
    required List<_FrameRun> runs,
    required int startRunIdx,
    required int endRunIdx,
    required double freqHz,
    required double hopSec,
    required AnalysisConfig config,
  }) {
    final int spanStart = runs[startRunIdx].startFrame;
    final int spanEnd = runs[endRunIdx].endFrame;
    final int spanFrames = spanEnd - spanStart + MathConstants.intOne;
    int totalOnFrames = 0;
    int validPulses = 0;
    double excessPromSum = 0.0;
    double peakProm = 0.0;
    double longestRunSec = 0.0;

    for (int i = startRunIdx; i <= endRunIdx; i++) {
      final _FrameRun run = runs[i];
      final double durSec =
          (run.endFrame - run.startFrame + MathConstants.intOne) * hopSec;
      final double durMs = durSec * MathConstants.millisecondsPerSecond;
      if (durSec > longestRunSec) {
        longestRunSec = durSec;
      }
      if (run.onFrames >= SignalConstants.blockMinPulseFrames &&
          durMs >= config.minPulseMs &&
          durSec <= SignalConstants.blockMaxSinglePulseSec) {
        validPulses += MathConstants.intOne;
      }
      totalOnFrames += run.onFrames;
      excessPromSum += run.excessPromSum;
      if (run.peakProm > peakProm) {
        peakProm = run.peakProm;
      }
    }

    if (totalOnFrames < SignalConstants.blockMinActiveFrames ||
        validPulses < config.blockMinPulses) {
      return null;
    }

    final double spanSec = spanFrames * hopSec;
    if (longestRunSec > SignalConstants.blockMaxSinglePulseSec &&
        longestRunSec > spanSec * SignalConstants.blockSustainedDominanceRatio) {
      return null;
    }

    final double dutyCycle = totalOnFrames / spanFrames;
    if (dutyCycle < SignalConstants.blockMinDutyCycle ||
        dutyCycle > SignalConstants.blockMaxDutyCycle) {
      return null;
    }

    final double meanExcessProm =
        excessPromSum / math.max(MathConstants.intOne, totalOnFrames);
    final int cappedPulses =
        math.min(validPulses, SignalConstants.blockScoreMaxPulseCap);
    final double score = meanExcessProm *
        math.sqrt(totalOnFrames.toDouble()) *
        (MathConstants.doubleOne +
            SignalConstants.blockScorePulseWeight * cappedPulses);

    if (peakProm < SignalConstants.blockMinPeakProminence ||
        score < SignalConstants.blockMinTrackScore) {
      return null;
    }

    return _CandidateTrack(
      freqHz: freqHz,
      startFrame: spanStart,
      endFrame: spanEnd,
      peakProminence: peakProm,
      score: score,
    );
  }

  static double _timeOverlapRatio(_CandidateTrack a, _CandidateTrack b) {
    final int overlapStart = math.max(a.startFrame, b.startFrame);
    final int overlapEnd = math.min(a.endFrame, b.endFrame);
    if (overlapEnd < overlapStart) {
      return 0.0;
    }
    final int overlapFrames =
        overlapEnd - overlapStart + MathConstants.intOne;
    final int lenA = a.endFrame - a.startFrame + MathConstants.intOne;
    final int lenB = b.endFrame - b.startFrame + MathConstants.intOne;
    final int minLen = math.max(MathConstants.intOne, math.min(lenA, lenB));
    return overlapFrames / minLen;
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

class _FrameRun {
  const _FrameRun({
    required this.startFrame,
    required this.endFrame,
    required this.onFrames,
    required this.excessPromSum,
    required this.peakProm,
  });

  final int startFrame;
  final int endFrame;
  final int onFrames;
  final double excessPromSum;
  final double peakProm;
}

class _CandidateTrack {
  const _CandidateTrack({
    required this.freqHz,
    required this.startFrame,
    required this.endFrame,
    required this.peakProminence,
    required this.score,
  });

  final double freqHz;
  final int startFrame;
  final int endFrame;
  final double peakProminence;
  final double score;
}
