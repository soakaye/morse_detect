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
  /// Scans [samples] using per-bin local spectral prominence, sub-bin pitch
  /// tracking, subharmonic rejection, and temporal keying validation followed
  /// by 2D time-frequency non-maximum suppression.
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

    double searchLowHz = config.carrierFreqOverrideHz != null
        ? config.carrierFreqOverrideHz! -
            SignalConstants.narrowBandpassHalfWidthHz
        : config.minCarrierHz;
    double searchHighHz = config.carrierFreqOverrideHz != null
        ? config.carrierFreqOverrideHz! +
            SignalConstants.narrowBandpassHalfWidthHz
        : config.maxCarrierHz;

    if (config.carrierFreqOverrideHz == null) {
      final double? hp = config.highPassCutoffHz;
      if (hp != null && hp > 0.0) {
        searchLowHz = math.max(searchLowHz, hp);
      }
      final double? lp = config.lowPassCutoffHz;
      if (lp != null && lp > 0.0) {
        searchHighHz = math.min(searchHighHz, lp);
      }
      if (searchHighHz <= searchLowHz + SignalConstants.manualCarrierMinSpanHz) {
        searchLowHz = config.minCarrierHz;
        searchHighHz = config.maxCarrierHz;
      }
    }

    final int maxBinLimit = fftSize ~/ MathConstants.intTwo;
    final int minBin = math.max(
      MathConstants.intOne,
      (searchLowHz / freqStep).ceil(),
    );
    final int maxBin = math.min(
      maxBinLimit - MathConstants.intOne,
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
    final Float64List fullMags = Float64List(maxBinLimit + MathConstants.intOne);
    final Float64List magMatrix = Float64List(frameCount * bandBinCount);
    final Float64List promMatrix = Float64List(frameCount * bandBinCount);
    final Float64List freqMatrix = Float64List(frameCount * bandBinCount);
    final Uint8List subMaskedMatrix = Uint8List(frameCount * bandBinCount);
    final Float64List frameMedians = Float64List(frameCount);
    final Float64List binPeakMags = Float64List(bandBinCount);
    final List<double> rowSortScratch = List<double>.filled(bandBinCount, 0.0);
    final Float64List flankScratch = Float64List(
      MathConstants.intTwo * SignalConstants.blockFlankOuterHalfBins,
    );

    final bool rejectHarmonics = config.enableHarmonicRejection;
    double globalMaxMag = 0.0;

    for (int f = 0; f < frameCount; f++) {
      final int offset = f * hopSize;
      for (int i = 0; i < fftSize; i++) {
        realBuf[i] = scanSamples[offset + i] * hann[i];
        imagBuf[i] = 0.0;
      }
      FftEngine.transformInPlace(realBuf, imagBuf);

      for (int bin = 0; bin <= maxBinLimit; bin++) {
        final double re = realBuf[bin];
        final double im = imagBuf[bin];
        fullMags[bin] = math.sqrt(re * re + im * im);
      }

      final int rowStart = f * bandBinCount;
      for (int b = 0; b < bandBinCount; b++) {
        final double mag = fullMags[minBin + b];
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
        final double prom = mag / (flankMedian + MathConstants.normEpsilon);
        promMatrix[rowStart + b] = prom;

        final double instFreqHz = _parabolicBinFreq(
          fullMags: fullMags,
          bin: bin,
          freqStep: freqStep,
        );
        freqMatrix[rowStart + b] = instFreqHz;

        if (rejectHarmonics &&
            prom >= SignalConstants.blockMinLocalProminence &&
            _hasStrongSubharmonic(
              fullMags: fullMags,
              maxBinLimit: maxBinLimit,
              bin: bin,
              mag: mag,
              instFreqHz: instFreqHz,
              freqStep: freqStep,
            )) {
          subMaskedMatrix[rowStart + b] = MathConstants.intOne;
        }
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
        freqMatrix: freqMatrix,
        subMaskedMatrix: subMaskedMatrix,
        bandBinCount: bandBinCount,
        frameCount: frameCount,
        binOffset: b,
        binThreshold: binThreshold,
        bridgeMaxGapFrames: bridgeMaxGapFrames,
        rejectHarmonics: rejectHarmonics,
      );
      if (runs.isEmpty) {
        continue;
      }

      int groupStartIdx = 0;
      for (int r = MathConstants.intOne; r <= runs.length; r++) {
        bool isBoundary = r == runs.length;
        if (!isBoundary) {
          final _FrameRun prevRun = runs[r - MathConstants.intOne];
          final _FrameRun currRun = runs[r];
          final double gapSec = (currRun.startFrame - prevRun.endFrame) * hopSec;
          final double pitchDiffHz =
              (currRun.medianFreqHz - prevRun.medianFreqHz).abs();
          final double minMag = math.min(prevRun.medianMag, currRun.medianMag);
          final double maxMag = math.max(prevRun.medianMag, currRun.medianMag);
          final double ampRatio = maxMag / (minMag + MathConstants.normEpsilon);
          final bool ampJumpSplit = gapSec >= SignalConstants.blockAmpJumpMinGapSec &&
              ampRatio >= SignalConstants.blockAmpJumpMaxRatio;
          isBoundary = gapSec >= config.blockMinGapSec ||
              (rejectHarmonics &&
                  (pitchDiffHz >= SignalConstants.blockPitchJumpSplitHz ||
                      ampJumpSplit));
        }
        if (!isBoundary) {
          continue;
        }

        final _CandidateTrack? candidate = _evaluateCandidateBlock(
          runs: runs,
          startRunIdx: groupStartIdx,
          endRunIdx: r - MathConstants.intOne,
          magMatrix: magMatrix,
          promMatrix: promMatrix,
          subMaskedMatrix: subMaskedMatrix,
          bandBinCount: bandBinCount,
          binOffset: b,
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

  static double _parabolicBinFreq({
    required Float64List fullMags,
    required int bin,
    required double freqStep,
  }) {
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

  static bool _hasStrongSubharmonic({
    required Float64List fullMags,
    required int maxBinLimit,
    required int bin,
    required double mag,
    required double instFreqHz,
    required double freqStep,
  }) {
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
      final double leftVal = fullMags[approxBin - MathConstants.intOne];
      if (leftVal > subPeak) {
        subPeak = leftVal;
        subPeakBin = approxBin - MathConstants.intOne;
      }
      final double rightVal = fullMags[approxBin + MathConstants.intOne];
      if (rightVal > subPeak) {
        subPeak = rightVal;
        subPeakBin = approxBin + MathConstants.intOne;
      }
      if (subPeakBin < MathConstants.intOne || subPeakBin >= maxBinLimit) {
        continue;
      }

      final double subFreqHz = _parabolicBinFreq(
        fullMags: fullMags,
        bin: subPeakBin,
        freqStep: freqStep,
      );
      final double expectedSubHz = instFreqHz / divisor;
      if ((subFreqHz - expectedSubHz).abs() >
          SignalConstants.blockSubharmonicFreqToleranceRatio * expectedSubHz) {
        continue;
      }

      final int leftFlankIdx =
          subPeakBin - SignalConstants.blockSubharmonicFlankOffsetBins;
      final int rightFlankIdx =
          subPeakBin + SignalConstants.blockSubharmonicFlankOffsetBins;
      final double leftFlank = leftFlankIdx >= 0 ? fullMags[leftFlankIdx] : 0.0;
      final double rightFlank =
          rightFlankIdx <= maxBinLimit ? fullMags[rightFlankIdx] : 0.0;
      final double flankAvg =
          (leftFlank + rightFlank) * MathConstants.doubleHalf +
              MathConstants.normEpsilon;

      if (subPeak / flankAvg >= SignalConstants.blockSubharmonicMinProminence &&
          subPeak / (mag + MathConstants.normEpsilon) >=
              SignalConstants.blockSubharmonicMaxAmpRatio) {
        return true;
      }
    }
    return false;
  }

  static List<_FrameRun> _extractBinRuns({
    required Float64List magMatrix,
    required Float64List promMatrix,
    required Float64List freqMatrix,
    required Uint8List subMaskedMatrix,
    required int bandBinCount,
    required int frameCount,
    required int binOffset,
    required double binThreshold,
    required int bridgeMaxGapFrames,
    required bool rejectHarmonics,
  }) {
    final List<_FrameRun> rawRuns = <_FrameRun>[];
    int runStart = MathConstants.intMinusOne;
    double excessPromSum = 0.0;
    double peakProm = 0.0;
    int onCount = 0;
    final List<double> runFreqs = <double>[];
    final List<double> runMags = <double>[];

    void closeRun(int endFrame) {
      final List<double> freqsCopy = List<double>.from(runFreqs)..sort();
      final double medFreq = freqsCopy[freqsCopy.length ~/ MathConstants.intTwo];
      final List<double> magsCopy = List<double>.from(runMags)..sort();
      final double medMag = magsCopy[magsCopy.length ~/ MathConstants.intTwo];
      rawRuns.add(
        _FrameRun(
          startFrame: runStart,
          endFrame: endFrame,
          onFrames: onCount,
          excessPromSum: excessPromSum,
          peakProm: peakProm,
          activeFreqs: freqsCopy,
          medianFreqHz: medFreq,
          medianMag: medMag,
        ),
      );
      runStart = MathConstants.intMinusOne;
      runFreqs.clear();
      runMags.clear();
    }

    for (int f = 0; f < frameCount; f++) {
      final int idx = f * bandBinCount + binOffset;
      final double mag = magMatrix[idx];
      final double leftMag =
          binOffset > 0 ? magMatrix[idx - MathConstants.intOne] : 0.0;
      final double rightMag = binOffset + MathConstants.intOne < bandBinCount
          ? magMatrix[idx + MathConstants.intOne]
          : 0.0;
      final bool isLocalPeak = mag >= leftMag && mag >= rightMag;
      final double prom = promMatrix[idx];
      final bool harmonicOk =
          !rejectHarmonics || subMaskedMatrix[idx] == 0;
      final bool isActive = isLocalPeak &&
          harmonicOk &&
          prom >= SignalConstants.blockMinLocalProminence &&
          mag >= binThreshold;
      if (isActive) {
        if (runStart < 0) {
          runStart = f;
          excessPromSum = 0.0;
          peakProm = 0.0;
          onCount = 0;
          runFreqs.clear();
          runMags.clear();
        }
        excessPromSum += prom - SignalConstants.blockMinLocalProminence;
        if (prom > peakProm) {
          peakProm = prom;
        }
        onCount += MathConstants.intOne;
        runFreqs.add(freqMatrix[idx]);
        runMags.add(mag);
      } else if (runStart >= 0) {
        closeRun(f - MathConstants.intOne);
      }
    }
    if (runStart >= 0) {
      closeRun(frameCount - MathConstants.intOne);
    }

    if (bridgeMaxGapFrames <= 0 || rawRuns.length <= MathConstants.intOne) {
      return rawRuns;
    }

    final List<_FrameRun> merged = <_FrameRun>[rawRuns.first];
    for (int i = MathConstants.intOne; i < rawRuns.length; i++) {
      final _FrameRun prev = merged.last;
      final _FrameRun curr = rawRuns[i];
      final int gapFrames =
          curr.startFrame - prev.endFrame - MathConstants.intOne;
      final bool pitchClose = !rejectHarmonics ||
          (curr.medianFreqHz - prev.medianFreqHz).abs() <
              SignalConstants.blockPitchJumpSplitHz;
      if (gapFrames <= bridgeMaxGapFrames && pitchClose) {
        final List<double> combinedFreqs = <double>[
          ...prev.activeFreqs,
          ...curr.activeFreqs,
        ]..sort();
        merged[merged.length - MathConstants.intOne] = _FrameRun(
          startFrame: prev.startFrame,
          endFrame: curr.endFrame,
          onFrames: prev.onFrames + curr.onFrames,
          excessPromSum: prev.excessPromSum + curr.excessPromSum,
          peakProm: math.max(prev.peakProm, curr.peakProm),
          activeFreqs: combinedFreqs,
          medianFreqHz: combinedFreqs[combinedFreqs.length ~/ MathConstants.intTwo],
          medianMag: (prev.medianMag + curr.medianMag) * MathConstants.doubleHalf,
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
    required Float64List magMatrix,
    required Float64List promMatrix,
    required Uint8List subMaskedMatrix,
    required int bandBinCount,
    required int binOffset,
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
    final List<double> allFreqs = <double>[];
    final List<double> onMags = <double>[];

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
      allFreqs.addAll(run.activeFreqs);
      for (int f = run.startFrame; f <= run.endFrame; f++) {
        onMags.add(magMatrix[f * bandBinCount + binOffset]);
      }
    }

    if (totalOnFrames < SignalConstants.blockMinActiveFrames ||
        validPulses < config.blockMinPulses ||
        allFreqs.isEmpty) {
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

    allFreqs.sort();
    final double medFreqHz = allFreqs[allFreqs.length ~/ MathConstants.intTwo];
    final List<double> absDevs = allFreqs
        .map((double f) => (f - medFreqHz).abs())
        .toList()
      ..sort();
    final double freqMadHz = absDevs[absDevs.length ~/ MathConstants.intTwo];
    final int p90Idx = (absDevs.length * SignalConstants.blockPercentile90)
        .floor()
        .clamp(0, absDevs.length - MathConstants.intOne);
    final double freqP90Hz = absDevs[p90Idx];

    onMags.sort();
    final double medOnMag = onMags[onMags.length ~/ MathConstants.intTwo];
    final List<double> offMags = <double>[];
    for (int f = spanStart; f <= spanEnd; f++) {
      final int idx = f * bandBinCount + binOffset;
      final bool isOffFrame =
          promMatrix[idx] < SignalConstants.blockMinLocalProminence ||
              (config.enableHarmonicRejection && subMaskedMatrix[idx] != 0);
      if (isOffFrame) {
        offMags.add(magMatrix[idx]);
      }
    }
    double offRatio = 0.0;
    if (offMags.isNotEmpty) {
      offMags.sort();
      offRatio = offMags[offMags.length ~/ MathConstants.intTwo] /
          (medOnMag + MathConstants.normEpsilon);
    }

    if (config.enableHarmonicRejection &&
        (freqMadHz > SignalConstants.blockMaxFreqMadHz ||
            freqP90Hz > SignalConstants.blockMaxFreqP90Hz ||
            offRatio > SignalConstants.blockMaxOffToOnRatio)) {
      return null;
    }

    final double normalizedMad = freqMadHz / SignalConstants.blockPitchMadScaleHz;
    final double pitchFactor = MathConstants.doubleOne /
        (MathConstants.doubleOne + normalizedMad * normalizedMad);
    final double contrastFactor = (MathConstants.doubleOne - offRatio).clamp(
      SignalConstants.blockMinContrastFloor,
      MathConstants.doubleOne,
    );

    final double meanExcessProm =
        excessPromSum / math.max(MathConstants.intOne, totalOnFrames);
    final int cappedPulses =
        math.min(validPulses, SignalConstants.blockScoreMaxPulseCap);
    final double score = meanExcessProm *
        math.sqrt(totalOnFrames.toDouble()) *
        (MathConstants.doubleOne +
            SignalConstants.blockScorePulseWeight * cappedPulses) *
        pitchFactor *
        contrastFactor;

    if (peakProm < SignalConstants.blockMinPeakProminence ||
        score < SignalConstants.blockMinTrackScore) {
      return null;
    }

    return _CandidateTrack(
      freqHz: medFreqHz,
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
    required this.activeFreqs,
    required this.medianFreqHz,
    required this.medianMag,
  });

  final int startFrame;
  final int endFrame;
  final int onFrames;
  final double excessPromSum;
  final double peakProm;
  final List<double> activeFreqs;
  final double medianFreqHz;
  final double medianMag;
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
