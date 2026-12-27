import 'dart:math' as math;
import 'dart:typed_data';

import '../../constants/math_constants.dart';
import '../../constants/morse_tables.dart';
import '../../constants/signal_constants.dart';
import '../../models/analysis_config.dart';
import '../../models/pulse_event.dart';

/// Raw ON/OFF pulse interval prior to dot/dash symbol classification.
class RawPulse {
  /// Creates a [RawPulse].
  const RawPulse({
    required this.startSec,
    required this.endSec,
    required this.durationMs,
    required this.gapBeforeMs,
  });

  /// Pulse start timestamp in seconds.
  final double startSec;

  /// Pulse end timestamp in seconds.
  final double endSec;

  /// Pulse duration in milliseconds.
  final double durationMs;

  /// Silent gap duration before this pulse in milliseconds.
  final double gapBeforeMs;
}

/// Output of pulse classification including resolved thresholds and estimated WPM.
class PulseClassificationResult {
  /// Creates a [PulseClassificationResult].
  const PulseClassificationResult({
    required this.pulses,
    required this.wordGroups,
    required this.effectiveDashThresholdMs,
    required this.effectiveCharGapMs,
    required this.effectiveWordGapMs,
    required this.estimatedWpm,
  });

  /// Classified pulse events.
  final List<PulseEvent> pulses;

  /// Dot/dash strings organized as words -> characters.
  final List<List<String>> wordGroups;

  /// Effective dot/dash decision threshold in milliseconds.
  final double effectiveDashThresholdMs;

  /// Effective inter-character gap threshold in milliseconds.
  final double effectiveCharGapMs;

  /// Effective inter-word gap threshold in milliseconds.
  final double effectiveWordGapMs;

  /// Estimated Morse code speed in WPM (PARIS standard).
  final double estimatedWpm;
}

/// Extracts ON/OFF pulses from a smoothed envelope and classifies dots, dashes,
/// character breaks, and word breaks.
abstract final class PulseExtractor {
  /// Computes spike-resistant high/low hysteresis thresholds from [envelope].
  ///
  /// Uses the 90th percentile of active samples as the signal high reference
  /// and the 20th percentile of the full envelope as the baseline noise floor,
  /// preventing isolated loud clicks or overlapping bursts from crushing
  /// legitimate Morse pulse detection.
  static ({double highThreshold, double lowThreshold, double robustHigh})
      computeEnvelopeThresholds({
    required Float64List envelope,
    required double thresholdRatio,
  }) {
    if (envelope.isEmpty) {
      return (highThreshold: 0.0, lowThreshold: 0.0, robustHigh: 0.0);
    }

    double maxVal = 0.0;
    for (int i = 0; i < envelope.length; i++) {
      if (envelope[i] > maxVal) {
        maxVal = envelope[i];
      }
    }
    if (maxVal <= MathConstants.normEpsilon) {
      return (highThreshold: 0.0, lowThreshold: 0.0, robustHigh: 0.0);
    }

    final int stride = math.max(
      MathConstants.intOne,
      envelope.length ~/ SignalConstants.robustFloorSampleBudget,
    );
    final double activeCutoff = maxVal * SignalConstants.robustActiveMinRatio;
    final List<double> activeSamples = <double>[];
    final List<double> sampledAll = <double>[];

    for (int i = 0; i < envelope.length; i += stride) {
      final double v = envelope[i];
      sampledAll.add(v);
      if (v > activeCutoff) {
        activeSamples.add(v);
      }
    }

    double robustHigh = maxVal;
    if (activeSamples.length >= SignalConstants.robustMinActiveSampleCount) {
      activeSamples.sort();
      final int highIdx =
          (activeSamples.length * SignalConstants.robustHighPercentile)
              .floor()
              .clamp(0, activeSamples.length - MathConstants.intOne);
      robustHigh = activeSamples[highIdx];
    }

    double noiseFloor = 0.0;
    if (sampledAll.isNotEmpty) {
      sampledAll.sort();
      final int floorIdx =
          (sampledAll.length * SignalConstants.robustNoiseFloorPercentile)
              .floor()
              .clamp(0, sampledAll.length - MathConstants.intOne);
      noiseFloor = math.min(
        sampledAll[floorIdx],
        robustHigh * SignalConstants.robustMaxNoiseFloorRatio,
      );
    }

    final double span = math.max(
      MathConstants.normEpsilon,
      robustHigh - noiseFloor,
    );
    final double highThreshold = noiseFloor + span * thresholdRatio;
    final double lowThreshold = noiseFloor +
        span * (thresholdRatio * SignalConstants.hysteresisLowFactor);

    return (
      highThreshold: highThreshold,
      lowThreshold: lowThreshold,
      robustHigh: robustHigh,
    );
  }

