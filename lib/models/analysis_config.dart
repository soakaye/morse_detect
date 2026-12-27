import '../constants/signal_constants.dart';

/// User-configurable signal processing and Morse timing parameters.
class AnalysisConfig {
  /// Creates an [AnalysisConfig] with sensible auto-detection defaults.
  const AnalysisConfig({
    this.autoDetectWindow = true,
    this.autoDetectTiming = true,
    this.contextMarginSec = SignalConstants.defaultContextMarginSec,
    this.windowStartSec,
    this.windowEndSec,
    this.carrierFreqOverrideHz,
    this.highPassCutoffHz,
    this.lowPassCutoffHz,
    this.bandpassHalfWidthHz = SignalConstants.defaultBandpassHalfWidthHz,
    this.enableHarmonicRejection = true,
    this.minCarrierHz = SignalConstants.defaultMinCarrierHz,
    this.maxCarrierHz = SignalConstants.defaultMaxCarrierHz,
    this.thresholdRatio = SignalConstants.defaultThresholdRatio,
    this.minPulseMs = SignalConstants.defaultMinPulseMs,
    this.dashThresholdMs = SignalConstants.defaultDashThresholdMs,
    this.charGapMs = SignalConstants.defaultCharGapMs,
    this.wordGapMs = SignalConstants.defaultWordGapMs,
    this.blockMinGapSec = SignalConstants.defaultBlockMinGapSec,
    this.blockMinPulses = SignalConstants.defaultBlockMinPulses,
  });

  /// Whether to automatically detect the active Morse signal window.
  final bool autoDetectWindow;

  /// Whether to adaptively infer dot/dash/gap timing thresholds.
  final bool autoDetectTiming;

  /// Leading and trailing surrounding waveform margin in seconds.
  final double contextMarginSec;

  /// Optional manual analysis window start offset in seconds.
  final double? windowStartSec;

  /// Optional manual analysis window end offset in seconds.
  final double? windowEndSec;

  /// Optional manual carrier frequency override in Hertz.
  final double? carrierFreqOverrideHz;

  /// Optional manual high-pass pre-filter cutoff frequency in Hertz.
  final double? highPassCutoffHz;

  /// Optional manual low-pass pre-filter cutoff frequency in Hertz.
  final double? lowPassCutoffHz;

  /// Half-bandwidth (±Hz) of the narrow bandpass filter used for detection.
  final double bandpassHalfWidthHz;

  /// Whether to reject harmonic overtones and unstable pitch tracks.
  final bool enableHarmonicRejection;

  /// Lower carrier frequency search bound in Hertz.
  final double minCarrierHz;

  /// Upper carrier frequency search bound in Hertz.
  final double maxCarrierHz;

  /// Fraction of peak bandpass envelope used as the ON/OFF threshold.
  final double thresholdRatio;

  /// Minimum pulse duration in milliseconds to ignore short noise glitches.
  final double minPulseMs;

  /// Manual dot/dash classification threshold in milliseconds.
  final double dashThresholdMs;

  /// Manual inter-character gap threshold in milliseconds.
  final double charGapMs;

  /// Manual inter-word gap threshold in milliseconds.
  final double wordGapMs;

  /// Minimum silence/non-CW gap in seconds used to split detected blocks.
  final double blockMinGapSec;

  /// Minimum classified pulse count required to keep an extracted block.
  final int blockMinPulses;

  /// Returns a copy with selectively replaced fields.
  AnalysisConfig copyWith({
    bool? autoDetectWindow,
    bool? autoDetectTiming,
    double? contextMarginSec,
    double? windowStartSec,
    bool clearWindowStart = false,
    double? windowEndSec,
    bool clearWindowEnd = false,
    double? carrierFreqOverrideHz,
    bool clearCarrierOverride = false,
    double? highPassCutoffHz,
    bool clearHighPassCutoff = false,
    double? lowPassCutoffHz,
    bool clearLowPassCutoff = false,
    double? bandpassHalfWidthHz,
    bool? enableHarmonicRejection,
    double? minCarrierHz,
    double? maxCarrierHz,
    double? thresholdRatio,
    double? minPulseMs,
    double? dashThresholdMs,
    double? charGapMs,
    double? wordGapMs,
    double? blockMinGapSec,
    int? blockMinPulses,
  }) {
    return AnalysisConfig(
      autoDetectWindow: autoDetectWindow ?? this.autoDetectWindow,
      autoDetectTiming: autoDetectTiming ?? this.autoDetectTiming,
      contextMarginSec: contextMarginSec ?? this.contextMarginSec,
      windowStartSec:
          clearWindowStart ? null : (windowStartSec ?? this.windowStartSec),
      windowEndSec: clearWindowEnd ? null : (windowEndSec ?? this.windowEndSec),
      carrierFreqOverrideHz: clearCarrierOverride
          ? null
          : (carrierFreqOverrideHz ?? this.carrierFreqOverrideHz),
      highPassCutoffHz: clearHighPassCutoff
          ? null
          : (highPassCutoffHz ?? this.highPassCutoffHz),
      lowPassCutoffHz:
          clearLowPassCutoff ? null : (lowPassCutoffHz ?? this.lowPassCutoffHz),
      bandpassHalfWidthHz: bandpassHalfWidthHz ?? this.bandpassHalfWidthHz,
      enableHarmonicRejection:
          enableHarmonicRejection ?? this.enableHarmonicRejection,
      minCarrierHz: minCarrierHz ?? this.minCarrierHz,
      maxCarrierHz: maxCarrierHz ?? this.maxCarrierHz,
      thresholdRatio: thresholdRatio ?? this.thresholdRatio,
      minPulseMs: minPulseMs ?? this.minPulseMs,
      dashThresholdMs: dashThresholdMs ?? this.dashThresholdMs,
      charGapMs: charGapMs ?? this.charGapMs,
      wordGapMs: wordGapMs ?? this.wordGapMs,
      blockMinGapSec: blockMinGapSec ?? this.blockMinGapSec,
      blockMinPulses: blockMinPulses ?? this.blockMinPulses,
    );
  }
}
