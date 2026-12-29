/// Digital signal processing and Morse pulse classification constants.
abstract final class SignalConstants {
  /// Carrier frequency search range in Hz (matching extract_morse.py).
  static const double defaultMinCarrierHz = 300.0;
  static const double defaultMaxCarrierHz = 4000.0;
  static const double minAllowedCarrierHz = 100.0;
  static const double maxAllowedCarrierHz = 8000.0;

  /// Butterworth bandpass filter design constants.
  static const int butterworthOrder = 4;
  static const int biquadSectionCount = 2;
  static const double narrowBandpassHalfWidthHz = 30.0;
  static const double defaultBandpassHalfWidthHz = 30.0;
  static const double minBandpassHalfWidthHz = 12.0;
  static const double maxBandpassHalfWidthHz = 100.0;
  static const double minPreFilterCutoffHz = 50.0;
  static const double butterworthHighLowGainDivisor = 4.0;
  static const double wideBandpassHalfWidthHz = 180.0;
  static const double isolatedBandpassHalfWidthHz = 75.0;
  static const double nyquistSafetyMarginHz = 50.0;
  static const int filtfiltPadMultiplier = 3;
  static const int biquadCoefficientCount = 5;

  /// Envelope smoothing, flank subtraction, and isolated audio constants.
  static const double envelopeSmoothWindowSec = 0.004;
  static const double flankInnerOffsetHz = 70.0;
  static const double flankOuterOffsetHz = 140.0;
  static const double flankSmoothWindowSec = 0.012;
  static const double flankSubtractionGain = 1.15;
  static const double isolatedGateFloor = 0.12;
  static const double isolatedGateSpan = 0.88;
  static const double isolatedAudioPeakGain = 0.7;
  static const double carrierRefineHalfWidthHz = 25.0;

  /// Pulse detection defaults (matching extract_morse.py).
  static const double defaultThresholdRatio = 0.5;
  static const double minThresholdRatio = 0.1;
  static const double maxThresholdRatio = 0.9;
  static const double defaultMinPulseMs = 15.0;
  static const double defaultDashThresholdMs = 130.0;
  static const double defaultCharGapMs = 100.0;
  static const double defaultWordGapMs = 280.0;

  /// Robust percentile thresholding, Schmitt hysteresis, and dropout bridging.
  static const double robustActiveMinRatio = 0.15;
  static const double robustHighPercentile = 0.90;
  static const double robustNoiseFloorPercentile = 0.20;
  static const double robustMaxNoiseFloorRatio = 0.60;
  static const int robustMinActiveSampleCount = 4;
  static const int robustFloorSampleBudget = 2000;
  static const double hysteresisLowFactor = 0.78;
  static const double minGapBridgeMs = 10.0;

  /// Surrounding waveform context margin defaults in seconds.
  static const double defaultContextMarginSec = 0.5;
  static const double minContextMarginSec = 0.0;
  static const double maxContextMarginSec = 5.0;

  /// Spectrogram STFT parameters (matching extract_morse.py).
  static const int spectrogramWindowSize = 512;
  static const int spectrogramOverlap = 480;
  static const double spectrogramMinDb = -80.0;
  static const double spectrogramMaxDb = -20.0;
  static const double spectrogramDefaultMaxHz = 3000.0;
  static const double spectrogramCarrierHeadroomHz = 1000.0;
  static const double spectrogramHighCarrierTriggerHz = 2500.0;

  /// Display decimation budgets to keep canvas rendering smooth.
  static const int maxWaveformDisplayPoints = 1800;
  static const int maxEnvelopeDisplayPoints = 1800;
  static const int maxSpectrogramTimeBins = 360;
  static const int maxSpectrogramFreqBins = 160;

  /// Adaptive timing estimation parameters (ITU 1:3:7 Morse ratios).
  static const int adaptiveClusterMaxIterations = 24;
  static const double adaptiveConvergenceToleranceMs = 0.25;
  static const double adaptiveMinDashToDotRatio = 1.75;
  static const double adaptiveFallbackDashMultiplier = 2.0;
  static const double adaptiveCharGapDotMultiplier = 2.1;
  static const double adaptiveWordGapDotMultiplier = 5.0;
  static const double adaptiveCharGapClusterRatio = 1.8;
  static const double adaptiveWordGapClusterRatio = 2.2;
  static const double adaptiveWordOutlierDotMultiplier = 4.5;
  static const double adaptiveCharGapIntraMultiplier = 1.6;
  static const double adaptiveCharGapMinDotMultiplier = 0.65;
  static const double manualCarrierMinSpanHz = 20.0;
  static const int manualCarrierFlankExcludeBins = 2;
  static const int manualCarrierFlankOuterBins = 10;
  static const double manualCarrierHarmonicPenaltyWeight = 2.0;
  static const double parisWpmConstantMs = 1200.0;

  /// Minimum valid sample length for FFT and bandpass filtering.
  static const int minAnalysisSamples = 64;
  static const int minPowerOfTwo = 2;

  /// Auto-region peak search envelope noise floor ratio.
  static const double autoRegionActiveRatio = 0.45;
  static const int autoRegionMinSamples = 16;

  /// Butterworth normalized 4th-order analog prototype pole angles.
  static const double butterworthAngleStepMultiplier = 2.0;
  static const double butterworthAngleOffset = 1.0;

