import 'dart:math' as math;
import 'dart:typed_data';

import '../../constants/math_constants.dart';
import '../../constants/morse_tables.dart';
import '../../constants/signal_constants.dart';
import '../../constants/ui_strings.dart';
import '../../models/audio_buffer.dart';

/// Pure-Dart synthesizer producing a realistic 2-block multi-carrier QSO demo
/// with continuous background interference for quick verification.
abstract final class DemoMorseSynthesizer {
  /// Synthesizes an [AudioBuffer] containing two distinct Morse blocks:
  /// Block 1 in International Morse (`TNX QTH TOKYO 73`) and Block 2 in
  /// Japanese Wabun Morse (`O-HA RI-YO DO-U-ZO`) with a steady interfering tone.
  static AudioBuffer createDemoBuffer() {
    const int sampleRateHz = SignalConstants.demoSampleRateHz;
    const double dotUnitSec = SignalConstants.demoDotUnitSec;
    final List<_ToneInterval> intervals = <_ToneInterval>[];
    double cursorSec = SignalConstants.demoLeadingSilenceSec;

    cursorSec = _appendPatternIntervals(
      pattern: SignalConstants.demoBlock1MorsePattern,
      carrierHz: SignalConstants.demoCarrierHz,
      dotUnitSec: dotUnitSec,
      startSec: cursorSec,
      out: intervals,
    );
    cursorSec += SignalConstants.demoInterBlockGapSec;
    cursorSec = _appendPatternIntervals(
      pattern: SignalConstants.demoBlock2MorsePattern,
      carrierHz: SignalConstants.demoBlock2CarrierHz,
      dotUnitSec: dotUnitSec,
      startSec: cursorSec,
      out: intervals,
    );

    final double totalDurationSec =
        cursorSec + SignalConstants.demoTrailingSilenceSec;
    final int sampleCount = (totalDurationSec * sampleRateHz).ceil();
    final Float64List samples = Float64List(sampleCount);
    final int rampSamples = math.max(
      MathConstants.intOne,
      (SignalConstants.demoRampSec * sampleRateHz).round(),
    );

    for (final _ToneInterval interval in intervals) {
      final int startIdx =
          math.max(0, (interval.startSec * sampleRateHz).round());
      final int endIdx =
          math.min(sampleCount, (interval.endSec * sampleRateHz).round());
      final int len = endIdx - startIdx;
      for (int i = 0; i < len; i++) {
        double env = MathConstants.doubleOne;
        if (i < rampSamples) {
          env = i / rampSamples;
        } else if (len - MathConstants.intOne - i < rampSamples) {
          env = (len - MathConstants.intOne - i) / rampSamples;
        }
        final int globalIdx = startIdx + i;
        final double t = globalIdx / sampleRateHz;
        samples[globalIdx] += SignalConstants.demoToneAmplitude *
            env *
            math.sin(MathConstants.twoPi * interval.carrierHz * t);
      }
    }

    for (int i = 0; i < sampleCount; i++) {
      final double t = i / sampleRateHz;
      samples[i] += SignalConstants.demoInterferingAmplitude *
          math.sin(
            MathConstants.twoPi * SignalConstants.demoInterferingToneHz * t,
          );
    }

    return AudioBuffer(
      samples: samples,
      sampleRateHz: sampleRateHz,
      sourceLabel: UiStrings.demoSampleSourceLabel,
    );
  }

  static double _appendPatternIntervals({
    required String pattern,
    required double carrierHz,
    required double dotUnitSec,
    required double startSec,
    required List<_ToneInterval> out,
  }) {
    double cursorSec = startSec;
    final List<String> tokens = pattern
        .split(SignalConstants.demoSpaceToken)
        .where((String token) => token.isNotEmpty)
        .toList();

    for (int tokenIdx = 0; tokenIdx < tokens.length; tokenIdx++) {
      final String token = tokens[tokenIdx];
      if (token == SignalConstants.demoWordSlashToken) {
        cursorSec += dotUnitSec * MathConstants.doubleSeven;
        continue;
      }

      for (int symIdx = 0; symIdx < token.length; symIdx++) {
        final String symbol = token[symIdx];
        final double durSec = symbol == MorseTables.dashSymbol
            ? dotUnitSec * MathConstants.doubleThree
            : dotUnitSec;
        out.add(
          _ToneInterval(
            startSec: cursorSec,
            endSec: cursorSec + durSec,
            carrierHz: carrierHz,
          ),
        );
        cursorSec += durSec;
        if (symIdx < token.length - MathConstants.intOne) {
          cursorSec += dotUnitSec;
        }
      }

      if (tokenIdx < tokens.length - MathConstants.intOne &&
          tokens[tokenIdx + MathConstants.intOne] !=
              SignalConstants.demoWordSlashToken) {
        cursorSec += dotUnitSec * MathConstants.doubleThree;
      }
    }
    return cursorSec;
  }
}

class _ToneInterval {
  const _ToneInterval({
    required this.startSec,
    required this.endSec,
    required this.carrierHz,
  });
  final double startSec;
  final double endSec;
  final double carrierHz;
}