  /// Extracts raw ON/OFF intervals using robust percentile thresholds,
  /// Schmitt-trigger hysteresis, and short-dropout bridging.
  static List<RawPulse> extractRawPulses({
    required Float64List envelope,
    required int sampleRateHz,
    required double offsetSec,
    double thresholdRatio = SignalConstants.defaultThresholdRatio,
    double minPulseMs = SignalConstants.defaultMinPulseMs,
  }) {
    if (envelope.isEmpty || sampleRateHz <= 0) {
      return const <RawPulse>[];
    }

    final ({double highThreshold, double lowThreshold, double robustHigh})
        thresholds = computeEnvelopeThresholds(
      envelope: envelope,
      thresholdRatio: thresholdRatio,
    );
    if (thresholds.robustHigh <= MathConstants.normEpsilon) {
      return const <RawPulse>[];
    }

    final List<int> starts = <int>[];
    final List<int> ends = <int>[];

    bool prevActive = envelope[0] >= thresholds.highThreshold;
    if (prevActive) {
      starts.add(0);
    }
    for (int i = MathConstants.intOne; i < envelope.length; i++) {
      final double v = envelope[i];
      final bool active = prevActive
          ? v >= thresholds.lowThreshold
          : v >= thresholds.highThreshold;
      if (active && !prevActive) {
        starts.add(i);
      } else if (!active && prevActive) {
        ends.add(i - MathConstants.intOne);
      }
      prevActive = active;
    }
    if (prevActive) {
      ends.add(envelope.length - MathConstants.intOne);
    }

    final int rawPairCount = math.min(starts.length, ends.length);
    if (rawPairCount == 0) {
      return const <RawPulse>[];
    }

    final int maxBridgeGapSamples =
        ((SignalConstants.minGapBridgeMs / MathConstants.millisecondsPerSecond) *
                sampleRateHz)
            .round();
    final List<int> bridgedStarts = <int>[starts[0]];
    final List<int> bridgedEnds = <int>[ends[0]];

    for (int i = MathConstants.intOne; i < rawPairCount; i++) {
      final int lastIdx = bridgedEnds.length - MathConstants.intOne;
      final int gapSamples = starts[i] - bridgedEnds[lastIdx];
      if (gapSamples < maxBridgeGapSamples) {
        bridgedEnds[lastIdx] = ends[i];
      } else {
        bridgedStarts.add(starts[i]);
        bridgedEnds.add(ends[i]);
      }
    }

    final List<RawPulse> pulses = <RawPulse>[];
    double? prevEndSec;

    for (int i = 0; i < bridgedStarts.length; i++) {
      final double startSec = offsetSec + bridgedStarts[i] / sampleRateHz;
      final double endSec = offsetSec + bridgedEnds[i] / sampleRateHz;
      final double durationMs =
          (endSec - startSec) * MathConstants.millisecondsPerSecond;
      if (durationMs < minPulseMs) {
        continue;
      }
      final double gapMs = prevEndSec == null
          ? 0.0
          : (startSec - prevEndSec) * MathConstants.millisecondsPerSecond;
      pulses.add(
        RawPulse(
          startSec: startSec,
          endSec: endSec,
          durationMs: durationMs,
          gapBeforeMs: gapMs,
        ),
      );
      prevEndSec = endSec;
    }

    return pulses;
  }

