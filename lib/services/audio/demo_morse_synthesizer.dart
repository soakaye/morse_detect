import 'dart:math' as math;
import 'dart:typed_data';

import '../../constants/math_constants.dart';
import '../../constants/morse_tables.dart';
import '../../constants/signal_constants.dart';
import '../../constants/ui_strings.dart';
import '../../models/audio_buffer.dart';

/// Pure-Dart synthesizer producing a realistic demo Morse tone with background
/// interference for quick verification on all platforms (including web preview).
abstract final class DemoMorseSynthesizer {
  /// Synthesizes an [AudioBuffer] containing both International (`SOS`) and
  /// Japanese Wabun (`I-RO-HA`) Morse code surrounded by quiet margins.
  static AudioBuffer createDemoBuffer() {
    const int sampleRateHz = SignalConstants.demoSampleRateHz;
    const double dotUnitSec = SignalConstants.demoDotUnitSec;
    final List<_ToneInterval> intervals = <_ToneInterval>[];
    double cursorSec = SignalConstants.demoLeadingSilenceSec;

    final List<String> tokens = SignalConstants.demoMorsePattern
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
        intervals.add(
          _ToneInterval(startSec: cursorSec, endSec: cursorSec + durSec),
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
            math.sin(MathConstants.twoPi * SignalConstants.demoCarrierHz * t);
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
}

class _ToneInterval {
  const _ToneInterval({required this.startSec, required this.endSec});
  final double startSec;
  final double endSec;
}
