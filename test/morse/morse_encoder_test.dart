import 'package:flutter_test/flutter_test.dart';
import 'package:morse_detect/models/analysis_config.dart';
import 'package:morse_detect/models/audio_buffer.dart';
import 'package:morse_detect/models/morse_language.dart';
import 'package:morse_detect/services/analysis_pipeline.dart';
import 'package:morse_detect/services/audio/wav_codec.dart';
import 'package:morse_detect/services/morse/morse_encoder.dart';

import '../test_constants.dart';

void main() {
  group('MorseEncoder round-trip', () {
    test('encodes English words and decodes back accurately via DSP pipeline',
        () {
      final encoded = MorseEncoder.encode(
        text: TestConstants.encoderInputEnglishWords,
        language: MorseLanguage.english,
        carrierHz: TestConstants.encoderTestFreqHz,
        wpm: TestConstants.encoderTestWpm,
      );

      expect(encoded.hasPulses, isTrue);
      expect(WavCodec.isWavBytes(encoded.wavBytes), isTrue);

      final AudioBuffer rxBuffer = AudioBuffer(
        samples: encoded.pcmSamples,
        sampleRateHz: encoded.sampleRateHz,
        sourceLabel: TestConstants.testSourceLabel,
      );
      final result = AnalysisPipeline.runSync(
        buffer: rxBuffer,
        config: const AnalysisConfig(),
      );

      expect(
        result.decodeResult.internationalGrouped,
        TestConstants.encoderExpectedEnglishWords,
      );
    });

    test('encodes Japanese Hiragana with small kana & dakuten/handakuten round-trip',
        () {
      for (final (String input, String expected) in const <(String, String)>[
        (
          TestConstants.encoderInputHiragana,
          TestConstants.encoderExpectedHiraganaDecoded,
        ),
        (
          TestConstants.encoderInputPanda,
          TestConstants.encoderExpectedPandaDecoded,
        ),
        (
          TestConstants.encoderInputArigatou,
          TestConstants.encoderExpectedArigatouDecoded,
        ),
      ]) {
        final encoded = MorseEncoder.encode(
          text: input,
          language: MorseLanguage.japanese,
          carrierHz: TestConstants.encoderTestFreqHz,
          wpm: TestConstants.encoderTestWpm,
        );

        final AudioBuffer rxBuffer = AudioBuffer(
          samples: encoded.pcmSamples,
          sampleRateHz: encoded.sampleRateHz,
          sourceLabel: TestConstants.testSourceLabel,
        );
        final result = AnalysisPipeline.runSync(
          buffer: rxBuffer,
          config: const AnalysisConfig(),
        );
        expect(result.decodeResult.wabunComposed, expected);
      }
    });
  });
}
