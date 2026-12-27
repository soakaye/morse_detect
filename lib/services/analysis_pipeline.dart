import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

import '../constants/audio_constants.dart';
import '../models/analysis_config.dart';
import '../models/analysis_result.dart';
import '../models/audio_buffer.dart';
import '../models/morse_decode_result.dart';
import 'audio/wav_codec.dart';
import 'dsp/signal_processor.dart';
import 'morse/morse_decoder.dart';
import 'morse/pulse_extractor.dart';

/// End-to-end Morse signal analysis pipeline supporting background isolate
/// execution and temporary WAV export for cross-platform audio playback.
class AnalysisPipeline {
  /// Creates an [AnalysisPipeline] with an optional custom temp dir provider.
  AnalysisPipeline({Future<Directory> Function()? tempDirProvider})
      : _tempDirProvider = tempDirProvider ?? getTemporaryDirectory;

  final Future<Directory> Function() _tempDirProvider;

  /// Pure synchronous DSP + pulse extraction + Morse decoding pass.
  ///
  /// Safe to invoke either directly in unit tests or inside [Isolate.run].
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

  /// Runs the analysis in a background [Isolate] and persists temporary WAV
  /// artifacts for playback and user export.
  Future<AnalysisResult> analyze({
    required AudioBuffer buffer,
    required AnalysisConfig config,
  }) async {
    final AnalysisResult computed = await Isolate.run<AnalysisResult>(
      () => runSync(buffer: buffer, config: config),
    );

    final Directory baseTemp = await _tempDirProvider();
    final Directory sessionDir =
        await baseTemp.createTemp(AudioConstants.tempSessionPrefix);
    final String surroundingPath =
        '${sessionDir.path}${AudioConstants.pathSeparator}${AudioConstants.surroundingClipFileName}';
    final String isolatedPath =
        '${sessionDir.path}${AudioConstants.pathSeparator}${AudioConstants.isolatedAudioFileName}';

    await File(surroundingPath).writeAsBytes(
      computed.surroundingWavBytes,
      flush: true,
    );
    await File(isolatedPath).writeAsBytes(
      computed.isolatedWavBytes,
      flush: true,
    );

    return computed.withAudioPaths(
      surroundingWavPath: surroundingPath,
      isolatedWavPath: isolatedPath,
    );
  }
}
