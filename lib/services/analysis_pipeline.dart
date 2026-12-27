import 'dart:typed_data';

import '../models/analysis_config.dart';
import '../models/analysis_result.dart';
import '../models/audio_buffer.dart';
import '../models/morse_decode_result.dart';
import 'audio/wav_codec.dart';
import 'dsp/signal_processor.dart';
import 'morse/morse_decoder.dart';
import 'morse/pulse_extractor.dart';
import 'platform_io.dart';

/// End-to-end Morse signal analysis pipeline supporting background isolate
/// execution on native targets and in-memory execution on web preview builds.
class AnalysisPipeline {
  /// Creates an [AnalysisPipeline].
  const AnalysisPipeline();

  /// Pure synchronous DSP + pulse extraction + Morse decoding pass.
  static AnalysisResult runSync({
    required AudioBuffer buffer,
    required AnalysisConfig config,
  }) {
    final ProcessedSignal processed = SignalProcessor.process(
      buffer: buffer,
      config: config,
    );

    final List<RawPulse> rawPulses = PulseExtractor.extractRawPulses(
      envelope: processed.smoothedEnvelope,
      sampleRateHz: buffer.sampleRateHz,
      offsetSec: processed.windowStartSec,
      thresholdRatio: config.thresholdRatio,
      minPulseMs: config.minPulseMs,
    );

    final PulseClassificationResult classification = PulseExtractor.classify(
      rawPulses: rawPulses,
      config: config,
    );

    final MorseDecodeResult decodeResult = MorseDecoder.decode(classification);

    final Uint8List surroundingWavBytes = WavCodec.encodeMonoPcm16(
      processed.surroundingSegment,
      buffer.sampleRateHz,
    );
    final Uint8List isolatedWavBytes = WavCodec.encodeMonoPcm16(
      processed.isolatedSamples,
      buffer.sampleRateHz,
    );

    return AnalysisResult(
      sourceLabel: buffer.sourceLabel,
      sampleRateHz: buffer.sampleRateHz,
      carrierFrequencyHz: processed.carrierFrequencyHz,
      pulses: classification.pulses,
      decodeResult: decodeResult,
      plotData: processed.plotData,
      surroundingWavBytes: surroundingWavBytes,
      isolatedWavBytes: isolatedWavBytes,
    );
  }

  /// Runs the analysis via [PlatformIo.runInBackground] and persists temporary
  /// WAV clips on native platforms.
  Future<AnalysisResult> analyze({
    required AudioBuffer buffer,
    required AnalysisConfig config,
  }) async {
    final AnalysisResult computed = await PlatformIo.runInBackground(
      () => runSync(buffer: buffer, config: config),
    );

    final ({String? surroundingPath, String? isolatedPath}) saved =
        await PlatformIo.persistWavClips(
      surroundingWavBytes: computed.surroundingWavBytes,
      isolatedWavBytes: computed.isolatedWavBytes,
    );

    return computed.withAudioPaths(
      surroundingWavPath: saved.surroundingPath,
      isolatedWavPath: saved.isolatedPath,
    );
  }
}