  /// Classifies [rawPulses] into dot/dash [PulseEvent]s and grouped words.
  static PulseClassificationResult classify({
    required List<RawPulse> rawPulses,
    required AnalysisConfig config,
  }) {
    if (rawPulses.isEmpty) {
      return PulseClassificationResult(
        pulses: const <PulseEvent>[],
        wordGroups: const <List<String>>[],
        effectiveDashThresholdMs: config.dashThresholdMs,
        effectiveCharGapMs: config.charGapMs,
        effectiveWordGapMs: config.wordGapMs,
        estimatedWpm: 0.0,
      );
    }

    double dashThresholdMs = config.dashThresholdMs;
    double charGapMs = config.charGapMs;
    double wordGapMs = config.wordGapMs;
    double estimatedDotMs =
        config.dashThresholdMs / SignalConstants.adaptiveFallbackDashMultiplier;

    if (config.autoDetectTiming) {
      final _TimingEstimate estimate = _estimateAdaptiveTiming(
        rawPulses: rawPulses,
        fallbackDashMs: config.dashThresholdMs,
        fallbackCharGapMs: config.charGapMs,
        fallbackWordGapMs: config.wordGapMs,
      );
      dashThresholdMs = estimate.dashThresholdMs;
      charGapMs = estimate.charGapMs;
      wordGapMs = estimate.wordGapMs;
      estimatedDotMs = estimate.estimatedDotMs;
    } else {
      final List<double> dotDurations = rawPulses
          .where((RawPulse p) => p.durationMs < dashThresholdMs)
          .map((RawPulse p) => p.durationMs)
          .toList();
      if (dotDurations.isNotEmpty) {
        estimatedDotMs = _mean(dotDurations);
      } else {
        estimatedDotMs = _mean(
              rawPulses.map((RawPulse p) => p.durationMs).toList(),
            ) /
            MathConstants.doubleThree;
      }
    }

    final List<PulseEvent> events = <PulseEvent>[];
    final List<List<String>> wordGroups = <List<String>>[];
    List<String> currentWord = <String>[];
    final StringBuffer currentChar = StringBuffer();
    int groupIndex = 0;

    for (int i = 0; i < rawPulses.length; i++) {
      final RawPulse pulse = rawPulses[i];
      final String symbol = pulse.durationMs >= dashThresholdMs
          ? MorseTables.dashSymbol
          : MorseTables.dotSymbol;

      bool startsNewWord = false;
      if (i > 0 && pulse.gapBeforeMs >= charGapMs) {
        currentWord.add(currentChar.toString());
        currentChar.clear();
        groupIndex += MathConstants.intOne;

        if (pulse.gapBeforeMs >= wordGapMs) {
          wordGroups.add(currentWord);
          currentWord = <String>[];
          startsNewWord = true;
        }
      }

      currentChar.write(symbol);
      events.add(
        PulseEvent(
          index: i,
          startSec: pulse.startSec,
          endSec: pulse.endSec,
          durationMs: pulse.durationMs,
          gapBeforeMs: pulse.gapBeforeMs,
          symbol: symbol,
          groupIndex: groupIndex,
          startsNewWord: startsNewWord,
        ),
      );
    }

    if (currentChar.isNotEmpty) {
      currentWord.add(currentChar.toString());
    }
    if (currentWord.isNotEmpty) {
      wordGroups.add(currentWord);
    }

    final double estimatedWpm = estimatedDotMs > MathConstants.normEpsilon
        ? SignalConstants.parisWpmConstantMs / estimatedDotMs
        : 0.0;

    return PulseClassificationResult(
      pulses: events,
      wordGroups: wordGroups,
      effectiveDashThresholdMs: dashThresholdMs,
      effectiveCharGapMs: charGapMs,
      effectiveWordGapMs: wordGapMs,
      estimatedWpm: estimatedWpm,
    );
  }

