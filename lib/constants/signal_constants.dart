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
  static const double narrowBandpassHalfWidthHz = 65.0;
  static const double wideBandpassHalfWidthHz = 180.0;
  static const double nyquistSafetyMarginHz = 50.0;
  static const int filtfiltPadMultiplier = 3;
  static const int biquadCoefficientCount = 5;

  /// Envelope smoothing and isolated audio export constants.
  static const double envelopeSmoothWindowSec = 0.004;
  static const double isolatedAudioPeakGain = 0.7;

  /// Pulse detection defaults (matching extract_morse.py).
  static const double defaultThresholdRatio = 0.5;
  static const double minThresholdRatio = 0.1;
  static const double maxThresholdRatio = 0.9;
  static const double defaultMinPulseMs = 15.0;
  static const double defaultDashThresholdMs = 130.0;
  static const double defaultCharGapMs = 100.0;
  static const double defaultWordGapMs = 280.0;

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

  /// Multi-block automatic STFT region extraction parameters.
  static const double defaultBlockMinGapSec = 1.8;
  static const double minBlockMinGapSec = 0.5;
  static const double maxBlockMinGapSec = 10.0;
  static const int defaultBlockMinPulses = 2;
  static const int minBlockMinPulses = 1;
  static const int maxBlockMinPulses = 10;
  static const double blockFrameTargetSec = 0.025;
  static const int blockMinFftSize = 256;
  static const int blockMaxFftSize = 2048;
  static const double blockMinTonalityRatio = 4.5;
  static const double blockMinRelativeAmplitude = 0.12;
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
}
