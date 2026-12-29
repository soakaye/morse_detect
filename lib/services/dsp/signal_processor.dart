import 'dart:math' as math;
import 'dart:typed_data';

import '../../constants/math_constants.dart';
import '../../constants/signal_constants.dart';
import '../../constants/ui_strings.dart';
import '../../models/analysis_config.dart';
import '../../models/audio_buffer.dart';
import '../../models/waveform_plot_data.dart';
import '../morse/pulse_extractor.dart';
import 'butterworth_filter.dart';
import 'carrier_detector.dart';
import 'morse_region_detector.dart';
import 'signal_decimator.dart';
import 'spectrogram_builder.dart';

/// Intermediate DSP output containing filtered envelopes, surrounding segment,
/// isolated audio samples, and plot-ready decimated arrays.
class ProcessedSignal {
  /// Creates a [ProcessedSignal].
  const ProcessedSignal({
    required this.carrierFrequencyHz,
    required this.surroundingSegment,
    required this.smoothedEnvelope,
    required this.isolatedSamples,
    required this.windowStartSec,
    required this.windowEndSec,
    required this.signalStartSec,
    required this.signalEndSec,
    required this.plotData,
  });

  final double carrierFrequencyHz;
  final Float64List surroundingSegment;
  final Float64List smoothedEnvelope;
  final Float64List isolatedSamples;
  final double windowStartSec;
  final double windowEndSec;
  final double signalStartSec;
  final double signalEndSec;
  final WaveformPlotData plotData;
}

/// Core signal processor implementing carrier detection, surrounding window
/// localization, bandpass envelope extraction, and visualization decimation.
abstract final class SignalProcessor {
  /// Detects the dominant single-tone carrier frequency in [[minHz], [maxHz]].
  static double detectCarrierFrequency({
    required Float64List samples,
    required int sampleRateHz,
    double minHz = SignalConstants.defaultMinCarrierHz,
    double maxHz = SignalConstants.defaultMaxCarrierHz,
    List<FreqExclusionRange> excludedFreqRanges = const <FreqExclusionRange>[],
    bool preferNarrowbandPure = false,
  }) {
    return CarrierDetector.detect(
      samples: samples,
      sampleRateHz: sampleRateHz,
      minHz: minHz,
      maxHz: maxHz,
      excludedFreqRanges: excludedFreqRanges,
      preferNarrowbandPure: preferNarrowbandPure,
    );
  }

