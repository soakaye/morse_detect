import 'dart:math' as math;
import 'dart:typed_data';

import '../constants/math_constants.dart';
import '../constants/morse_tables.dart';
import '../constants/signal_constants.dart';
import '../models/analysis_config.dart';
import '../models/analysis_result.dart';
import '../models/audio_buffer.dart';
import '../models/morse_block_result.dart';
import '../models/morse_decode_result.dart';
import 'audio/wav_codec.dart';
import 'dsp/butterworth_filter.dart';
import 'dsp/fft_engine.dart';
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

    if (config.enableHarmonicRejection && validBlocks.length > MathConstants.intOne) {
      final List<MorseBlockResult> qualityFiltered = validBlocks
          .where((MorseBlockResult b) => !_isLowQualityMusicalBlock(b))
          .toList();
      if (qualityFiltered.isNotEmpty) {
        validBlocks
          ..clear()
          ..addAll(qualityFiltered);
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
    AudioBuffer working = buffer;
    if (buffer.sampleRateHz > SignalConstants.scanTargetMaxSampleRateHz) {
      final int decimFactor =
          buffer.sampleRateHz ~/ SignalConstants.scanDecimateTargetRateHz;
      final double decimatedSr = buffer.sampleRateHz / decimFactor;
      final double highestTargetHz = math.max(
        config.maxCarrierHz,
        math.max(
          config.lowPassCutoffHz ?? 0.0,
          config.carrierFreqOverrideHz ?? 0.0,
        ),
      );
      final double requiredNyquist = highestTargetHz +
          SignalConstants.flankOuterOffsetHz +
          SignalConstants.nyquistSafetyMarginHz;
      final int outLen = buffer.samples.length ~/ decimFactor;
      if (decimFactor > MathConstants.intOne &&
          (decimatedSr / MathConstants.doubleTwo) > requiredNyquist &&
          outLen >= SignalConstants.minAnalysisSamples) {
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
        working = AudioBuffer(
          samples: decimated,
          sampleRateHz: decimatedSr.round(),
          sourceLabel: buffer.sourceLabel,
          baseOffsetSeconds: buffer.baseOffsetSeconds,
        );
      }
    }

    final Float64List filteredSamples = ButterworthFilter.applyPreFilter(
      signal: working.samples,
      sampleRateHz: working.sampleRateHz,
      highPassCutoffHz: config.highPassCutoffHz,
      lowPassCutoffHz: config.lowPassCutoffHz,
    );
    if (identical(filteredSamples, working.samples)) {
      return working;
    }
    return AudioBuffer(
      samples: filteredSamples,
      sampleRateHz: working.sampleRateHz,
      sourceLabel: working.sourceLabel,
      baseOffsetSeconds: working.baseOffsetSeconds,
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
    List<RawPulse> rawPulses = PulseExtractor.extractRawPulses(
      envelope: processed.smoothedEnvelope,
      sampleRateHz: sampleRateHz,
      offsetSec: processed.windowStartSec,
      thresholdRatio: config.thresholdRatio,
      minPulseMs: config.minPulseMs,
    );

    if (config.enableHarmonicRejection && rawPulses.isNotEmpty) {
      final List<RawPulse> verified = _verifyPulsesPitchAndHarmonics(
        rawPulses: rawPulses,
        segment: processed.surroundingSegment,
        windowStartSec: processed.windowStartSec,
        sampleRateHz: sampleRateHz,
        carrierHz: processed.carrierFrequencyHz,
      );
      if (verified.isNotEmpty) {
        rawPulses = verified;
      }
    }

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

  static List<RawPulse> _verifyPulsesPitchAndHarmonics({
    required List<RawPulse> rawPulses,
    required Float64List segment,
    required double windowStartSec,
    required int sampleRateHz,
    required double carrierHz,
  }) {
    if (segment.length < SignalConstants.minAnalysisSamples ||
        sampleRateHz <= 0) {
      return rawPulses;
    }

    final List<double> subMagsPerPulse = <double>[];
    final List<({bool keep, double subMag})> checks =
        <({bool keep, double subMag})>[];
    final List<({double carrierMag, double subMag, double subProm, bool subFreqAligned})>
        subStats =
            <({double carrierMag, double subMag, double subProm, bool subFreqAligned})>[];

    for (final RawPulse pulse in rawPulses) {
      final int startIdx = ((pulse.startSec - windowStartSec) * sampleRateHz)
          .round()
          .clamp(0, segment.length);
      final int endIdx = ((pulse.endSec - windowStartSec) * sampleRateHz)
          .round()
          .clamp(startIdx, segment.length);
      final int pulseLen = endIdx - startIdx;
      if (pulseLen < SignalConstants.minAnalysisSamples) {
        checks.add((keep: true, subMag: 0.0));
        subStats.add(
          (carrierMag: 0.0, subMag: 0.0, subProm: 0.0, subFreqAligned: false),
        );
        continue;
      }

      final int fftSize = FftEngine.nextPowerOfTwo(
        math.max(pulseLen, SignalConstants.pulseVerifyMinSamples),
      ).clamp(
        SignalConstants.pulseVerifyMinSamples,
        SignalConstants.pulseVerifyMaxFftSize,
      );
      final int activeLen = math.min(pulseLen, fftSize);
      final int sliceStart = startIdx + ((pulseLen - activeLen) ~/ MathConstants.intTwo);
      final Float64List hann = FftEngine.hannWindow(activeLen);
      final Float64List realBuf = Float64List(fftSize);
      final Float64List imagBuf = Float64List(fftSize);
      for (int i = 0; i < activeLen; i++) {
        realBuf[i] = segment[sliceStart + i] * hann[i];
      }
      FftEngine.transformInPlace(realBuf, imagBuf);

      final int maxBin = fftSize ~/ MathConstants.intTwo;
      final double freqStep = sampleRateHz / fftSize;
      final int searchLowBin = math.max(
        MathConstants.intOne,
        ((carrierHz - SignalConstants.pulseVerifySearchHalfWidthHz) / freqStep)
            .floor(),
      );
      final int searchHighBin = math.min(
        maxBin - MathConstants.intOne,
        ((carrierHz + SignalConstants.pulseVerifySearchHalfWidthHz) / freqStep)
            .ceil(),
      );

      double peakMag = 0.0;
      int peakBin = searchLowBin;
      for (int bin = searchLowBin; bin <= searchHighBin; bin++) {
        final double re = realBuf[bin];
        final double im = imagBuf[bin];
        final double mag = math.sqrt(re * re + im * im);
        if (mag > peakMag) {
          peakMag = mag;
          peakBin = bin;
        }
      }

      final double carrierBinExact = carrierHz / freqStep;
      final int carrierBin = carrierBinExact
          .round()
          .clamp(MathConstants.intOne, maxBin - MathConstants.intOne);
      final double carrierMag = math.sqrt(
        realBuf[carrierBin] * realBuf[carrierBin] +
            imagBuf[carrierBin] * imagBuf[carrierBin],
      );

      double peakFreqHz = peakBin * freqStep;
      if (peakBin > MathConstants.intOne && peakBin < maxBin) {
        final double ml = math.sqrt(
          realBuf[peakBin - MathConstants.intOne] *
                  realBuf[peakBin - MathConstants.intOne] +
              imagBuf[peakBin - MathConstants.intOne] *
                  imagBuf[peakBin - MathConstants.intOne],
        );
        final double mr = math.sqrt(
          realBuf[peakBin + MathConstants.intOne] *
                  realBuf[peakBin + MathConstants.intOne] +
              imagBuf[peakBin + MathConstants.intOne] *
                  imagBuf[peakBin + MathConstants.intOne],
        );
        final double denom = ml - MathConstants.doubleTwo * peakMag + mr;
        if (denom.abs() > MathConstants.normEpsilon) {
          final double delta = (MathConstants.doubleHalf * (ml - mr) / denom)
              .clamp(-MathConstants.doubleHalf, MathConstants.doubleHalf);
          peakFreqHz = (peakBin + delta) * freqStep;
        }
      }

      final bool offCarrier =
          (peakFreqHz - carrierHz).abs() >
                  SignalConstants.pulseVerifyPitchToleranceHz &&
              carrierMag <
                  peakMag * SignalConstants.pulseVerifyBandGuardRatio;

      double subMag = 0.0;
      double subProm = 0.0;
      bool subFreqAligned = false;
      final int subApproxBin = (carrierHz /
              (SignalConstants.blockSubharmonicDivisorTwo * freqStep))
          .round();
      if (subApproxBin >= MathConstants.intTwo &&
          subApproxBin + MathConstants.intOne < maxBin) {
        double maxSub = 0.0;
        int bestSubBin = subApproxBin;
        for (int b = subApproxBin - MathConstants.intOne;
            b <= subApproxBin + MathConstants.intOne;
            b++) {
          final double re = realBuf[b];
          final double im = imagBuf[b];
          final double mag = math.sqrt(re * re + im * im);
          if (mag > maxSub) {
            maxSub = mag;
            bestSubBin = b;
          }
        }
        double subFreqHz = bestSubBin * freqStep;
        if (bestSubBin > MathConstants.intOne && bestSubBin < maxBin) {
          final double sml = math.sqrt(
            realBuf[bestSubBin - MathConstants.intOne] *
                    realBuf[bestSubBin - MathConstants.intOne] +
                imagBuf[bestSubBin - MathConstants.intOne] *
                    imagBuf[bestSubBin - MathConstants.intOne],
          );
          final double smr = math.sqrt(
            realBuf[bestSubBin + MathConstants.intOne] *
                    realBuf[bestSubBin + MathConstants.intOne] +
                imagBuf[bestSubBin + MathConstants.intOne] *
                    imagBuf[bestSubBin + MathConstants.intOne],
          );
          final double sDenom = sml - MathConstants.doubleTwo * maxSub + smr;
          if (sDenom.abs() > MathConstants.normEpsilon) {
            final double sDelta =
                (MathConstants.doubleHalf * (sml - smr) / sDenom)
                    .clamp(-MathConstants.doubleHalf, MathConstants.doubleHalf);
            subFreqHz = (bestSubBin + sDelta) * freqStep;
          }
        }
        final double expectedSubHz =
            peakFreqHz / SignalConstants.blockSubharmonicDivisorTwo;
        subFreqAligned = (subFreqHz - expectedSubHz).abs() <=
            SignalConstants.pulseVerifySubharmonicFreqToleranceRatio *
                expectedSubHz;

        final int leftF = math.max(
          0,
          bestSubBin - SignalConstants.blockSubharmonicFlankOffsetBins,
        );
        final int rightF = math.min(
          maxBin,
          bestSubBin + SignalConstants.blockSubharmonicFlankOffsetBins,
        );
        final double ml = math.sqrt(
          realBuf[leftF] * realBuf[leftF] + imagBuf[leftF] * imagBuf[leftF],
        );
        final double mr = math.sqrt(
          realBuf[rightF] * realBuf[rightF] +
              imagBuf[rightF] * imagBuf[rightF],
        );
        final double flank =
            (ml + mr) * MathConstants.doubleHalf + MathConstants.normEpsilon;
        subMag = maxSub;
        subProm = maxSub / flank;
      }

      subMagsPerPulse.add(subMag);
      subStats.add(
        (
          carrierMag: carrierMag,
          subMag: subMag,
          subProm: subProm,
          subFreqAligned: subFreqAligned,
        ),
      );
      checks.add((keep: !offCarrier, subMag: subMag));
    }

    double subFloor = 0.0;
    if (subMagsPerPulse.isNotEmpty) {
      final List<double> sortedSubs = List<double>.from(subMagsPerPulse)..sort();
      subFloor = sortedSubs[sortedSubs.length ~/ MathConstants.intTwo];
    }

    final List<RawPulse> kept = <RawPulse>[];
    double? prevEndSec;
    for (int i = 0; i < rawPulses.length; i++) {
      final ({double carrierMag, double subMag, double subProm, bool subFreqAligned})
          stat = subStats[i];
      final bool isCoModulatedHarmonic = stat.subFreqAligned &&
          stat.carrierMag > MathConstants.normEpsilon &&
          stat.subMag >=
              stat.carrierMag * SignalConstants.pulseVerifySubharmonicAmpRatio &&
          stat.subProm >= SignalConstants.pulseVerifySubharmonicMinProminence &&
          (subFloor <= MathConstants.normEpsilon ||
              stat.subMag >=
                  subFloor * SignalConstants.pulseVerifySubharmonicBoostRatio);
      if (!checks[i].keep || isCoModulatedHarmonic) {
        continue;
      }

      final RawPulse original = rawPulses[i];
      final double gapMs = prevEndSec == null
          ? 0.0
          : (original.startSec - prevEndSec) *
              MathConstants.millisecondsPerSecond;
      kept.add(
        RawPulse(
          startSec: original.startSec,
          endSec: original.endSec,
          durationMs: original.durationMs,
          gapBeforeMs: gapMs,
        ),
      );
      prevEndSec = original.endSec;
    }

    return kept;
  }

  static bool _isLowQualityMusicalBlock(MorseBlockResult block) {
    if (block.pulses.length >=
        SignalConstants.blockMinPulsesForRegularityCheck) {
      double minDur = block.pulses.first.durationMs;
      double maxDur = minDur;
      final List<double> dotDurations = <double>[];
      for (final pulse in block.pulses) {
        if (pulse.durationMs < minDur) {
          minDur = pulse.durationMs;
        }
        if (pulse.durationMs > maxDur) {
          maxDur = pulse.durationMs;
        }
        if (!pulse.isDash) {
          dotDurations.add(pulse.durationMs);
        }
      }
      final double durRatio = maxDur / (minDur + MathConstants.normEpsilon);
      if (durRatio > SignalConstants.blockMaxPulseDurationRatio) {
        return true;
      }
      if (dotDurations.length >= MathConstants.intTwo) {
        double sum = 0.0;
        for (final double d in dotDurations) {
          sum += d;
        }
        final double mean = sum / dotDurations.length;
        double varSum = 0.0;
        for (final double d in dotDurations) {
          final double diff = d - mean;
          varSum += diff * diff;
        }
        final double dotCv =
            math.sqrt(varSum / dotDurations.length) /
                (mean + MathConstants.normEpsilon);
        if (dotCv > SignalConstants.blockMaxDotCv) {
          return true;
        }
      }
    }

    final String intl = block.decodeResult.internationalGrouped;
    final String wabun = block.decodeResult.wabunComposed;
    final Map<int, int> groupCounts = <int, int>{};
    for (final pulse in block.pulses) {
      groupCounts[pulse.groupIndex] =
          (groupCounts[pulse.groupIndex] ?? 0) + MathConstants.intOne;
    }
    int longestGroup = 0;
    for (final int count in groupCounts.values) {
      if (count > longestGroup) {
        longestGroup = count;
      }
    }
    if (longestGroup <= SignalConstants.blockMaxUnresolvedGroupLen) {
      return false;
    }

    final List<String> intlTokens = intl
        .split(MorseTables.charSeparator)
        .where((String t) => t.isNotEmpty)
        .toList();
    final List<String> wabunTokens = wabun
        .split(MorseTables.charSeparator)
        .where((String t) => t.isNotEmpty)
        .toList();
    final double intlValidRatio = _validCharRatio(intlTokens);
    final double wabunValidRatio = _validCharRatio(wabunTokens);
    return math.max(intlValidRatio, wabunValidRatio) <
        SignalConstants.blockMinValidCharRatio;
  }

  static double _validCharRatio(List<String> tokens) {
    int totalChars = 0;
    int validChars = 0;
    for (final String token in tokens) {
      for (int i = 0; i < token.length; i++) {
        totalChars += MathConstants.intOne;
        if (token[i] != MorseTables.unknownSymbol) {
          validChars += MathConstants.intOne;
        }
      }
    }
    if (totalChars == 0) {
      return 0.0;
    }
    return validChars / totalChars;
  }
}
