import 'dart:math' as math;
import 'dart:typed_data';

import '../../constants/math_constants.dart';
import '../../constants/signal_constants.dart';
import '../../models/analysis_config.dart';

/// Contiguous run of active STFT frames within a single frequency bin.
class FrameRun {
  /// Creates a [FrameRun].
  const FrameRun({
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

/// Candidate constant-pitch keyed Morse track scored for 2D NMS filtering.
class CandidateTrack {
  /// Creates a [CandidateTrack].
  const CandidateTrack({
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

/// Groups STFT frame runs into candidate Morse blocks, scores pitch stability
/// and keying contrast, and performs 2D time-frequency non-maximum suppression.
abstract final class RegionTrackScorer {
  /// Extracts and dropout-bridges contiguous active runs for one frequency bin.
  static List<FrameRun> extractBinRuns({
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
    final List<FrameRun> rawRuns = _collectRawRuns(
      magMatrix: magMatrix,
      promMatrix: promMatrix,
      freqMatrix: freqMatrix,
      subMaskedMatrix: subMaskedMatrix,
      bandBinCount: bandBinCount,
      frameCount: frameCount,
      binOffset: binOffset,
      binThreshold: binThreshold,
      rejectHarmonics: rejectHarmonics,
    );
    if (bridgeMaxGapFrames <= 0 || rawRuns.length <= MathConstants.intOne) {
      return rawRuns;
    }
    return _bridgeShortGaps(rawRuns, bridgeMaxGapFrames, rejectHarmonics);
  }

  static List<FrameRun> _collectRawRuns({
    required Float64List magMatrix,
    required Float64List promMatrix,
    required Float64List freqMatrix,
    required Uint8List subMaskedMatrix,
    required int bandBinCount,
    required int frameCount,
    required int binOffset,
    required double binThreshold,
    required bool rejectHarmonics,
  }) {
    final List<FrameRun> rawRuns = <FrameRun>[];
    int runStart = MathConstants.intMinusOne;
    double excessPromSum = 0.0;
    double peakProm = 0.0;
    int onCount = 0;
    final List<double> runFreqs = <double>[];
    final List<double> runMags = <double>[];

    void closeRun(int endFrame) {
      final List<double> freqsCopy = List<double>.from(runFreqs)..sort();
      final List<double> magsCopy = List<double>.from(runMags)..sort();
      rawRuns.add(
        FrameRun(
          startFrame: runStart,
          endFrame: endFrame,
          onFrames: onCount,
          excessPromSum: excessPromSum,
          peakProm: peakProm,
          activeFreqs: freqsCopy,
          medianFreqHz: freqsCopy[freqsCopy.length ~/ MathConstants.intTwo],
          medianMag: magsCopy[magsCopy.length ~/ MathConstants.intTwo],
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
      final bool harmonicOk = !rejectHarmonics || subMaskedMatrix[idx] == 0;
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
        peakProm = math.max(peakProm, prom);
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
    return rawRuns;
  }

  static List<FrameRun> _bridgeShortGaps(
    List<FrameRun> rawRuns,
    int bridgeMaxGapFrames,
    bool rejectHarmonics,
  ) {
    final List<FrameRun> merged = <FrameRun>[rawRuns.first];
    for (int i = MathConstants.intOne; i < rawRuns.length; i++) {
      final FrameRun prev = merged.last;
      final FrameRun curr = rawRuns[i];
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
        merged[merged.length - MathConstants.intOne] = FrameRun(
          startFrame: prev.startFrame,
          endFrame: curr.endFrame,
          onFrames: prev.onFrames + curr.onFrames,
          excessPromSum: prev.excessPromSum + curr.excessPromSum,
          peakProm: math.max(prev.peakProm, curr.peakProm),
          activeFreqs: combinedFreqs,
          medianFreqHz:
              combinedFreqs[combinedFreqs.length ~/ MathConstants.intTwo],
          medianMag: (prev.medianMag + curr.medianMag) * MathConstants.doubleHalf,
        );
      } else {
        merged.add(curr);
      }
    }
    return merged;
  }

  /// Splits [runs] into candidate blocks separated by silence gaps, pitch
  /// shifts, or abrupt amplitude jumps, returning all accepted candidates.
  static List<CandidateTrack> groupAndScoreRuns({
    required List<FrameRun> runs,
    required Float64List magMatrix,
    required Float64List promMatrix,
    required Uint8List subMaskedMatrix,
    required int bandBinCount,
    required int binOffset,
    required double hopSec,
    required AnalysisConfig config,
  }) {
    final List<CandidateTrack> out = <CandidateTrack>[];
    int groupStartIdx = 0;
    for (int r = MathConstants.intOne; r <= runs.length; r++) {
      bool isBoundary = r == runs.length;
      if (!isBoundary) {
        final FrameRun prev = runs[r - MathConstants.intOne];
        final FrameRun curr = runs[r];
        final double gapSec = (curr.startFrame - prev.endFrame) * hopSec;
        final double pitchDiff = (curr.medianFreqHz - prev.medianFreqHz).abs();
        final double ampRatio = math.max(prev.medianMag, curr.medianMag) /
            (math.min(prev.medianMag, curr.medianMag) +
                MathConstants.normEpsilon);
        final bool ampJump = gapSec >= SignalConstants.blockAmpJumpMinGapSec &&
            ampRatio >= SignalConstants.blockAmpJumpMaxRatio;
        isBoundary = gapSec >= config.blockMinGapSec ||
            (config.enableHarmonicRejection &&
                (pitchDiff >= SignalConstants.blockPitchJumpSplitHz ||
                    ampJump));
      }
      if (!isBoundary) {
        continue;
      }
      final CandidateTrack? candidate = _evaluateCandidateBlock(
        runs: runs,
        startRunIdx: groupStartIdx,
        endRunIdx: r - MathConstants.intOne,
        magMatrix: magMatrix,
        promMatrix: promMatrix,
        subMaskedMatrix: subMaskedMatrix,
        bandBinCount: bandBinCount,
        binOffset: binOffset,
        hopSec: hopSec,
        config: config,
      );
      if (candidate != null) {
        out.add(candidate);
      }
      groupStartIdx = r;
    }
    return out;
  }

  static CandidateTrack? _evaluateCandidateBlock({
    required List<FrameRun> runs,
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
      final FrameRun run = runs[i];
      final double durSec =
          (run.endFrame - run.startFrame + MathConstants.intOne) * hopSec;
      longestRunSec = math.max(longestRunSec, durSec);
      if (run.onFrames >= SignalConstants.blockMinPulseFrames &&
          durSec * MathConstants.millisecondsPerSecond >= config.minPulseMs &&
          durSec <= SignalConstants.blockMaxSinglePulseSec) {
        validPulses += MathConstants.intOne;
      }
      totalOnFrames += run.onFrames;
      excessPromSum += run.excessPromSum;
      peakProm = math.max(peakProm, run.peakProm);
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
    final double dutyCycle = totalOnFrames / spanFrames;
    if (dutyCycle < SignalConstants.blockMinDutyCycle ||
        dutyCycle > SignalConstants.blockMaxDutyCycle) {
      return null;
    }
    if (longestRunSec > SignalConstants.blockMaxSinglePulseSec &&
        longestRunSec >
            spanFrames * hopSec * SignalConstants.blockSustainedDominanceRatio) {
      return null;
    }

    return _scoreTrack(
      spanStart: spanStart,
      spanEnd: spanEnd,
      totalOnFrames: totalOnFrames,
      validPulses: validPulses,
      excessPromSum: excessPromSum,
      peakProm: peakProm,
      allFreqs: allFreqs,
      onMags: onMags,
      magMatrix: magMatrix,
      promMatrix: promMatrix,
      subMaskedMatrix: subMaskedMatrix,
      bandBinCount: bandBinCount,
      binOffset: binOffset,
      enableHarmonicRejection: config.enableHarmonicRejection,
    );
  }

  static CandidateTrack? _scoreTrack({
    required int spanStart,
    required int spanEnd,
    required int totalOnFrames,
    required int validPulses,
    required double excessPromSum,
    required double peakProm,
    required List<double> allFreqs,
    required List<double> onMags,
    required Float64List magMatrix,
    required Float64List promMatrix,
    required Uint8List subMaskedMatrix,
    required int bandBinCount,
    required int binOffset,
    required bool enableHarmonicRejection,
  }) {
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
      final bool isOff =
          promMatrix[idx] < SignalConstants.blockMinLocalProminence ||
              (enableHarmonicRejection && subMaskedMatrix[idx] != 0);
      if (isOff) {
        offMags.add(magMatrix[idx]);
      }
    }
    double offRatio = 0.0;
    if (offMags.isNotEmpty) {
      offMags.sort();
      offRatio = offMags[offMags.length ~/ MathConstants.intTwo] /
          (medOnMag + MathConstants.normEpsilon);
    }
    if (enableHarmonicRejection &&
        (freqMadHz > SignalConstants.blockMaxFreqMadHz ||
            freqP90Hz > SignalConstants.blockMaxFreqP90Hz ||
            offRatio > SignalConstants.blockMaxOffToOnRatio)) {
      return null;
    }

    final double normMad = freqMadHz / SignalConstants.blockPitchMadScaleHz;
    final double pitchFactor = MathConstants.doubleOne /
        (MathConstants.doubleOne + normMad * normMad);
    final double contrastFactor = (MathConstants.doubleOne - offRatio).clamp(
      SignalConstants.blockMinContrastFloor,
      MathConstants.doubleOne,
    );
    final double score =
        (excessPromSum / math.max(MathConstants.intOne, totalOnFrames)) *
            math.sqrt(totalOnFrames.toDouble()) *
            (MathConstants.doubleOne +
                SignalConstants.blockScorePulseWeight *
                    math.min(validPulses, SignalConstants.blockScoreMaxPulseCap)) *
            pitchFactor *
            contrastFactor;
    if (peakProm < SignalConstants.blockMinPeakProminence ||
        score < SignalConstants.blockMinTrackScore) {
      return null;
    }
    return CandidateTrack(
      freqHz: medFreqHz,
      startFrame: spanStart,
      endFrame: spanEnd,
      peakProminence: peakProm,
      score: score,
    );
  }

  /// Applies 2D time-frequency non-maximum suppression and returns accepted
  /// tracks sorted chronologically.
  static List<CandidateTrack> suppressOverlaps(List<CandidateTrack> candidates) {
    final List<CandidateTrack> sorted = List<CandidateTrack>.from(candidates)
      ..sort((CandidateTrack a, CandidateTrack b) => b.score.compareTo(a.score));
    final List<CandidateTrack> accepted = <CandidateTrack>[];
    for (final CandidateTrack cand in sorted) {
      if (_isSuppressedByKept(cand, accepted)) {
        continue;
      }
      accepted.add(cand);
      if (accepted.length >= SignalConstants.maxDetectedBlocks) {
        break;
      }
    }
    accepted.sort((CandidateTrack a, CandidateTrack b) {
      final int byStart = a.startFrame.compareTo(b.startFrame);
      return byStart != 0 ? byStart : a.freqHz.compareTo(b.freqHz);
    });
    return accepted;
  }

  static bool _isSuppressedByKept(
    CandidateTrack cand,
    List<CandidateTrack> keptList,
  ) {
    for (final CandidateTrack kept in keptList) {
      if (_timeOverlapRatio(cand, kept) < SignalConstants.blockNmsOverlapRatio) {
        continue;
      }
      final double freqDiff = (cand.freqHz - kept.freqHz).abs();
      final double h2 =
          (cand.freqHz - MathConstants.doubleTwo * kept.freqHz).abs();
      final double h3 =
          (cand.freqHz - MathConstants.doubleThree * kept.freqHz).abs();
      final double sub =
          (kept.freqHz - MathConstants.doubleTwo * cand.freqHz).abs();
      if (freqDiff <= SignalConstants.blockNmsFreqToleranceHz ||
          h2 <= SignalConstants.blockNmsHarmonicToleranceHz ||
          h3 <= SignalConstants.blockNmsHarmonicToleranceHz ||
          sub <= SignalConstants.blockNmsHarmonicToleranceHz) {
        return true;
      }
    }
    return false;
  }

  static double _timeOverlapRatio(CandidateTrack a, CandidateTrack b) {
    final int overlapStart = math.max(a.startFrame, b.startFrame);
    final int overlapEnd = math.min(a.endFrame, b.endFrame);
    if (overlapEnd < overlapStart) {
      return 0.0;
    }
    final int overlap = overlapEnd - overlapStart + MathConstants.intOne;
    final int lenA = a.endFrame - a.startFrame + MathConstants.intOne;
    final int lenB = b.endFrame - b.startFrame + MathConstants.intOne;
    return overlap / math.max(MathConstants.intOne, math.min(lenA, lenB));
  }
}
