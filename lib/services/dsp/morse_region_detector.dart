import 'dart:math' as math;
import 'dart:typed_data';

import '../../constants/math_constants.dart';
import '../../constants/signal_constants.dart';
import '../../models/analysis_config.dart';
import 'region_stft_scanner.dart';
import 'region_track_scorer.dart';

/// Frequency band in Hertz suppressed during carrier detection because it
/// behaves like a steady unkeyed continuous interference tone.
class FreqExclusionRange {
  /// Creates a [FreqExclusionRange].
  const FreqExclusionRange({
    required this.lowHz,
    required this.highHz,
  });

  final double lowHz;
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

  final int startSample;
  final int endSample;
  final double estimatedCarrierHz;
  final double peakTonality;
}

/// Output of the 2D STFT constant-pitch Morse region scanner.
class RegionDetectionOutput {
  /// Creates a [RegionDetectionOutput].
  const RegionDetectionOutput({
    required this.regions,
    required this.suppressedFreqRanges,
  });

  final List<DetectedRegion> regions;
  final List<FreqExclusionRange> suppressedFreqRanges;
}

/// Pure-Dart 2D STFT tracker that extracts constant-pitch keyed Morse tracks
/// even when buried under louder overlapping speech, music, chords, broadband
/// noise, transient spikes, or steady interference tones.
abstract final class MorseRegionDetector {
  /// Scans [samples] using [RegionStftScanner] and [RegionTrackScorer].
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

    final StftScanGrid? grid = RegionStftScanner.buildGrid(
      samples: samples,
      sampleRateHz: sampleRateHz,
      config: config,
    );
    if (grid == null || grid.globalMaxMag <= MathConstants.normEpsilon) {
      return const RegionDetectionOutput(
        regions: <DetectedRegion>[],
        suppressedFreqRanges: <FreqExclusionRange>[],
      );
    }

    final ({List<bool> maskedBins, List<FreqExclusionRange> ranges}) steady =
        RegionStftScanner.maskSteadyTones(
      grid: grid,
      trackDurationSec: samples.length / sampleRateHz,
      enabled: config.carrierFreqOverrideHz == null,
    );
    final List<CandidateTrack> candidates = _collectCandidates(
      grid: grid,
      maskedBins: steady.maskedBins,
      config: config,
    );
    if (candidates.isEmpty) {
      return RegionDetectionOutput(
        regions: const <DetectedRegion>[],
        suppressedFreqRanges: steady.ranges,
      );
    }

    final List<CandidateTrack> accepted =
        RegionTrackScorer.suppressOverlaps(candidates);
    final List<DetectedRegion> regions = accepted
        .map(
          (CandidateTrack c) => DetectedRegion(
            startSample: math.min(
              samples.length,
              c.startFrame * grid.hopSize * grid.decimFactor,
            ),
            endSample: math.min(
              samples.length,
              (c.endFrame * grid.hopSize + grid.fftSize) * grid.decimFactor,
            ),
            estimatedCarrierHz: c.freqHz,
            peakTonality: c.peakProminence,
          ),
        )
        .toList(growable: false);

    return RegionDetectionOutput(
      regions: regions,
      suppressedFreqRanges: steady.ranges,
    );
  }

  static List<CandidateTrack> _collectCandidates({
    required StftScanGrid grid,
    required List<bool> maskedBins,
    required AnalysisConfig config,
  }) {
    final double globalFloor =
        grid.globalMaxMag * SignalConstants.blockMinBinGlobalAmpRatio;
    final int bridgeMaxGapFrames = math.min(
      SignalConstants.blockKeyingMaxDropFrames,
      ((SignalConstants.minGapBridgeMs / MathConstants.millisecondsPerSecond) /
              grid.hopSec)
          .floor(),
    );
    final List<CandidateTrack> candidates = <CandidateTrack>[];
    for (int b = 0; b < grid.bandBinCount; b++) {
      if (maskedBins[b] || grid.binPeakMags[b] < globalFloor) {
        continue;
      }
      final List<FrameRun> runs = RegionTrackScorer.extractBinRuns(
        magMatrix: grid.magMatrix,
        promMatrix: grid.promMatrix,
        freqMatrix: grid.freqMatrix,
        subMaskedMatrix: grid.subMaskedMatrix,
        bandBinCount: grid.bandBinCount,
        frameCount: grid.frameCount,
        binOffset: b,
        binThreshold: math.max(
          globalFloor,
          grid.binPeakMags[b] * SignalConstants.blockMinBinSelfAmpRatio,
        ),
        bridgeMaxGapFrames: bridgeMaxGapFrames,
        rejectHarmonics: config.enableHarmonicRejection,
      );
      if (runs.isNotEmpty) {
        candidates.addAll(
          RegionTrackScorer.groupAndScoreRuns(
            runs: runs,
            magMatrix: grid.magMatrix,
            promMatrix: grid.promMatrix,
            subMaskedMatrix: grid.subMaskedMatrix,
            bandBinCount: grid.bandBinCount,
            binOffset: b,
            hopSec: grid.hopSec,
            config: config,
          ),
        );
      }
    }
    return candidates;
  }
}