  /// Processes a single candidate block spanning [[coreStartSample], [coreEndSample]].
  static ProcessedSignal processSpan({
    required AudioBuffer buffer,
    required AnalysisConfig config,
    required int coreStartSample,
    required int coreEndSample,
    double? hintCarrierHz,
    List<FreqExclusionRange> excludedFreqRanges = const <FreqExclusionRange>[],
  }) {
    final Float64List allSamples = buffer.samples;
    final int sampleRateHz = buffer.sampleRateHz;
    final int safeStart =
        math.max(0, math.min(coreStartSample, allSamples.length));
    final int safeEnd =
        math.max(safeStart, math.min(coreEndSample, allSamples.length));
    if (safeEnd - safeStart < SignalConstants.minAnalysisSamples) {
      return process(buffer: buffer, config: config);
    }

    final ({double minHz, double maxHz}) range = _effectiveCarrierRange(config);
    final double searchMinHz = hintCarrierHz != null
        ? math.max(range.minHz, hintCarrierHz - SignalConstants.carrierRefineHalfWidthHz)
        : range.minHz;
    final double searchMaxHz = hintCarrierHz != null
        ? math.min(range.maxHz, hintCarrierHz + SignalConstants.carrierRefineHalfWidthHz)
        : range.maxHz;
    final double carrierHz = config.carrierFreqOverrideHz ??
        CarrierDetector.detect(
          samples: SignalDecimator.slice(allSamples, safeStart, safeEnd),
          sampleRateHz: sampleRateHz,
          minHz: searchMinHz,
          maxHz: math.max(searchMinHz + MathConstants.doubleOne, searchMaxHz),
          excludedFreqRanges: excludedFreqRanges,
        );
    final int padSamples = math.max(
      (SignalConstants.blockScanPaddingSec * sampleRateHz).round(),
      (config.contextMarginSec * sampleRateHz).round(),
    );
    final int scanStart = math.max(0, safeStart - padSamples);
    final int scanEnd = math.min(allSamples.length, safeEnd + padSamples);
    final Float64List scanEnvelope = SignalDecimator.extractSmoothedEnvelope(
      samples: SignalDecimator.slice(allSamples, scanStart, scanEnd),
      sampleRateHz: sampleRateHz,
      carrierHz: carrierHz,
      bandpassHalfWidthHz: config.bandpassHalfWidthHz,
    );
    final SampleSpan localSpan = SignalDecimator.locateActiveSpan(
      envelope: scanEnvelope, sampleRateHz: sampleRateHz,
      thresholdRatio: config.thresholdRatio, minPulseMs: config.minPulseMs,
      anchorStartSample: safeStart - scanStart, anchorEndSample: safeEnd - scanStart,
    );
    final int refinedStart = scanStart + localSpan.startSample;
    final int refinedEnd = scanStart + localSpan.endSample;
    final int marginSamples = (config.contextMarginSec * sampleRateHz).round();
    int windowStart = math.max(0, refinedStart - marginSamples);
    int windowEnd = math.min(allSamples.length, refinedEnd + marginSamples);
    if (windowEnd - windowStart < SignalConstants.minAnalysisSamples) {
      windowStart = safeStart;
      windowEnd = safeEnd;
    }
    return _buildProcessedSegment(
      buffer: buffer, config: config, carrierHz: carrierHz,
      startSample: windowStart, endSample: windowEnd,
      signalStartSec: buffer.baseOffsetSeconds + refinedStart / sampleRateHz,
      signalEndSec: buffer.baseOffsetSeconds + refinedEnd / sampleRateHz,
      precomputedEnvelope: windowStart >= scanStart && windowEnd <= scanEnd
          ? SignalDecimator.slice(scanEnvelope, windowStart - scanStart, windowEnd - scanStart)
          : null,
    );
  }

  /// Processes [buffer] according to [config] and produces plot-ready arrays
  /// and isolated Morse playback audio.
  static ProcessedSignal process({
    required AudioBuffer buffer,
    required AnalysisConfig config,
  }) {
    if (buffer.samples.length < SignalConstants.minAnalysisSamples) {
      throw const FormatException(UiStrings.errorAudioTooShort);
    }
    final ({double minHz, double maxHz}) range = _effectiveCarrierRange(config);
    final bool isManual = !config.autoDetectWindow &&
        (config.windowStartSec != null || config.windowEndSec != null);

    if (isManual) {
      return _processManualWindow(buffer, config, range);
    }
    return _processAutoWindow(buffer, config, range);
  }

  static ProcessedSignal _processManualWindow(
    AudioBuffer buffer,
    AnalysisConfig config,
    ({double minHz, double maxHz}) range,
  ) {
    final int sr = buffer.sampleRateHz;
    final double reqStart = config.windowStartSec ?? 0.0;
    final double reqEnd = config.windowEndSec ?? buffer.durationSeconds;
    if (reqEnd <= reqStart) {
      throw const FormatException(UiStrings.errorInvalidWindowBounds);
    }
    final int startSample = math.max(0, (reqStart * sr).floor());
    final int endSample =
        math.min(buffer.samples.length, (reqEnd * sr).ceil());
    if (endSample - startSample < SignalConstants.minAnalysisSamples) {
      throw const FormatException(UiStrings.errorAudioTooShort);
    }
    final double carrierHz = config.carrierFreqOverrideHz ??
        CarrierDetector.detect(
          samples: SignalDecimator.slice(buffer.samples, startSample, endSample),
          sampleRateHz: sr,
          minHz: range.minHz,
          maxHz: range.maxHz,
          preferNarrowbandPure: config.enableHarmonicRejection,
        );
    return _buildProcessedSegment(
      buffer: buffer,
      config: config,
      carrierHz: carrierHz,
      startSample: startSample,
      endSample: endSample,
      signalStartSec: buffer.baseOffsetSeconds + startSample / sr,
      signalEndSec: buffer.baseOffsetSeconds + endSample / sr,
    );
  }