  static _TimingEstimate _estimateAdaptiveTiming({
    required List<RawPulse> rawPulses,
    required double fallbackDashMs,
    required double fallbackCharGapMs,
    required double fallbackWordGapMs,
  }) {
    final List<double> durations =
        rawPulses.map((RawPulse p) => p.durationMs).toList()..sort();

    double estimatedDotMs;
    double dashThresholdMs;

    if (durations.length >= MathConstants.intTwo) {
      final _TwoClusterResult pulseClusters = _kMeans1DTwoClusters(durations);
      final double ratio = pulseClusters.highCenter /
          (pulseClusters.lowCenter + MathConstants.normEpsilon);
      if (ratio >= SignalConstants.adaptiveMinDashToDotRatio) {
        estimatedDotMs = pulseClusters.lowCenter;
        dashThresholdMs = (pulseClusters.lowCenter + pulseClusters.highCenter) *
            MathConstants.doubleHalf;
      } else {
        final double medianDur = durations[durations.length ~/ MathConstants.intTwo];
        if (medianDur >= fallbackDashMs) {
          estimatedDotMs = medianDur / MathConstants.doubleThree;
          dashThresholdMs =
              estimatedDotMs * SignalConstants.adaptiveFallbackDashMultiplier;
        } else {
          estimatedDotMs = medianDur;
          dashThresholdMs =
              estimatedDotMs * SignalConstants.adaptiveFallbackDashMultiplier;
        }
      }
    } else {
      final double singleDur = durations.first;
      if (singleDur >= fallbackDashMs) {
        estimatedDotMs = singleDur / MathConstants.doubleThree;
        dashThresholdMs = fallbackDashMs;
      } else {
        estimatedDotMs = singleDur;
        dashThresholdMs =
            singleDur * SignalConstants.adaptiveFallbackDashMultiplier;
      }
    }

    double charGapMs =
        estimatedDotMs * SignalConstants.adaptiveCharGapDotMultiplier;
    double wordGapMs =
        estimatedDotMs * SignalConstants.adaptiveWordGapDotMultiplier;

    final List<double> positiveGaps = rawPulses
        .skip(MathConstants.intOne)
        .map((RawPulse p) => p.gapBeforeMs)
        .where((double gap) => gap > 0.0)
        .toList()
      ..sort();

    if (positiveGaps.length >= MathConstants.intTwo) {
      final double outlierCutoffMs =
          estimatedDotMs * SignalConstants.adaptiveWordOutlierDotMultiplier;
      final List<double> charCandidateGaps = positiveGaps
          .where((double gap) => gap <= outlierCutoffMs)
          .toList();
      final List<double> gapsForCharCluster =
          charCandidateGaps.length >= MathConstants.intTwo
              ? charCandidateGaps
              : positiveGaps;

      final _TwoClusterResult gapClusters =
          _kMeans1DTwoClusters(gapsForCharCluster);
      final double gapRatio = gapClusters.highCenter /
          (gapClusters.lowCenter + MathConstants.normEpsilon);
      if (gapRatio >= SignalConstants.adaptiveCharGapClusterRatio) {
        final double candidateCharGap =
            (gapClusters.lowCenter + gapClusters.highCenter) *
                MathConstants.doubleHalf;
        if (candidateCharGap >=
                gapClusters.lowCenter *
                    SignalConstants.adaptiveCharGapIntraMultiplier &&
            candidateCharGap >=
                estimatedDotMs *
                    SignalConstants.adaptiveCharGapMinDotMultiplier) {
          charGapMs = math.min(
            candidateCharGap,
            estimatedDotMs * MathConstants.doubleThree,
          );
        }
      }

      final List<double> longGaps = positiveGaps
          .where((double g) => g >= charGapMs)
          .toList();
      if (longGaps.length >= MathConstants.intTwo) {
        final _TwoClusterResult wordClusters = _kMeans1DTwoClusters(longGaps);
        final double wordRatio = wordClusters.highCenter /
            (wordClusters.lowCenter + MathConstants.normEpsilon);
        if (wordRatio >= SignalConstants.adaptiveWordGapClusterRatio) {
          wordGapMs = (wordClusters.lowCenter + wordClusters.highCenter) *
              MathConstants.doubleHalf;
        }
      }
    } else if (positiveGaps.isEmpty) {
      charGapMs = fallbackCharGapMs;
      wordGapMs = fallbackWordGapMs;
    }

    if (wordGapMs <= charGapMs) {
      wordGapMs = charGapMs * MathConstants.doubleTwo;
    }

    return _TimingEstimate(
      estimatedDotMs: estimatedDotMs,
      dashThresholdMs: dashThresholdMs,
      charGapMs: charGapMs,
      wordGapMs: wordGapMs,
    );
  }

  static _TwoClusterResult _kMeans1DTwoClusters(List<double> sortedValues) {
    double cLow = sortedValues.first;
    double cHigh = sortedValues.last;

    for (int iter = 0;
        iter < SignalConstants.adaptiveClusterMaxIterations;
        iter++) {
      double lowSum = 0.0;
      int lowCount = 0;
      double highSum = 0.0;
      int highCount = 0;

      for (final double val in sortedValues) {
        if ((val - cLow).abs() <= (val - cHigh).abs()) {
          lowSum += val;
          lowCount += MathConstants.intOne;
        } else {
          highSum += val;
          highCount += MathConstants.intOne;
        }
      }

      final double nextLow = lowCount > 0 ? lowSum / lowCount : cLow;
      final double nextHigh = highCount > 0 ? highSum / highCount : cHigh;

      final double delta = (nextLow - cLow).abs() + (nextHigh - cHigh).abs();
      cLow = nextLow;
      cHigh = nextHigh;
      if (delta < SignalConstants.adaptiveConvergenceToleranceMs) {
        break;
      }
    }

    return cLow <= cHigh
        ? _TwoClusterResult(lowCenter: cLow, highCenter: cHigh)
        : _TwoClusterResult(lowCenter: cHigh, highCenter: cLow);
  }

  static double _mean(List<double> values) {
    if (values.isEmpty) {
      return 0.0;
    }
    double sum = 0.0;
    for (final double v in values) {
      sum += v;
    }
    return sum / values.length;
  }
}

class _TimingEstimate {
  const _TimingEstimate({
    required this.estimatedDotMs,
    required this.dashThresholdMs,
    required this.charGapMs,
    required this.wordGapMs,
  });

  final double estimatedDotMs;
  final double dashThresholdMs;
  final double charGapMs;
  final double wordGapMs;
}

class _TwoClusterResult {
  const _TwoClusterResult({required this.lowCenter, required this.highCenter});
  final double lowCenter;
  final double highCenter;
}
