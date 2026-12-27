import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:morse_detect/constants/math_constants.dart';
import 'package:morse_detect/models/analysis_config.dart';
import 'package:morse_detect/models/audio_buffer.dart';
import 'package:morse_detect/services/analysis_pipeline.dart';
import 'package:morse_detect/services/morse/pulse_extractor.dart';

import '../fixtures/synthetic_morse_generator.dart';
import '../test_constants.dart';

void main() {
  group('PulseExtractor', () {
    test('adapts accurately across slow (12 WPM) and fast (25 WPM) speeds', () {
      final AudioBuffer slowBuffer = SyntheticMorseGenerator.generate(
        pattern: TestConstants.patternSos,
        dotUnitSec: TestConstants.dotUnitSlowSec,
      );
      final AudioBuffer fastBuffer = SyntheticMorseGenerator.generate(
        pattern: TestConstants.patternSos,
        dotUnitSec: TestConstants.dotUnitFastSec,
      );

      final slowResult = AnalysisPipeline.runSync(
        buffer: slowBuffer,
        config: const AnalysisConfig(autoDetectTiming: true),
      );
      final fastResult = AnalysisPipeline.runSync(
        buffer: fastBuffer,
        config: const AnalysisConfig(autoDetectTiming: true),
      );

      expect(slowResult.decodeResult.internationalGrouped, TestConstants.expectedSos);
      expect(fastResult.decodeResult.internationalGrouped, TestConstants.expectedSos);
      expect(
        fastResult.decodeResult.estimatedWpm,
        greaterThan(slowResult.decodeResult.estimatedWpm),
      );
    });

    test('honors manual dash and gap thresholds when auto timing is disabled', () {
      final AudioBuffer buffer = SyntheticMorseGenerator.generate(
        pattern: TestConstants.patternSos,
        dotUnitSec: TestConstants.dotUnitStandardSec,
      );

      const AnalysisConfig manualConfig = AnalysisConfig(
        autoDetectTiming: false,
        dashThresholdMs: TestConstants.manualDashThresholdMs,
        charGapMs: TestConstants.manualCharGapMs,
        wordGapMs: TestConstants.manualWordGapMs,
      );

      final result = AnalysisPipeline.runSync(
        buffer: buffer,
        config: manualConfig,
      );

      expect(result.decodeResult.internationalGrouped, TestConstants.expectedSos);
      expect(
        result.decodeResult.effectiveDashThresholdMs,
        TestConstants.manualDashThresholdMs,
      );
      expect(
        result.decodeResult.effectiveCharGapMs,
        TestConstants.manualCharGapMs,
      );
    });

    test('filters out short noise glitches below minPulseMs', () {
      const int sampleRate = TestConstants.sampleRate;
      const int totalSamples = sampleRate;
      final Float64List envelope = Float64List(totalSamples);

      final int glitchSamples =
          (TestConstants.glitchDurationSec * sampleRate).round();
      for (int i = 0; i < glitchSamples; i++) {
        envelope[i + TestConstants.envelopeTrimSamples] =
            MathConstants.doubleOne;
      }

      const int validStart = totalSamples ~/ MathConstants.intTwo;
      final int validLen = (TestConstants.dotUnitStandardSec * sampleRate).round();
      for (int i = 0; i < validLen; i++) {
        envelope[validStart + i] = MathConstants.doubleOne;
      }

      final List<RawPulse> pulses = PulseExtractor.extractRawPulses(
        envelope: envelope,
        sampleRateHz: sampleRate,
        offsetSec: 0.0,
      );

      expect(pulses.length, MathConstants.intOne);
    });

    test('splits weighted keying character gap cleanly into D N (-.. -.)', () {
      const List<RawPulse> weighted = <RawPulse>[
        RawPulse(startSec: 172.578, endSec: 172.789, durationMs: 210.5, gapBeforeMs: 0.0),
        RawPulse(startSec: 172.810, endSec: 172.901, durationMs: 90.7, gapBeforeMs: 21.9),
        RawPulse(startSec: 172.925, endSec: 173.014, durationMs: 88.8, gapBeforeMs: 24.3),
        RawPulse(startSec: 173.156, endSec: 173.331, durationMs: 175.1, gapBeforeMs: 141.7),
        RawPulse(startSec: 173.387, endSec: 173.446, durationMs: 58.5, gapBeforeMs: 56.2),
      ];

      final PulseClassificationResult classified = PulseExtractor.classify(
        rawPulses: weighted,
        config: const AnalysisConfig(autoDetectTiming: true),
      );

      expect(classified.wordGroups, <List<String>>[
        <String>['-..', '-.'],
      ]);
    });

    test('splits weighted keying with a large word gap outlier accurately', () {
      const List<RawPulse> multiWord = <RawPulse>[
        RawPulse(startSec: 0.0, endSec: 0.210, durationMs: 210.0, gapBeforeMs: 0.0),
        RawPulse(startSec: 0.232, endSec: 0.322, durationMs: 90.0, gapBeforeMs: 22.0),
        RawPulse(startSec: 0.346, endSec: 0.435, durationMs: 89.0, gapBeforeMs: 24.0),
        RawPulse(startSec: 0.577, endSec: 0.752, durationMs: 175.0, gapBeforeMs: 142.0),
        RawPulse(startSec: 0.808, endSec: 0.866, durationMs: 58.0, gapBeforeMs: 56.0),
        RawPulse(startSec: 1.566, endSec: 1.656, durationMs: 90.0, gapBeforeMs: 700.0),
        RawPulse(startSec: 1.682, endSec: 1.770, durationMs: 88.0, gapBeforeMs: 26.0),
      ];

      final PulseClassificationResult classified = PulseExtractor.classify(
        rawPulses: multiWord,
        config: const AnalysisConfig(autoDetectTiming: true),
      );

      expect(classified.wordGroups, <List<String>>[
        <String>['-..', '-.'],
        <String>['..'],
      ]);
    });
  });
}