  static ProcessedSignal _processAutoWindow(
    AudioBuffer buffer,
    AnalysisConfig config,
    ({double minHz, double maxHz}) range,
  ) {
    final Float64List allSamples = buffer.samples;
    final int sr = buffer.sampleRateHz;
    final double carrierHz = config.carrierFreqOverrideHz ??
        CarrierDetector.detect(
          samples: allSamples,
          sampleRateHz: sr,
          minHz: range.minHz,
          maxHz: range.maxHz,
        );
    final Float64List fullEnvelope = SignalDecimator.extractSmoothedEnvelope(
      samples: allSamples,
      sampleRateHz: sr,
      carrierHz: carrierHz,
      bandpassHalfWidthHz: config.bandpassHalfWidthHz,
    );
    final SampleSpan activeSpan = SignalDecimator.locateActiveSpan(
      envelope: fullEnvelope,
      sampleRateHz: sr,
      thresholdRatio: config.thresholdRatio,
      minPulseMs: config.minPulseMs,
    );

    final int marginSamples = (config.contextMarginSec * sr).round();
    int startSample = math.max(0, activeSpan.startSample - marginSamples);
    int endSample =
        math.min(allSamples.length, activeSpan.endSample + marginSamples);
    if (endSample - startSample < SignalConstants.minAnalysisSamples) {
      startSample = 0;
      endSample = allSamples.length;
    }

    double signalStartSec =
        buffer.baseOffsetSeconds + activeSpan.startSample / sr;
    double signalEndSec = buffer.baseOffsetSeconds + activeSpan.endSample / sr;
    final int maxFallback = (SignalConstants.fallbackMaxWindowSec * sr).round();
    if (endSample - startSample > maxFallback &&
        activeSpan.startSample == 0 &&
        activeSpan.endSample == allSamples.length) {
      int peakIdx = 0;
      double peakEnv = 0.0;
      for (int i = 0; i < fullEnvelope.length; i++) {
        if (fullEnvelope[i] > peakEnv) {
          peakEnv = fullEnvelope[i];
          peakIdx = i;
        }
      }
      startSample = math.max(0, peakIdx - maxFallback ~/ MathConstants.intTwo);
      endSample = math.min(allSamples.length, startSample + maxFallback);
      startSample = math.max(0, endSample - maxFallback);
      signalStartSec = buffer.baseOffsetSeconds + startSample / sr;
      signalEndSec = buffer.baseOffsetSeconds + endSample / sr;
    }

    return _buildProcessedSegment(
      buffer: buffer,
      config: config,
      carrierHz: carrierHz,
      startSample: startSample,
      endSample: endSample,
      signalStartSec: signalStartSec,
      signalEndSec: signalEndSec,
      precomputedEnvelope:
          SignalDecimator.slice(fullEnvelope, startSample, endSample),
    );
  }

  static ({double minHz, double maxHz}) _effectiveCarrierRange(
    AnalysisConfig config,
  ) {
    double minHz = config.minCarrierHz;
    double maxHz = config.maxCarrierHz;
    final double? hp = config.highPassCutoffHz;
    if (hp != null && hp > 0.0) {
      minHz = math.max(minHz, hp);
    }
    final double? lp = config.lowPassCutoffHz;
    if (lp != null && lp > 0.0) {
      maxHz = math.min(maxHz, lp);
    }
    if (maxHz <= minHz + SignalConstants.manualCarrierMinSpanHz) {
      return (minHz: config.minCarrierHz, maxHz: config.maxCarrierHz);
    }
    return (minHz: minHz, maxHz: maxHz);
  }

