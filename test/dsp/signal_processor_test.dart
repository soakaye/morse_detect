import 'package:flutter_test/flutter_test.dart';
import 'package:morse_detect/constants/signal_constants.dart';
import 'package:morse_detect/models/analysis_config.dart';
import 'package:morse_detect/models/analysis_result.dart';
import 'package:morse_detect/models/audio_buffer.dart';
import 'package:morse_detect/services/analysis_pipeline.dart';
import 'package:morse_detect/services/audio/wav_codec.dart';

import '../fixtures/synthetic_morse_generator.dart';
import '../test_constants.dart';

void main() {
  group('SignalProcessor and AnalysisPipeline', () {
    test('auto-detects carrier, surrounding waveform margin, and SOS Morse', () {
      final AudioBuffer buffer = SyntheticMorseGenerator.generate(
        pattern: TestConstants.patternSos,
        carrierHz: TestConstants.altCarrierHz,
        dotUnitSec: TestConstants.dotUnitStandardSec,
        leadingSilenceSec: TestConstants.leadingSilenceSec,
        trailingSilenceSec: TestConstants.trailingSilenceSec,
        interferingToneHz: TestConstants.stopbandHz,
        interferingAmplitude: TestConstants.noiseAmplitude,
      );

      const AnalysisConfig config = AnalysisConfig(
        contextMarginSec: TestConstants.manualContextMarginSec,
      );

      final AnalysisResult result = AnalysisPipeline.runSync(
        buffer: buffer,
        config: config,
      );

      expect(
        (result.carrierFrequencyHz - TestConstants.altCarrierHz).abs(),
        lessThan(TestConstants.carrierToleranceHz),
      );
      expect(result.decodeResult.internationalGrouped, TestConstants.expectedSos);

      // Verify surrounding waveform includes leading & trailing context margin.
      expect(
        result.plotData.windowStartSec,
        lessThan(result.plotData.signalStartSec),
      );
      expect(
        result.plotData.windowEndSec,
        greaterThan(result.plotData.signalEndSec),
      );
      expect(
        (result.plotData.signalStartSec - result.plotData.windowStartSec -
                TestConstants.manualContextMarginSec)
            .abs(),
        lessThan(TestConstants.timeToleranceSec),
      );

      // Verify decimation budgets and spectrogram output.
      expect(
        result.plotData.waveformTimesSec.length,
        lessThanOrEqualTo(SignalConstants.maxWaveformDisplayPoints),
      );
      expect(result.plotData.spectrogramTimesSec.isNotEmpty, isTrue);
      expect(result.plotData.spectrogramFreqsHz.isNotEmpty, isTrue);

      // Verify isolated and surrounding WAV payloads are valid RIFF/WAVE files.
      expect(WavCodec.isWavBytes(result.surroundingWavBytes), isTrue);
      expect(WavCodec.isWavBytes(result.isolatedWavBytes), isTrue);
    });

    test('decodes multi-word International Morse with word spaces', () {
      final AudioBuffer buffer = SyntheticMorseGenerator.generate(
        pattern: TestConstants.patternHiThere,
        carrierHz: TestConstants.carrierHz,
        dotUnitSec: TestConstants.dotUnitFastSec,
      );

      final AnalysisResult result = AnalysisPipeline.runSync(
        buffer: buffer,
        config: const AnalysisConfig(),
      );

      expect(
        result.decodeResult.internationalGrouped,
        TestConstants.expectedHiThere,
      );
    });

    test('decodes Japanese Wabun Morse with dakuten composition end-to-end', () {
      final AudioBuffer buffer = SyntheticMorseGenerator.generate(
        pattern: TestConstants.patternWabunGakkou,
        carrierHz: TestConstants.carrierHz,
        dotUnitSec: TestConstants.dotUnitSlowSec,
      );

      final AnalysisResult result = AnalysisPipeline.runSync(
        buffer: buffer,
        config: const AnalysisConfig(),
      );

      expect(
        result.decodeResult.wabunComposed,
        TestConstants.expectedWabunGakkouComposed,
      );
    });
  });
}
