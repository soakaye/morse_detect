import 'dart:math' as math;
import 'dart:typed_data';

import 'package:morse_detect/constants/math_constants.dart';
import 'package:morse_detect/constants/morse_tables.dart';
import 'package:morse_detect/models/audio_buffer.dart';

import '../test_constants.dart';

/// Deterministic synthetic Morse audio generator for repeatable DSP tests.
abstract final class SyntheticMorseGenerator {
  /// Generates a mono [AudioBuffer] encoding [pattern] (space-separated
  /// characters and `/` word separators) modulated onto [carrierHz].
  static AudioBuffer generate({
    required String pattern,
    int sampleRateHz = TestConstants.sampleRate,
    double carrierHz = TestConstants.carrierHz,
    double dotUnitSec = TestConstants.dotUnitStandardSec,
    double leadingSilenceSec = TestConstants.leadingSilenceSec,
    double trailingSilenceSec = TestConstants.trailingSilenceSec,
    double amplitude = TestConstants.toneAmplitude,
    double interferingToneHz = 0.0,
    double interferingAmplitude = 0.0,
  }) {
    final List<_Interval> segments = <_Interval>[];
    double cursorSec = leadingSilenceSec;

    final List<String> tokens = pattern
        .split(TestConstants.spaceSeparator)
        .where((String t) => t.isNotEmpty)
        .toList();

    for (int tokenIdx = 0; tokenIdx < tokens.length; tokenIdx++) {
      final String token = tokens[tokenIdx];
      if (token == TestConstants.wordSlashSeparator) {
        cursorSec += dotUnitSec * MathConstants.doubleSeven;
        continue;
      }

      for (int symIdx = 0; symIdx < token.length; symIdx++) {
        final String symbol = token[symIdx];
        final double durSec = symbol == MorseTables.dashSymbol
            ? dotUnitSec * MathConstants.doubleThree
            : dotUnitSec;
        segments.add(_Interval(startSec: cursorSec, endSec: cursorSec + durSec));
        cursorSec += durSec;
        if (symIdx < token.length - MathConstants.intOne) {
          cursorSec += dotUnitSec;
        }
      }

      if (tokenIdx < tokens.length - MathConstants.intOne &&
          tokens[tokenIdx + MathConstants.intOne] !=
              TestConstants.wordSlashSeparator) {
        cursorSec += dotUnitSec * MathConstants.doubleThree;
      }
    }

    final double totalDurationSec = cursorSec + trailingSilenceSec;
    final int sampleCount = (totalDurationSec * sampleRateHz).ceil();
    final Float64List samples = Float64List(sampleCount);
    final int rampSamples = math.max(
      MathConstants.intOne,
      (TestConstants.rampSeconds * sampleRateHz).round(),
    );

    for (final _Interval interval in segments) {
      final int startIdx = math.max(0, (interval.startSec * sampleRateHz).round());
      final int endIdx = math.min(
        sampleCount,
        (interval.endSec * sampleRateHz).round(),
      );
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
        samples[globalIdx] +=
            amplitude * env * math.sin(MathConstants.twoPi * carrierHz * t);
      }
    }

    if (interferingToneHz > 0.0 && interferingAmplitude > 0.0) {
      for (int i = 0; i < sampleCount; i++) {
        final double t = i / sampleRateHz;
        samples[i] += interferingAmplitude *
            math.sin(MathConstants.twoPi * interferingToneHz * t);
      }
    }

    return AudioBuffer(
      samples: samples,
      sampleRateHz: sampleRateHz,
      sourceLabel: TestConstants.testSourceLabel,
    );
  }
}

class _Interval {
  const _Interval({required this.startSec, required this.endSec});
  final double startSec;
  final double endSec;
}
