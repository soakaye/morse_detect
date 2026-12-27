import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:morse_detect/constants/math_constants.dart';
import 'package:morse_detect/constants/signal_constants.dart';
import 'package:morse_detect/constants/ui_strings.dart';
import 'package:morse_detect/models/analysis_config.dart';
import 'package:morse_detect/models/analysis_result.dart';
import 'package:morse_detect/models/audio_buffer.dart';
import 'package:morse_detect/services/analysis_pipeline.dart';
import 'package:morse_detect/services/audio/demo_morse_synthesizer.dart';

import '../fixtures/synthetic_morse_generator.dart';
import '../test_constants.dart';

AudioBuffer _concatBuffers({
  required AudioBuffer first,
  required AudioBuffer second,
  required double gapSec,
  double continuousToneHz = 0.0,
  double continuousToneAmp = 0.0,
  double noiseAmp = 0.0,
}) {
  final int sr = first.sampleRateHz;
  final int gapSamples = (gapSec * sr).round();
  final int total = first.samples.length + gapSamples + second.samples.length;
  final Float64List out = Float64List(total);
  for (int i = 0; i < first.samples.length; i++) {
    out[i] = first.samples[i];
  }
  final int secondStart = first.samples.length + gapSamples;
  for (int i = 0; i < second.samples.length; i++) {
    out[secondStart + i] = second.samples[i];
  }
  final math.Random rng = math.Random(TestConstants.syntheticSeed);
  for (int i = 0; i < total; i++) {
    final double t = i / sr;
    if (continuousToneHz > 0.0 && continuousToneAmp > 0.0) {
      out[i] += continuousToneAmp *
          math.sin(MathConstants.twoPi * continuousToneHz * t);
    }
    if (noiseAmp > 0.0) {
      out[i] += noiseAmp * (rng.nextDouble() * 2.0 - 1.0);
    }
  }
  return AudioBuffer(
    samples: out,
    sampleRateHz: sr,
    sourceLabel: 'multi_block_test.wav',
  );
}

