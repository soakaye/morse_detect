import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:morse_detect/models/analysis_config.dart';
import 'package:morse_detect/models/morse_language.dart';
import 'package:morse_detect/services/analysis_pipeline.dart';
import 'package:morse_detect/services/audio/mic_recorder_service.dart';
import 'package:morse_detect/services/morse/morse_encoder.dart';

import '../test_constants.dart';

void main() {
  group('SilenceAutoCommitDetector', () {
    test('detects tone onset, triggers auto-commit after trailing silence, and decodes SOS',
        () {
      final encoded = MorseEncoder.encode(
        text: TestConstants.encoderInputEnglish,
        language: MorseLanguage.english,
        sampleRateHz: TestConstants.sampleRate,
        carrierHz: TestConstants.carrierHz,
        wpm: TestConstants.encoderTestWpm,
      );

      final SilenceAutoCommitDetector detector = SilenceAutoCommitDetector(
        sampleRateHz: TestConstants.sampleRate,
        silenceTimeoutSec: TestConstants.micSilenceTimeoutSec,
      );

      final int chunkLen =
          (TestConstants.micChunkDurationSec * TestConstants.sampleRate).round();

      // 1. Feed initial silence: should NOT trigger auto-commit.
      final Float64List silenceChunk = Float64List(chunkLen);
      expect(detector.feedSamples(silenceChunk).shouldCommit, isFalse);
      expect(detector.hasDetectedSignal, isFalse);

      // 2. Feed Morse tone samples.
      bool committedDuringTone = false;
      for (int offset = 0;
          offset < encoded.pcmSamples.length;
          offset += chunkLen) {
        final int end = (offset + chunkLen < encoded.pcmSamples.length)
            ? offset + chunkLen
            : encoded.pcmSamples.length;
        final Float64List slice = Float64List.sublistView(
          encoded.pcmSamples,
          offset,
          end,
        );
        if (detector.feedSamples(slice).shouldCommit) {
          committedDuringTone = true;
        }
      }
      expect(committedDuringTone, isFalse);
      expect(detector.hasDetectedSignal, isTrue);

      // 3. Feed trailing silence chunks until auto-commit fires.
      bool committed = false;
      for (int i = 0; i < 6; i++) {
        if (detector.feedSamples(silenceChunk).shouldCommit) {
          committed = true;
          break;
        }
      }
      expect(committed, isTrue);

      // 4. Verify the captured buffer decodes cleanly through AnalysisPipeline.
      final captured = detector.buildBuffer();
      final result = AnalysisPipeline.runSync(
        buffer: captured,
        config: const AnalysisConfig(),
      );
      expect(
        result.decodeResult.internationalGrouped,
        TestConstants.encoderInputEnglish,
      );
    });
  });
}
