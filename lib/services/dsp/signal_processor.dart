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
import 'fft_engine.dart';
import 'hilbert_envelope.dart';
import 'morse_region_detector.dart';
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

  /// Detected or manually specified carrier frequency in Hertz.
  final double carrierFrequencyHz;

  /// Raw audio samples spanning the surrounding display window.
  final Float64List surroundingSegment;

  /// Smoothed Hilbert bandpass envelope aligned with [surroundingSegment].
  final Float64List smoothedEnvelope;

  /// Wide-bandpass isolated Morse audio samples normalized for playback.
  final Float64List isolatedSamples;

  /// Track timestamp at the start of the surrounding window in seconds.
  final double windowStartSec;

  /// Track timestamp at the end of the surrounding window in seconds.
  final double windowEndSec;

  /// Track timestamp where the detected Morse burst starts in seconds.
  final double signalStartSec;

  /// Track timestamp where the detected Morse burst ends in seconds.
  final double signalEndSec;

  /// Decimated waveform, envelope, and spectrogram payload for rendering.
  final WaveformPlotData plotData;
}

/// Core signal processor implementing carrier detection, surrounding window
/// localization, bandpass envelope extraction, and visualization decimation.
abstract final class SignalProcessor {
  /// Detects the dominant single-tone carrier frequency in [[minHz], [maxHz]],
  /// optionally skipping frequencies in [excludedFreqRanges] or ranking by
  /// narrowband spectral purity when [preferNarrowbandPure] is enabled.
  static double detectCarrierFrequency({
    required Float64List samples,
    required int sampleRateHz,
    double minHz = SignalConstants.defaultMinCarrierHz,
    double maxHz = SignalConstants.defaultMaxCarrierHz,
    List<FreqExclusionRange> excludedFreqRanges = const <FreqExclusionRange>[],
    bool preferNarrowbandPure = false,
  }) {
    if (samples.length < SignalConstants.minAnalysisSamples) {
      throw const FormatException(UiStrings.errorAudioTooShort);
    }

    final int fftSize;
    final Float64List magnitudes;
    if (samples.length <= SignalConstants.carrierFftMaxSize) {
      fftSize = FftEngine.nextPowerOfTwo(samples.length);
      magnitudes = FftEngine.realMagnitudeSpectrum(samples, fftSize);
    } else {
      fftSize = SignalConstants.carrierFftMaxSize;
      final int binCount =
          (fftSize ~/ MathConstants.intTwo) + MathConstants.intOne;
      magnitudes = Float64List(binCount);
      final Float64List hann = FftEngine.hannWindow(fftSize);
      final Float64List realBuf = Float64List(fftSize);
      final Float64List imagBuf = Float64List(fftSize);
      final int maxStart = samples.length - fftSize;
      const int segCount = SignalConstants.carrierWelchMaxSegments;
      for (int seg = 0; seg < segCount; seg++) {
        final int offset = segCount > MathConstants.intOne
            ? (seg * maxStart) ~/ (segCount - MathConstants.intOne)
            : 0;
        for (int i = 0; i < fftSize; i++) {
          realBuf[i] = samples[offset + i] * hann[i];
          imagBuf[i] = 0.0;
        }
        FftEngine.transformInPlace(realBuf, imagBuf);
        for (int bin = 0; bin < binCount; bin++) {
          final double re = realBuf[bin];
          final double im = imagBuf[bin];
          magnitudes[bin] += math.sqrt(re * re + im * im);
        }
      }
      const double invSegs = MathConstants.doubleOne / segCount;
      for (int bin = 0; bin < binCount; bin++) {
        magnitudes[bin] *= invSegs;
      }
    }
    final double freqStep = sampleRateHz / fftSize;

    final int minBin = math.max(
      MathConstants.intOne,
      (minHz / freqStep).ceil(),
    );
    final int maxBin = math.min(
      magnitudes.length - MathConstants.intOne,
      (maxHz / freqStep).floor(),
    );

    if (minBin >= maxBin) {
      return minHz;
    }

    int peakBin = MathConstants.intMinusOne;
    double peakScore = MathConstants.doubleMinusOne;
    if (preferNarrowbandPure) {
      final List<double> flankScratch = <double>[];
      for (int bin = minBin; bin <= maxBin; bin++) {
        final double freqHz = bin * freqStep;
        if (_isExcludedFreq(freqHz, excludedFreqRanges)) {
          continue;
        }
        flankScratch.clear();
        final int leftOuter =
            math.max(MathConstants.intOne, bin - SignalConstants.manualCarrierFlankOuterBins);
        final int leftInner = bin - SignalConstants.manualCarrierFlankExcludeBins;
        final int rightInner = bin + SignalConstants.manualCarrierFlankExcludeBins;
        final int rightOuter = math.min(
          magnitudes.length - MathConstants.intOne,
          bin + SignalConstants.manualCarrierFlankOuterBins,
        );
        for (int k = leftOuter; k < leftInner; k++) {
          flankScratch.add(magnitudes[k]);
        }
        for (int k = rightInner + MathConstants.intOne; k <= rightOuter; k++) {
          flankScratch.add(magnitudes[k]);
        }
        double flankMed = MathConstants.normEpsilon;
        if (flankScratch.isNotEmpty) {
          flankScratch.sort();
          flankMed = flankScratch[flankScratch.length ~/ MathConstants.intTwo] +
              MathConstants.normEpsilon;
        }
        final double prom = magnitudes[bin] / flankMed;
        double subRatio = 0.0;
        final int subBin = bin ~/ MathConstants.intTwo;
        if (subBin >= MathConstants.intTwo &&
            subBin + MathConstants.intOne < magnitudes.length) {
          final double subPeak = math.max(
            magnitudes[subBin],
            math.max(
              magnitudes[subBin - MathConstants.intOne],
              magnitudes[subBin + MathConstants.intOne],
            ),
          );
          final int subL = math.max(
            0,
            subBin - SignalConstants.blockSubharmonicFlankOffsetBins,
          );
          final int subR = math.min(
            magnitudes.length - MathConstants.intOne,
            subBin + SignalConstants.blockSubharmonicFlankOffsetBins,
          );
          final double subFlank = (magnitudes[subL] + magnitudes[subR]) *
                  MathConstants.doubleHalf +
              MathConstants.normEpsilon;
          if (subPeak / subFlank >=
              SignalConstants.blockSubharmonicMinProminence) {
            subRatio = subPeak / (magnitudes[bin] + MathConstants.normEpsilon);
          }
        }
        final double score = prom /
            (MathConstants.doubleOne +
                SignalConstants.manualCarrierHarmonicPenaltyWeight * subRatio);
        if (score > peakScore) {
          peakScore = score;
          peakBin = bin;
        }
      }
    } else {
      for (int bin = minBin; bin <= maxBin; bin++) {
        final double freqHz = bin * freqStep;
        if (_isExcludedFreq(freqHz, excludedFreqRanges)) {
          continue;
        }
        if (magnitudes[bin] > peakScore) {
          peakScore = magnitudes[bin];
          peakBin = bin;
        }
      }
    }

    if (peakBin < 0) {
      peakBin = minBin;
      double fallbackMax = magnitudes[minBin];
      for (int bin = minBin + MathConstants.intOne; bin <= maxBin; bin++) {
        if (magnitudes[bin] > fallbackMax) {
          fallbackMax = magnitudes[bin];
          peakBin = bin;
        }
      }
    }

    double fractionalBin = peakBin.toDouble();
    if (peakBin > minBin && peakBin < maxBin) {
      final double left = magnitudes[peakBin - MathConstants.intOne];
      final double center = magnitudes[peakBin];
      final double right = magnitudes[peakBin + MathConstants.intOne];
      final double denom =
          left - MathConstants.doubleTwo * center + right;
      if (denom.abs() > MathConstants.normEpsilon) {
        final double delta = (MathConstants.doubleHalf * (left - right) / denom)
            .clamp(-MathConstants.doubleHalf, MathConstants.doubleHalf);
        fractionalBin = peakBin + delta;
      }
    }

    return fractionalBin * freqStep;
  }