  static ProcessedSignal _buildProcessedSegment({
    required AudioBuffer buffer,
    required AnalysisConfig config,
    required double carrierHz,
    required int startSample,
    required int endSample,
    required double signalStartSec,
    required double signalEndSec,
    Float64List? precomputedEnvelope,
  }) {
    final int sr = buffer.sampleRateHz;
    final Float64List segment =
        SignalDecimator.slice(buffer.samples, startSample, endSample);
    final double windowStartSec = buffer.baseOffsetSeconds + startSample / sr;
    final double windowEndSec = buffer.baseOffsetSeconds + endSample / sr;
    final Float64List envelope = (precomputedEnvelope != null &&
            precomputedEnvelope.length == segment.length)
        ? precomputedEnvelope
        : SignalDecimator.extractSmoothedEnvelope(
            samples: segment,
            sampleRateHz: sr,
            carrierHz: carrierHz,
            bandpassHalfWidthHz: config.bandpassHalfWidthHz,
          );

    final ({double highThreshold, double lowThreshold, double robustHigh})
        thresholds = PulseExtractor.computeEnvelopeThresholds(
      envelope: envelope,
      thresholdRatio: config.thresholdRatio,
    );
    final Float64List isolated = _isolateTone(
      segment,
      sr,
      carrierHz,
      envelope,
      math.max(MathConstants.normEpsilon, thresholds.robustHigh),
    );
    double envelopePeak = 0.0;
    for (int i = 0; i < envelope.length; i++) {
      if (envelope[i] > envelopePeak) {
        envelopePeak = envelope[i];
      }
    }

    final DecimatedMinMax rawDec = SignalDecimator.decimateMinMax(
      samples: segment, sampleRateHz: sr, startOffsetSec: windowStartSec,
      maxBuckets: SignalConstants.maxWaveformDisplayPoints,
    );
    final DecimatedLine envDec = SignalDecimator.decimateMaxEnvelope(
      samples: envelope, sampleRateHz: sr, startOffsetSec: windowStartSec,
      maxPoints: SignalConstants.maxEnvelopeDisplayPoints,
    );
    final SpectrogramGrid spec = SpectrogramBuilder.compute(
      segment: segment, sampleRateHz: sr, startOffsetSec: windowStartSec,
      carrierFreqHz: carrierHz,
    );
    return ProcessedSignal(
      carrierFrequencyHz: carrierHz, surroundingSegment: segment,
      smoothedEnvelope: envelope, isolatedSamples: isolated,
      windowStartSec: windowStartSec, windowEndSec: windowEndSec,
      signalStartSec: signalStartSec, signalEndSec: signalEndSec,
      plotData: WaveformPlotData(
        windowStartSec: windowStartSec, windowEndSec: windowEndSec,
        signalStartSec: signalStartSec, signalEndSec: signalEndSec,
        waveformTimesSec: rawDec.timesSec, waveformMinValues: rawDec.minValues,
        waveformMaxValues: rawDec.maxValues, envelopeTimesSec: envDec.timesSec,
        envelopeValues: envDec.values, envelopeThreshold: thresholds.highThreshold,
        envelopePeak: envelopePeak, spectrogramTimesSec: spec.timesSec,
        spectrogramFreqsHz: spec.freqsHz, spectrogramDbMatrix: spec.dbMatrix,
        spectrogramDisplayMaxHz: spec.displayMaxHz,
      ),
    );
  }

  static Float64List _isolateTone(
    Float64List segment,
    int sampleRateHz,
    double carrierHz,
    Float64List envelope,
    double envRef,
  ) {
    final Float64List filtered = ButterworthFilter.bandpassFiltfilt(
      signal: segment,
      sampleRateHz: sampleRateHz,
      lowCutHz: carrierHz - SignalConstants.isolatedBandpassHalfWidthHz,
      highCutHz: carrierHz + SignalConstants.isolatedBandpassHalfWidthHz,
    );
    final Float64List gated = Float64List(filtered.length);
    for (int i = 0; i < filtered.length; i++) {
      final double normEnv =
          (envelope[i] / envRef).clamp(0.0, MathConstants.doubleOne);
      gated[i] = filtered[i] *
          (SignalConstants.isolatedGateFloor +
              SignalConstants.isolatedGateSpan * normEnv);
    }
    return SignalDecimator.normalizePeak(
      gated,
      SignalConstants.isolatedAudioPeakGain,
    );
  }
}
