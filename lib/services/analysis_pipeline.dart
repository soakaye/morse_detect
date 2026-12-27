import 'dart:typed_data';

import '../constants/math_constants.dart';
import '../constants/signal_constants.dart';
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
    final AudioBuffer workBuffer = _prepareWorkBuffer(buffer, config);
    final bool isManualWindow = !config.autoDetectWindow &&
        (config.windowStartSec != null || config.windowEndSec != null);

    if (isManualWindow) {
      final ProcessedSignal processed = SignalProcessor.process(
        buffer: workBuffer,
        config: config,
      );
      final MorseBlockResult singleBlock = _buildBlock(
        blockIndex: 0,
        processed: processed,
        sampleRateHz: workBuffer.sampleRateHz,
        config: config,
      );
      return AnalysisResult.fromBlocks(
        sourceLabel: buffer.sourceLabel,
        sampleRateHz: workBuffer.sampleRateHz,
        totalDurationSec: buffer.durationSeconds,
        baseOffsetSeconds: buffer.baseOffsetSeconds,
        blocks: <MorseBlockResult>[singleBlock],
      );
    }

    final RegionDetectionOutput scan = MorseRegionDetector.detectRegions(
      samples: workBuffer.samples,
      sampleRateHz: workBuffer.sampleRateHz,
      config: config,
    );

    final List<MorseBlockResult> validBlocks = <MorseBlockResult>[];
    for (final DetectedRegion region in scan.regions) {
      final ProcessedSignal processed = SignalProcessor.processSpan(
        buffer: workBuffer,
        config: config,
        coreStartSample: region.startSample,
        coreEndSample: region.endSample,
        hintCarrierHz: region.estimatedCarrierHz,
        excludedFreqRanges: scan.suppressedFreqRanges,
      );
      final MorseBlockResult candidate = _buildBlock(
        blockIndex: validBlocks.length,
        processed: processed,
        sampleRateHz: workBuffer.sampleRateHz,
        config: config,
      );
      if (candidate.pulses.length >= config.blockMinPulses) {
        validBlocks.add(candidate);
      }
    }

    if (validBlocks.isEmpty) {
      final ProcessedSignal fallbackProcessed = SignalProcessor.process(
        buffer: workBuffer,
        config: config,
      );
      validBlocks.add(
        _buildBlock(
          blockIndex: 0,
          processed: fallbackProcessed,
          sampleRateHz: workBuffer.sampleRateHz,
          config: config,
        ),
      );
    }

    return AnalysisResult.fromBlocks(
      sourceLabel: buffer.sourceLabel,
      sampleRateHz: workBuffer.sampleRateHz,
      totalDurationSec: buffer.durationSeconds,
      baseOffsetSeconds: buffer.baseOffsetSeconds,
      blocks: validBlocks,
    );
  }

  static AudioBuffer _prepareWorkBuffer(
    AudioBuffer buffer,
    AnalysisConfig config,
  ) {
    if (buffer.sampleRateHz <= SignalConstants.scanTargetMaxSampleRateHz) {
      return buffer;
    }
    final int decimFactor =
        buffer.sampleRateHz ~/ SignalConstants.scanDecimateTargetRateHz;
    final double decimatedSr = buffer.sampleRateHz / decimFactor;
    final double requiredNyquist = config.maxCarrierHz +
        SignalConstants.flankOuterOffsetHz +
        SignalConstants.nyquistSafetyMarginHz;
    final int outLen = buffer.samples.length ~/ decimFactor;
    if (decimFactor <= MathConstants.intOne ||
        (decimatedSr / MathConstants.doubleTwo) <= requiredNyquist ||
        outLen < SignalConstants.minAnalysisSamples) {
      return buffer;
    }

    final Float64List source = buffer.samples;
    final Float64List decimated = Float64List(outLen);
    final double invFactor = MathConstants.doubleOne / decimFactor;
    for (int i = 0; i < outLen; i++) {
      final int base = i * decimFactor;
      double acc = 0.0;
      for (int k = 0; k < decimFactor; k++) {
        acc += source[base + k];
      }
      decimated[i] = acc * invFactor;
    }

    return AudioBuffer(
      samples: decimated,
      sampleRateHz: decimatedSr.round(),
      sourceLabel: buffer.sourceLabel,
      baseOffsetSeconds: buffer.baseOffsetSeconds,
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
