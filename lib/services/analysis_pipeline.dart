import 'dart:typed_data';

import '../models/analysis_config.dart';
import '../models/analysis_result.dart';
import '../models/audio_buffer.dart';
import '../models/morse_block_result.dart';
import '../models/morse_decode_result.dart';
import 'audio/wav_codec.dart';
import 'dsp/morse_region_detector.dart';
import 'dsp/signal_processor.dart';
import 'morse/morse_decoder.dart';
import 'morse/pulse_extractor.dart';
import 'platform_io.dart';

/// End-to-end multi-block Morse signal analysis pipeline supporting background
/// isolate execution on native targets and in-memory execution on web preview.
class AnalysisPipeline {
  /// Creates an [AnalysisPipeline].
  const AnalysisPipeline();

  /// Pure synchronous multi-block DSP + pulse extraction + Morse decoding pass.
  static AnalysisResult runSync({
    required AudioBuffer buffer,
    required AnalysisConfig config,
  }) {
    final bool isManualWindow = !config.autoDetectWindow &&
        (config.windowStartSec != null || config.windowEndSec != null);

    if (isManualWindow) {
      final ProcessedSignal processed = SignalProcessor.process(
        buffer: buffer,
        config: config,
      );
      final MorseBlockResult singleBlock = _buildBlock(
        blockIndex: 0,
        processed: processed,
        sampleRateHz: buffer.sampleRateHz,
        config: config,
      );
      return AnalysisResult.fromBlocks(
        sourceLabel: buffer.sourceLabel,
        sampleRateHz: buffer.sampleRateHz,
        totalDurationSec: buffer.durationSeconds,
        baseOffsetSeconds: buffer.baseOffsetSeconds,
        blocks: <MorseBlockResult>[singleBlock],
      );
    }

    final RegionDetectionOutput scan = MorseRegionDetector.detectRegions(
      samples: buffer.samples,
      sampleRateHz: buffer.sampleRateHz,
      config: config,
    );

    final List<MorseBlockResult> validBlocks = <MorseBlockResult>[];
    for (final DetectedRegion region in scan.regions) {
      final ProcessedSignal processed = SignalProcessor.processSpan(
        buffer: buffer,
        config: config,
        coreStartSample: region.startSample,
        coreEndSample: region.endSample,
        hintCarrierHz: region.estimatedCarrierHz,
        excludedFreqRanges: scan.suppressedFreqRanges,
      );
      final MorseBlockResult candidate = _buildBlock(
        blockIndex: validBlocks.length,
        processed: processed,
        sampleRateHz: buffer.sampleRateHz,
        config: config,
      );
      if (candidate.pulses.length >= config.blockMinPulses) {
        validBlocks.add(candidate);
      }
    }

    if (validBlocks.isEmpty) {
      final ProcessedSignal fallbackProcessed = SignalProcessor.process(
        buffer: buffer,
        config: config,
      );
      validBlocks.add(
        _buildBlock(
          blockIndex: 0,
          processed: fallbackProcessed,
          sampleRateHz: buffer.sampleRateHz,
          config: config,
        ),
      );
    }

    return AnalysisResult.fromBlocks(
      sourceLabel: buffer.sourceLabel,
      sampleRateHz: buffer.sampleRateHz,
      totalDurationSec: buffer.durationSeconds,
      baseOffsetSeconds: buffer.baseOffsetSeconds,
      blocks: validBlocks,
    );
  }

  /// Runs the analysis via [PlatformIo.runInBackground] and persists temporary
  /// WAV clips for every detected block on native platforms.
  Future<AnalysisResult> analyze({
    required AudioBuffer buffer,
    required AnalysisConfig config,
  }) async {
    final AnalysisResult computed = await PlatformIo.runInBackground(
      () => runSync(buffer: buffer, config: config),
    );

    final List<({String? surroundingPath, String? isolatedPath})> savedPaths =
        <({String? surroundingPath, String? isolatedPath})>[];
    for (final MorseBlockResult block in computed.effectiveBlocks) {
      final ({String? surroundingPath, String? isolatedPath}) saved =
          await PlatformIo.persistWavClips(
        surroundingWavBytes: block.surroundingWavBytes,
        isolatedWavBytes: block.isolatedWavBytes,
      );
      savedPaths.add(saved);
    }

    return computed.withBlockAudioPaths(savedPaths);
  }

  static MorseBlockResult _buildBlock({
    required int blockIndex,
    required ProcessedSignal processed,
    required int sampleRateHz,
    required AnalysisConfig config,
  }) {
    final List<RawPulse> rawPulses = PulseExtractor.extractRawPulses(
      envelope: processed.smoothedEnvelope,
      sampleRateHz: sampleRateHz,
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
      sampleRateHz,
    );
    final Uint8List isolatedWavBytes = WavCodec.encodeMonoPcm16(
      processed.isolatedSamples,
      sampleRateHz,
    );

    return MorseBlockResult(
      blockIndex: blockIndex,
      carrierFrequencyHz: processed.carrierFrequencyHz,
      pulses: classification.pulses,
      decodeResult: decodeResult,
      plotData: processed.plotData,
      surroundingWavBytes: surroundingWavBytes,
      isolatedWavBytes: isolatedWavBytes,
    );
  }
}
