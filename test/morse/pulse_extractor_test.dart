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
  });
}