void main() {
  group('Multi-block Morse region extraction', () {
    test('extracts two blocks with distinct carriers across silence gap', () {
      final AudioBuffer block1 = SyntheticMorseGenerator.generate(
        pattern: TestConstants.patternSos,
        carrierHz: 1050.0,
        dotUnitSec: TestConstants.dotUnitStandardSec,
        leadingSilenceSec: 0.4,
        trailingSilenceSec: 0.2,
      );
      final AudioBuffer block2 = SyntheticMorseGenerator.generate(
        pattern: TestConstants.patternHiThere,
        carrierHz: 740.0,
        dotUnitSec: TestConstants.dotUnitFastSec,
        leadingSilenceSec: 0.2,
        trailingSilenceSec: 0.4,
      );
      final AudioBuffer combined = _concatBuffers(
        first: block1,
        second: block2,
        gapSec: 2.2,
      );

      final AnalysisResult result = AnalysisPipeline.runSync(
        buffer: combined,
        config: const AnalysisConfig(),
      );

      expect(result.blockCount, 2);
      expect(result.hasMultipleBlocks, isTrue);
      expect(
        (result.blockAt(0).carrierFrequencyHz - 1050.0).abs(),
        lessThan(15.0),
      );
      expect(
        (result.blockAt(1).carrierFrequencyHz - 740.0).abs(),
        lessThan(15.0),
      );
      expect(
        result.blockAt(0).decodeResult.internationalGrouped,
        TestConstants.expectedSos,
      );
      expect(
        result.blockAt(1).decodeResult.internationalGrouped,
        TestConstants.expectedHiThere,
      );
    });

    test('splits alternating QSO blocks on sustained carrier pitch shift', () {
      final AudioBuffer block1 = SyntheticMorseGenerator.generate(
        pattern: TestConstants.patternSos,
        carrierHz: 700.0,
        dotUnitSec: TestConstants.dotUnitStandardSec,
        leadingSilenceSec: 0.3,
        trailingSilenceSec: 0.1,
      );
      final AudioBuffer block2 = SyntheticMorseGenerator.generate(
        pattern: TestConstants.patternSos,
        carrierHz: 1120.0,
        dotUnitSec: TestConstants.dotUnitStandardSec,
        leadingSilenceSec: 0.1,
        trailingSilenceSec: 0.3,
      );
      final AudioBuffer combined = _concatBuffers(
        first: block1,
        second: block2,
        gapSec: 0.45,
      );

      final AnalysisResult result = AnalysisPipeline.runSync(
        buffer: combined,
        config: const AnalysisConfig(),
      );

      expect(result.blockCount, 2);
      expect(
        (result.blockAt(0).carrierFrequencyHz - 700.0).abs(),
        lessThan(20.0),
      );
      expect(
        (result.blockAt(1).carrierFrequencyHz - 1120.0).abs(),
        lessThan(20.0),
      );
    });

    test('suppresses steady unkeyed interference tone and broadband noise', () {
      final AudioBuffer demoBuffer = DemoMorseSynthesizer.createDemoBuffer();
      final AnalysisResult result = AnalysisPipeline.runSync(
        buffer: demoBuffer,
        config: const AnalysisConfig(),
      );

      expect(result.blockCount, 2);
      expect(
        (result.blockAt(0).carrierFrequencyHz - SignalConstants.demoCarrierHz)
            .abs(),
        lessThan(20.0),
      );
      expect(
        (result.blockAt(1).carrierFrequencyHz -
                SignalConstants.demoBlock2CarrierHz)
            .abs(),
        lessThan(20.0),
      );
      expect(
        result.blockAt(0).decodeResult.internationalGrouped,
        TestConstants.abbrevSampleEnglish,
      );
      expect(
        result.blockAt(1).decodeResult.wabunComposed,
        TestConstants.abbrevSampleJapanese,
      );

      final AudioBuffer noisy = _concatBuffers(
        first: SyntheticMorseGenerator.generate(
          pattern: TestConstants.patternSos,
          carrierHz: 950.0,
          dotUnitSec: TestConstants.dotUnitStandardSec,
          leadingSilenceSec: 0.8,
          trailingSilenceSec: 0.8,
        ),
        second: AudioBuffer(
          samples: Float64List(TestConstants.sampleRate * 2),
          sampleRateHz: TestConstants.sampleRate,
          sourceLabel: 'silence.wav',
        ),
        gapSec: 0.5,
        continuousToneHz: 2350.0,
        continuousToneAmp: 0.25,
        noiseAmp: 0.04,
      );
      final AnalysisResult noisyResult = AnalysisPipeline.runSync(
        buffer: noisy,
        config: const AnalysisConfig(),
      );
      expect(noisyResult.blockCount, 1);
      expect(
        noisyResult.blockAt(0).decodeResult.internationalGrouped,
        TestConstants.expectedSos,
      );
    });

    test('keeps single block when manual window override is specified', () {
      final AudioBuffer demoBuffer = DemoMorseSynthesizer.createDemoBuffer();
      final AnalysisResult result = AnalysisPipeline.runSync(
        buffer: demoBuffer,
        config: const AnalysisConfig(
          autoDetectWindow: false,
          windowStartSec: 0.0,
          windowEndSec: 4.0,
        ),
      );

      expect(result.blockCount, 1);
      expect(result.hasMultipleBlocks, isFalse);
    });

    test('serializes blocks array and block_count into JSON export', () {
      final AudioBuffer demoBuffer = DemoMorseSynthesizer.createDemoBuffer();
      final AnalysisResult result = AnalysisPipeline.runSync(
        buffer: demoBuffer,
        config: const AnalysisConfig(),
      );
      final Map<String, Object> json = result.toJson();

      expect(json[UiStrings.jsonKeyBlockCount], 2);
      final Object? blocksRaw = json[UiStrings.jsonKeyBlocks];
      expect(blocksRaw, isA<List<Object?>>());
      final List<Object?> blocks = blocksRaw! as List<Object?>;
      expect(blocks.length, 2);
    });
  });
}