  /// Built-in demo Morse signal synthesis constants (for preview testing).
  static const int demoSampleRateHz = 22050;
  static const double demoCarrierHz = 1046.5;
  static const double demoBlock2CarrierHz = 740.0;
  static const double demoInterBlockGapSec = 2.2;
  static const double demoInterferingToneHz = 2350.0;
  static const double demoToneAmplitude = 0.78;
  static const double demoInterferingAmplitude = 0.14;
  static const double demoDotUnitSec = 0.065;
  static const double demoLeadingSilenceSec = 0.75;
  static const double demoTrailingSilenceSec = 0.75;
  static const double demoRampSec = 0.004;
  static const String demoMorsePattern = '... --- ... / .- .-.- -...';
  static const String demoBlock1MorsePattern =
      '- -. -..- / --.- - .... / - --- -.- -.-- --- / --... ...--';
  static const String demoBlock2MorsePattern =
      '.-... -... / --. -- / ..-.. .. ..- ---. ..';
  static const String demoSpaceToken = ' ';
  static const String demoWordSlashToken = '/';
  static const String demoPresetIdWabunIntl = 'synth_wabun_intl';
  static const String demoPresetIdIntl = 'synth_intl';
  static const String demoPresetIdWabun = 'synth_wabun';
  static const String demoPresetIdSos = 'synth_sos';

  /// Multi-block automatic 2D STFT constant-pitch region extraction parameters.
  static const double defaultBlockMinGapSec = 1.8;
  static const double minBlockMinGapSec = 0.5;
  static const double maxBlockMinGapSec = 10.0;
  static const int defaultBlockMinPulses = 2;
  static const int minBlockMinPulses = 1;
  static const int maxBlockMinPulses = 10;
  static const double blockFrameTargetSec = 0.045;
  static const int blockHopDivisor = 4;
  static const int blockMinFftSize = 256;
  static const int blockMaxFftSize = 2048;
  static const double blockMinTonalityRatio = 4.5;
  static const double blockMinLocalProminence = 3.5;
  static const int blockMinPulseFrames = 2;
  static const double blockMinPeakProminence = 5.5;
  static const double blockMinTrackScore = 6.5;
  static const int blockFlankExcludeHalfBins = 2;
  static const int blockFlankOuterHalfBins = 9;
  static const double blockMinBinGlobalAmpRatio = 0.008;
  static const double blockMinBinSelfAmpRatio = 0.0;
  static const double blockMinRelativeAmplitude = 0.12;
  static const double blockMaxSinglePulseSec = 2.5;
  static const double blockSustainedDominanceRatio = 0.80;
  static const double blockMinDutyCycle = 0.06;
  static const double blockMaxDutyCycle = 0.90;
  static const double blockNmsFreqToleranceHz = 95.0;
  static const double blockNmsHarmonicToleranceHz = 45.0;
  static const double blockNmsOverlapRatio = 0.45;
  static const double blockScorePulseWeight = 0.25;
  static const int blockScoreMaxPulseCap = 16;
  static const int blockKeyingMaxDropFrames = 1;
  static const double blockCarrierShiftHz = 120.0;
  static const double blockPitchShiftMinGapSec = 0.35;
  static const int blockMinActiveFrames = 3;
  static const double blockSteadyToneOccupancyRatio = 0.85;
  static const double blockSteadyToneMaxCv = 0.18;
  static const double blockSteadyToneMinTrackSec = 2.5;
  static const int blockSteadyToneMaskHalfBins = 2;
  static const int blockPeakExcludeHalfBins = 2;
  static const double blockScanPaddingSec = 0.25;
  static const int blockCarrierHistoryWindow = 8;

  /// Sub-bin pitch tracking, harmonic rejection, and keying contrast constants.
  static const double blockPitchJumpSplitHz = 6.0;
  static const double blockMaxFreqMadHz = 3.0;
  static const double blockMaxFreqP90Hz = 6.5;
  static const double blockPitchMadScaleHz = 1.5;
  static const double blockSubharmonicMinProminence = 2.5;
  static const double blockSubharmonicMaxAmpRatio = 0.35;
  static const double blockSubharmonicFreqToleranceRatio = 0.03;
  static const int blockSubharmonicDivisorTwo = 2;
  static const int blockSubharmonicDivisorThree = 3;
  static const int blockSubharmonicFlankOffsetBins = 3;
  static const double blockMaxOffToOnRatio = 0.62;
  static const double blockMinContrastFloor = 0.1;
  static const double blockPercentile90 = 0.90;
  static const int blockMaxUnresolvedGroupLen = 7;
  static const double blockMinValidCharRatio = 0.34;
  static const double blockAmpJumpMinGapSec = 0.45;
  static const double blockAmpJumpMaxRatio = 1.50;
  static const double blockMaxPulseDurationRatio = 7.0;
  static const double blockMaxDotCv = 0.34;
  static const int blockMinPulsesForRegularityCheck = 4;

  /// Per-pulse pitch and co-modulated subharmonic verification constants.
  static const int pulseVerifyMinSamples = 256;
  static const int pulseVerifyMaxFftSize = 4096;
  static const double pulseVerifyPitchToleranceHz = 6.5;
  static const double pulseVerifySearchHalfWidthHz = 35.0;
  static const double pulseVerifySubharmonicAmpRatio = 0.85;
  static const double pulseVerifySubharmonicMinProminence = 4.5;
  static const double pulseVerifySubharmonicFreqToleranceRatio = 0.015;
  static const double pulseVerifySubharmonicBoostRatio = 1.6;
  static const double pulseVerifyBandGuardRatio = 0.65;

  /// Performance bounding and high-sample-rate scan decimation constants.
  static const int maxDetectedBlocks = 24;
  static const int carrierFftMaxSize = 32768;
  static const int carrierWelchMaxSegments = 8;
  static const int phasorRenormMask = 4095;
  static const int scanTargetMaxSampleRateHz = 24000;
  static const int scanDecimateTargetRateHz = 14000;
  static const double fallbackMaxWindowSec = 15.0;
}