  /// Processes a single candidate block spanning [[coreStartSample], [coreEndSample]]
  /// by locking carrier refinement near [hintCarrierHz] (when provided) and
  /// refining exact signal boundaries via flank-subtracted Hilbert envelope.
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

    final ({double minHz, double maxHz}) effectiveRange =
        _effectiveCarrierRange(config);
    final double searchMinHz = hintCarrierHz != null
        ? math.max(
            effectiveRange.minHz,
            hintCarrierHz - SignalConstants.carrierRefineHalfWidthHz,
          )
        : effectiveRange.minHz;
    final double searchMaxHz = hintCarrierHz != null
        ? math.min(
            effectiveRange.maxHz,
            hintCarrierHz + SignalConstants.carrierRefineHalfWidthHz,
          )
        : effectiveRange.maxHz;

    final Float64List coreSlice = _slice(allSamples, safeStart, safeEnd);
    final double carrierHz = config.carrierFreqOverrideHz ??
        detectCarrierFrequency(
          samples: coreSlice,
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
    final Float64List scanSlice = _slice(allSamples, scanStart, scanEnd);

    final Float64List scanEnvelope = _extractSmoothedEnvelope(
      samples: scanSlice,
      sampleRateHz: sampleRateHz,
      carrierHz: carrierHz,
      bandpassHalfWidthHz: config.bandpassHalfWidthHz,
    );
    final _SampleSpan localSpan = _locateActiveSpan(
      envelope: scanEnvelope,
      sampleRateHz: sampleRateHz,
      thresholdRatio: config.thresholdRatio,
      minPulseMs: config.minPulseMs,
      anchorStartSample: safeStart - scanStart,
      anchorEndSample: safeEnd - scanStart,
    );

    final int refinedStart = scanStart + localSpan.startSample;
    final int refinedEnd = scanStart + localSpan.endSample;
    final int marginSamples =
        (config.contextMarginSec * sampleRateHz).round();
    int windowStartSample = math.max(0, refinedStart - marginSamples);
    int windowEndSample = math.min(
      allSamples.length,
      refinedEnd + marginSamples,
    );
    if (windowEndSample - windowStartSample <
        SignalConstants.minAnalysisSamples) {
      windowStartSample = safeStart;
      windowEndSample = safeEnd;
    }

    Float64List? precomputedEnvelope;
    if (windowStartSample >= scanStart && windowEndSample <= scanEnd) {
      precomputedEnvelope = _slice(
        scanEnvelope,
        windowStartSample - scanStart,
        windowEndSample - scanStart,
      );
    }

    return _buildProcessedSegment(
      buffer: buffer,
      config: config,
      carrierHz: carrierHz,
      startSample: windowStartSample,
      endSample: windowEndSample,
      signalStartSec:
          buffer.baseOffsetSeconds + refinedStart / sampleRateHz,
      signalEndSec: buffer.baseOffsetSeconds + refinedEnd / sampleRateHz,
      precomputedEnvelope: precomputedEnvelope,
    );
  }

  /// Processes [buffer] according to [config] and produces the surrounding
  /// waveform, smoothed bandpass envelope, spectrogram, and isolated audio.
  static ProcessedSignal process({
    required AudioBuffer buffer,
    required AnalysisConfig config,
  }) {
    final Float64List allSamples = buffer.samples;
    final int sampleRateHz = buffer.sampleRateHz;
    if (allSamples.length < SignalConstants.minAnalysisSamples) {
      throw const FormatException(UiStrings.errorAudioTooShort);
    }

    int startSample = 0;
    int endSample = allSamples.length;
    double carrierHz;
    double signalStartSec;
    double signalEndSec;
    Float64List? fullEnvelope;

    final ({double minHz, double maxHz}) effectiveRange =
        _effectiveCarrierRange(config);
    if (!config.autoDetectWindow &&
        (config.windowStartSec != null || config.windowEndSec != null)) {
      final double reqStart = config.windowStartSec ?? 0.0;
      final double reqEnd = config.windowEndSec ?? buffer.durationSeconds;
      if (reqEnd <= reqStart) {
        throw const FormatException(UiStrings.errorInvalidWindowBounds);
      }
      startSample = math.max(0, (reqStart * sampleRateHz).floor());
      endSample = math.min(allSamples.length, (reqEnd * sampleRateHz).ceil());
      if (endSample - startSample < SignalConstants.minAnalysisSamples) {
        throw const FormatException(UiStrings.errorAudioTooShort);
      }
      final Float64List manualSlice = _slice(allSamples, startSample, endSample);
      carrierHz = config.carrierFreqOverrideHz ??
          detectCarrierFrequency(
            samples: manualSlice,
            sampleRateHz: sampleRateHz,
            minHz: effectiveRange.minHz,
            maxHz: effectiveRange.maxHz,
            preferNarrowbandPure: config.enableHarmonicRejection,
          );
      signalStartSec = buffer.baseOffsetSeconds + startSample / sampleRateHz;
      signalEndSec = buffer.baseOffsetSeconds + endSample / sampleRateHz;
    } else {
      carrierHz = config.carrierFreqOverrideHz ??
          detectCarrierFrequency(
            samples: allSamples,
            sampleRateHz: sampleRateHz,
            minHz: effectiveRange.minHz,
            maxHz: effectiveRange.maxHz,
          );

      fullEnvelope = _extractSmoothedEnvelope(
        samples: allSamples,
        sampleRateHz: sampleRateHz,
        carrierHz: carrierHz,
        bandpassHalfWidthHz: config.bandpassHalfWidthHz,
      );
      final _SampleSpan activeSpan = _locateActiveSpan(
        envelope: fullEnvelope,
        sampleRateHz: sampleRateHz,
        thresholdRatio: config.thresholdRatio,
        minPulseMs: config.minPulseMs,
      );

      signalStartSec =
          buffer.baseOffsetSeconds + activeSpan.startSample / sampleRateHz;
      signalEndSec =
          buffer.baseOffsetSeconds + activeSpan.endSample / sampleRateHz;

      final int marginSamples =
          (config.contextMarginSec * sampleRateHz).round();
      startSample = math.max(0, activeSpan.startSample - marginSamples);
      endSample = math.min(
        allSamples.length,
        activeSpan.endSample + marginSamples,
      );
      if (endSample - startSample < SignalConstants.minAnalysisSamples) {
        startSample = 0;
        endSample = allSamples.length;
      }

      final int maxFallbackSamples =
          (SignalConstants.fallbackMaxWindowSec * sampleRateHz).round();
      if (endSample - startSample > maxFallbackSamples &&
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
        final int halfWin = maxFallbackSamples ~/ MathConstants.intTwo;
        startSample = math.max(0, peakIdx - halfWin);
        endSample = math.min(allSamples.length, startSample + maxFallbackSamples);
        startSample = math.max(0, endSample - maxFallbackSamples);
        signalStartSec = buffer.baseOffsetSeconds + startSample / sampleRateHz;
        signalEndSec = buffer.baseOffsetSeconds + endSample / sampleRateHz;
      }
    }

    return _buildProcessedSegment(
      buffer: buffer,
      config: config,
      carrierHz: carrierHz,
      startSample: startSample,
      endSample: endSample,
      signalStartSec: signalStartSec,
      signalEndSec: signalEndSec,
      precomputedEnvelope: fullEnvelope != null
          ? _slice(fullEnvelope, startSample, endSample)
          : null,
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

  static bool _isExcludedFreq(
    double freqHz,
    List<FreqExclusionRange> excludedFreqRanges,
  ) {
    for (final FreqExclusionRange range in excludedFreqRanges) {
      if (range.contains(freqHz)) {
        return true;
      }
    }
    return false;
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
    final Float64List allSamples = buffer.samples;
    final int sampleRateHz = buffer.sampleRateHz;
    final Float64List segment = _slice(allSamples, startSample, endSample);
    final double windowStartSec =
        buffer.baseOffsetSeconds + startSample / sampleRateHz;
    final double windowEndSec =
        buffer.baseOffsetSeconds + endSample / sampleRateHz;

    final Float64List smoothedEnvelope = (precomputedEnvelope != null &&
            precomputedEnvelope.length == segment.length)
        ? precomputedEnvelope
        : _extractSmoothedEnvelope(
            samples: segment,
            sampleRateHz: sampleRateHz,
            carrierHz: carrierHz,
            bandpassHalfWidthHz: config.bandpassHalfWidthHz,
          );

    final ({double highThreshold, double lowThreshold, double robustHigh})
        thresholds = PulseExtractor.computeEnvelopeThresholds(
      envelope: smoothedEnvelope,
      thresholdRatio: config.thresholdRatio,
    );
    final double envelopeThreshold = thresholds.highThreshold;
    final double envRef = math.max(
      MathConstants.normEpsilon,
      thresholds.robustHigh,
    );

    final Float64List isolatedRaw = ButterworthFilter.bandpassFiltfilt(
      signal: segment,
      sampleRateHz: sampleRateHz,
      lowCutHz: carrierHz - SignalConstants.isolatedBandpassHalfWidthHz,
      highCutHz: carrierHz + SignalConstants.isolatedBandpassHalfWidthHz,
    );
    final Float64List gatedIsolated = Float64List(isolatedRaw.length);
    for (int i = 0; i < isolatedRaw.length; i++) {
      final double normEnv =
          (smoothedEnvelope[i] / envRef).clamp(0.0, MathConstants.doubleOne);
      final double gate = SignalConstants.isolatedGateFloor +
          SignalConstants.isolatedGateSpan * normEnv;
      gatedIsolated[i] = isolatedRaw[i] * gate;
    }
    final Float64List isolatedSamples = _normalizePeak(
      gatedIsolated,
      SignalConstants.isolatedAudioPeakGain,
    );

    double envelopePeak = 0.0;
    for (int i = 0; i < smoothedEnvelope.length; i++) {
      if (smoothedEnvelope[i] > envelopePeak) {
        envelopePeak = smoothedEnvelope[i];
      }
    }

    final _DecimatedMinMax rawDecimated = _decimateMinMax(
      samples: segment,
      sampleRateHz: sampleRateHz,
      startOffsetSec: windowStartSec,
      maxBuckets: SignalConstants.maxWaveformDisplayPoints,
    );
    final _DecimatedLine envDecimated = _decimateMaxEnvelope(
      samples: smoothedEnvelope,
      sampleRateHz: sampleRateHz,
      startOffsetSec: windowStartSec,
      maxPoints: SignalConstants.maxEnvelopeDisplayPoints,
    );

    final SpectrogramGrid spectrogram = SpectrogramBuilder.compute(
      segment: segment,
      sampleRateHz: sampleRateHz,
      startOffsetSec: windowStartSec,
      carrierFreqHz: carrierHz,
    );

    final WaveformPlotData plotData = WaveformPlotData(
      windowStartSec: windowStartSec,
      windowEndSec: windowEndSec,
      signalStartSec: signalStartSec,
      signalEndSec: signalEndSec,
      waveformTimesSec: rawDecimated.timesSec,
      waveformMinValues: rawDecimated.minValues,
      waveformMaxValues: rawDecimated.maxValues,
      envelopeTimesSec: envDecimated.timesSec,
      envelopeValues: envDecimated.values,
      envelopeThreshold: envelopeThreshold,
      envelopePeak: envelopePeak,
      spectrogramTimesSec: spectrogram.timesSec,
      spectrogramFreqsHz: spectrogram.freqsHz,
      spectrogramDbMatrix: spectrogram.dbMatrix,
      spectrogramDisplayMaxHz: spectrogram.displayMaxHz,
    );

    return ProcessedSignal(
      carrierFrequencyHz: carrierHz,
      surroundingSegment: segment,
      smoothedEnvelope: smoothedEnvelope,
      isolatedSamples: isolatedSamples,
      windowStartSec: windowStartSec,
      windowEndSec: windowEndSec,
      signalStartSec: signalStartSec,
      signalEndSec: signalEndSec,
      plotData: plotData,
    );
  }

  static Float64List _extractSmoothedEnvelope({
    required Float64List samples,
    required int sampleRateHz,
    required double carrierHz,
    double bandpassHalfWidthHz = SignalConstants.defaultBandpassHalfWidthHz,
  }) {
    final Float64List narrowFiltered = ButterworthFilter.bandpassFiltfilt(
      signal: samples,
      sampleRateHz: sampleRateHz,
      lowCutHz: carrierHz - bandpassHalfWidthHz,
      highCutHz: carrierHz + bandpassHalfWidthHz,
    );
    final int smoothSamples = math.max(
      MathConstants.intOne,
      (SignalConstants.envelopeSmoothWindowSec * sampleRateHz).round(),
    );
    final Float64List onEnv = HilbertEnvelope.computeQuadratureEnvelope(
      signal: narrowFiltered,
      sampleRateHz: sampleRateHz,
      centerFreqHz: carrierHz,
      smoothSamples: smoothSamples,
    );

    final double nyquistHz = sampleRateHz / MathConstants.doubleTwo;
    final double lowFlankLow = carrierHz - SignalConstants.flankOuterOffsetHz;
    final double lowFlankHigh = carrierHz - SignalConstants.flankInnerOffsetHz;
    final double highFlankLow = carrierHz + SignalConstants.flankInnerOffsetHz;
    final double highFlankHigh = carrierHz + SignalConstants.flankOuterOffsetHz;

    final bool hasLowFlank =
        lowFlankLow >= SignalConstants.nyquistSafetyMarginHz;
    final bool hasHighFlank =
        highFlankHigh <= nyquistHz - SignalConstants.nyquistSafetyMarginHz;

    if (!hasLowFlank && !hasHighFlank) {
      return onEnv;
    }

    final int flankSmoothSamples = math.max(
      MathConstants.intOne,
      (SignalConstants.flankSmoothWindowSec * sampleRateHz).round(),
    );

    Float64List? lowEnv;
    if (hasLowFlank) {
      final Float64List lowFiltered = ButterworthFilter.bandpassFiltfilt(
        signal: samples,
        sampleRateHz: sampleRateHz,
        lowCutHz: lowFlankLow,
        highCutHz: lowFlankHigh,
      );
      lowEnv = HilbertEnvelope.computeQuadratureEnvelope(
        signal: lowFiltered,
        sampleRateHz: sampleRateHz,
        centerFreqHz: (lowFlankLow + lowFlankHigh) * MathConstants.doubleHalf,
        smoothSamples: flankSmoothSamples,
      );
    }

    Float64List? highEnv;
    if (hasHighFlank) {
      final Float64List highFiltered = ButterworthFilter.bandpassFiltfilt(
        signal: samples,
        sampleRateHz: sampleRateHz,
        lowCutHz: highFlankLow,
        highCutHz: highFlankHigh,
      );
      highEnv = HilbertEnvelope.computeQuadratureEnvelope(
        signal: highFiltered,
        sampleRateHz: sampleRateHz,
        centerFreqHz: (highFlankLow + highFlankHigh) * MathConstants.doubleHalf,
        smoothSamples: flankSmoothSamples,
      );
    }

    final Float64List cleaned = Float64List(onEnv.length);
    for (int i = 0; i < onEnv.length; i++) {
      final double flank;
      if (lowEnv != null && highEnv != null) {
        flank = math.min(lowEnv[i], highEnv[i]);
      } else if (lowEnv != null) {
        flank = lowEnv[i];
      } else {
        flank = highEnv![i];
      }
      cleaned[i] = math.max(
        0.0,
        onEnv[i] - SignalConstants.flankSubtractionGain * flank,
      );
    }
    return cleaned;
  }

  static _SampleSpan _locateActiveSpan({
    required Float64List envelope,
    required int sampleRateHz,
    required double thresholdRatio,
    required double minPulseMs,
    int? anchorStartSample,
    int? anchorEndSample,
  }) {
    if (envelope.isEmpty) {
      return const _SampleSpan(startSample: 0, endSample: 0);
    }

    final int scanStart = anchorStartSample != null
        ? math.max(0, math.min(anchorStartSample, envelope.length))
        : 0;
    final int scanEnd = anchorEndSample != null
        ? math.max(scanStart, math.min(anchorEndSample, envelope.length))
        : envelope.length;
    final Float64List refEnvelope =
        (scanEnd - scanStart >= SignalConstants.minAnalysisSamples)
            ? Float64List.sublistView(envelope, scanStart, scanEnd)
            : envelope;

    final ({double highThreshold, double lowThreshold, double robustHigh})
        thresholds = PulseExtractor.computeEnvelopeThresholds(
      envelope: refEnvelope,
      thresholdRatio: math.min(
        thresholdRatio,
        SignalConstants.autoRegionActiveRatio,
      ),
    );
    if (thresholds.robustHigh <= MathConstants.normEpsilon) {
      return _SampleSpan(startSample: scanStart, endSample: scanEnd);
    }

    final double threshold = thresholds.highThreshold;
    final int minRunSamples = math.max(
      SignalConstants.autoRegionMinSamples,
      ((minPulseMs / MathConstants.millisecondsPerSecond) * sampleRateHz)
          .round(),
    );

    int firstActive = MathConstants.intMinusOne;
    int lastActive = MathConstants.intMinusOne;
    int runStart = MathConstants.intMinusOne;

    for (int i = scanStart; i < scanEnd; i++) {
      final bool isActive = envelope[i] > threshold;
      if (isActive && runStart < 0) {
        runStart = i;
      } else if (!isActive && runStart >= 0) {
        final int runLen = i - runStart;
        if (runLen >= minRunSamples) {
          if (firstActive < 0) {
            firstActive = runStart;
          }
          lastActive = i;
        }
        runStart = MathConstants.intMinusOne;
      }
    }
    if (runStart >= 0 && scanEnd - runStart >= minRunSamples) {
      if (firstActive < 0) {
        firstActive = runStart;
      }
      lastActive = scanEnd;
    }

    if (firstActive < 0 || lastActive <= firstActive) {
      return _SampleSpan(startSample: scanStart, endSample: scanEnd);
    }
    return _SampleSpan(startSample: firstActive, endSample: lastActive);
  }

  static Float64List _slice(Float64List source, int start, int end) {
    final int len = math.max(0, end - start);
    final Float64List out = Float64List(len);
    for (int i = 0; i < len; i++) {
      out[i] = source[start + i];
    }
    return out;
  }

  static Float64List _normalizePeak(Float64List source, double targetGain) {
    double maxAbs = 0.0;
    for (int i = 0; i < source.length; i++) {
      final double absVal = source[i].abs();
      if (absVal > maxAbs) {
        maxAbs = absVal;
      }
    }
    final double scale = targetGain / (maxAbs + MathConstants.normEpsilon);
    final Float64List out = Float64List(source.length);
    for (int i = 0; i < source.length; i++) {
      out[i] = source[i] * scale;
    }
    return out;
  }

  static _DecimatedMinMax _decimateMinMax({
    required Float64List samples,
    required int sampleRateHz,
    required double startOffsetSec,
    required int maxBuckets,
  }) {
    final int n = samples.length;
    final int buckets = math.min(n, maxBuckets);
    final Float64List times = Float64List(buckets);
    final Float64List mins = Float64List(buckets);
    final Float64List maxs = Float64List(buckets);

    for (int b = 0; b < buckets; b++) {
      final int startIdx = (b * n) ~/ buckets;
      final int endIdx = math.max(
        startIdx + MathConstants.intOne,
        ((b + MathConstants.intOne) * n) ~/ buckets,
      );
      double minVal = samples[startIdx];
      double maxVal = samples[startIdx];
      for (int i = startIdx + MathConstants.intOne; i < endIdx && i < n; i++) {
        final double val = samples[i];
        if (val < minVal) {
          minVal = val;
        }
        if (val > maxVal) {
          maxVal = val;
        }
      }
      final double midSample =
          (startIdx + endIdx) * MathConstants.doubleHalf;
      times[b] = startOffsetSec + midSample / sampleRateHz;
      mins[b] = minVal;
      maxs[b] = maxVal;
    }

    return _DecimatedMinMax(timesSec: times, minValues: mins, maxValues: maxs);
  }

  static _DecimatedLine _decimateMaxEnvelope({
    required Float64List samples,
    required int sampleRateHz,
    required double startOffsetSec,
    required int maxPoints,
  }) {
    final int n = samples.length;
    final int count = math.min(n, maxPoints);
    final Float64List times = Float64List(count);
    final Float64List values = Float64List(count);

    for (int b = 0; b < count; b++) {
      final int startIdx = (b * n) ~/ count;
      final int endIdx = math.max(
        startIdx + MathConstants.intOne,
        ((b + MathConstants.intOne) * n) ~/ count,
      );
      double maxVal = samples[startIdx];
      for (int i = startIdx + MathConstants.intOne; i < endIdx && i < n; i++) {
        if (samples[i] > maxVal) {
          maxVal = samples[i];
        }
      }
      final double midSample =
          (startIdx + endIdx) * MathConstants.doubleHalf;
      times[b] = startOffsetSec + midSample / sampleRateHz;
      values[b] = maxVal;
    }

    return _DecimatedLine(timesSec: times, values: values);
  }
}

class _SampleSpan {
  const _SampleSpan({required this.startSample, required this.endSample});
  final int startSample;
  final int endSample;
}

class _DecimatedMinMax {
  const _DecimatedMinMax({
    required this.timesSec,
    required this.minValues,
    required this.maxValues,
  });
  final Float64List timesSec;
  final Float64List minValues;
  final Float64List maxValues;
}

class _DecimatedLine {
  const _DecimatedLine({required this.timesSec, required this.values});
  final Float64List timesSec;
  final Float64List values;
}
