/// All user-facing English strings, labels, unit suffixes, and JSON keys.
abstract final class UiStrings {
  /// Application title and subtitle.
  static const String appTitle = 'Morse Signal Detector';
  static const String appSubtitle =
      'Standalone Audio Signal & Japanese Wabun / International Morse Decoder';

  /// Theme and top bar actions.
  static const String toggleThemeTooltip = 'Switch color theme';
  static const String exportJsonTooltip = 'Export analysis report as JSON';
  static const String exportWavTooltip = 'Export isolated Morse WAV';
  static const String copyTooltip = 'Copy to clipboard';
  static const String copiedNotification = 'Copied to clipboard';

  /// Input source panel strings.
  static const String inputSourceHeader = 'Audio Input';
  static const String tabAudioFile = 'Audio File';
  static const String tabAudioUrl = 'Audio URL';
  static const String selectAudioFileButton = 'Choose Audio File';
  static const String loadDemoSampleButton = 'Load Demo Sample (Wabun + Intl)';
  static const String demoSampleSourceLabel = 'demo_morse_wabun_intl.wav';
  static const String noFileSelectedHint =
      'Select a WAV, MP3, M4A, OGG, FLAC, or WebM audio file';
  static const String urlFieldLabel = 'Audio or Media URL';
  static const String urlFieldHint = 'https://example.com/morse_sample.wav';
  static const String clipStartLabel = 'Clip Start (s)';
  static const String clipDurationLabel = 'Clip Duration (s)';
  static const String optionalHint = 'Optional';
  static const String analyzeButton = 'Analyze Audio';
  static const String reanalyzeButton = 'Re-analyze';
  static const String analyzingStatus = 'Analyzing signal...';
  static const String loadingAudioStatus = 'Loading and decoding audio...';

  /// Advanced parameters panel strings.
  static const String advancedParametersHeader = 'Signal & Timing Parameters';
  static const String autoWindowLabel = 'Auto-detect Morse region';
  static const String autoTimingLabel = 'Adaptive WPM timing';
  static const String contextMarginLabel = 'Surrounding Margin (s)';
  static const String windowStartLabel = 'Window Start (s)';
  static const String windowEndLabel = 'Window End (s)';
  static const String carrierFreqOverrideLabel = 'Carrier Override (Hz)';
  static const String autoDetectHint = 'Auto';
  static const String thresholdRatioLabel = 'Envelope Threshold Ratio';
  static const String minPulseMsLabel = 'Min Pulse (ms)';
  static const String dashThresholdMsLabel = 'Dash Threshold (ms)';
  static const String charGapMsLabel = 'Character Gap (ms)';
  static const String wordGapMsLabel = 'Word Gap (ms)';
  static const String resetDefaultsButton = 'Reset Defaults';

  /// Decoded Morse results panel strings.
  static const String decodedResultsHeader = 'Detected Morse Code';
  static const String morsePatternLabel = 'Morse Pattern';
  static const String internationalMorseLabel = 'International Morse';
  static const String wabunComposedLabel = 'Japanese Wabun (Composed)';
  static const String wabunRawLabel = 'Japanese Wabun (Raw Symbols)';
  static const String joinedLookupPrefix = 'Joined: ';
  static const String noMorseDetectedMessage =
      'No Morse pulses detected with the current threshold and window settings.';

  /// Signal telemetry badge labels.
  static const String metricCarrier = 'Carrier';
  static const String metricSampleRate = 'Sample Rate';
  static const String metricSignalSpan = 'Signal Span';
  static const String metricEstimatedSpeed = 'Est. Speed';
  static const String metricPulseCount = 'Pulses';
  static const String metricDashThreshold = 'Dash Thr.';
  static const String metricCharGap = 'Char Gap';

  /// Surrounding waveform & signal chart titles and labels.
  static const String signalChartsHeader = 'Surrounding Signal Waveform & Analysis';
  static const String chartTitleRawWaveform = 'Surrounding Raw Waveform';
  static const String chartTitleSpectrogram = 'Spectrogram (dB)';
  static const String chartTitleEnvelope = 'Bandpass Envelope & Detected Pulses';
  static const String axisLabelAmplitude = 'Amp';
  static const String axisLabelFrequency = 'Hz';
  static const String axisLabelEnvelope = 'Env';
  static const String axisLabelTime = 'Track Time (s)';
  static const String carrierBadgePrefix = 'Carrier: ~';
  static const String thresholdBadgePrefix = 'Threshold: ';
  static const String legendDot = 'Dot';
  static const String legendDash = 'Dash';
  static const String legendDetectedRegion = 'Detected Morse Span';
  static const String hoverTimePrefix = 't = ';
  static const String hoverPulsePrefix = ' | Pulse #';
  static const String showSpectrogramToggle = 'Spectrogram';
  static const String showPulseLabelsToggle = 'Pulse Labels';

  /// Audio playback controls.
  static const String playSurroundingButton = 'Play Surrounding';
  static const String playIsolatedButton = 'Play Isolated Morse';
  static const String stopAudioButton = 'Stop';
  static const String audioExportedPrefix = 'Saved file to: ';

  /// Pulse timing breakdown table headers.
  static const String pulseTableHeader = 'Pulse Timing Breakdown';
  static const String colIndex = '#';
  static const String colStart = 'Start (s)';
  static const String colEnd = 'End (s)';
  static const String colDuration = 'Dur (ms)';
  static const String colGap = 'Gap (ms)';
  static const String colSymbol = 'Symbol';
  static const String colGroup = 'Group';

  /// Empty state instructions.
  static const String emptyStateTitle = 'Ready to Inspect Morse Signals';
  static const String emptyStateDescription =
      'Choose an audio file or paste a direct audio / media URL on the left to extract the surrounding waveform and decode both International and Japanese Wabun Morse code.';

  /// Unit suffixes and formatting connectors.
  static const String space = ' ';
  static const String colonSpace = ': ';
  static const String dashRangeSeparator = ' - ';
  static const String openParen = ' (';
  static const String closeParen = ')';
  static const String unitHz = ' Hz';
  static const String unitSeconds = ' s';
  static const String unitSecondsCompact = 's';
  static const String unitMilliseconds = ' ms';
  static const String unitWpm = ' WPM';
  static const String unitPercent = '%';
  static const String hashPrefix = '#';
  static const String notAvailable = 'N/A';

  /// Error messages.
  static const String errorEmptyFilePath = 'Please select an audio file first.';
  static const String errorEmptyUrl = 'Please enter an audio or media URL.';
  static const String errorInvalidUrlScheme =
      'URL must start with http:// or https://.';
  static const String errorUnsupportedFormat =
      'Unsupported audio format. Supported extensions: WAV, MP3, M4A, AAC, OGG, FLAC, WebM.';
  static const String errorInvalidWavHeader =
      'The input data is not a valid RIFF/WAVE audio file.';
  static const String errorUnsupportedWavEncoding =
      'Unsupported WAV sample encoding or bit depth.';
  static const String errorAudioTooShort =
      'The selected audio segment is too short for spectral analysis.';
  static const String errorInvalidWindowBounds =
      'Analysis window end time must be greater than start time.';
  static const String errorDownloadFailedPrefix = 'Failed to download audio URL: ';
  static const String errorDownloadTooLarge =
      'Remote audio file exceeds the maximum allowed download size.';
  static const String errorNativeDecodeFailedPrefix =
      'Unable to decode compressed audio format on this platform: ';
  static const String errorFfmpegNotFound =
      'FFmpeg was not found on PATH to decode compressed audio on Linux. Install ffmpeg or provide a WAV file.';
  static const String errorYoutubeNoAudioStream =
      'No compatible audio stream was found for the provided media URL.';
  static const String errorAudioPlaybackPrefix = 'Audio playback error: ';
  static const String errorAnalysisFailedPrefix = 'Analysis failed: ';
  static const String errorWebRequiresWav =
      'Web preview mode supports WAV audio files directly. Use a native Android, iOS, macOS, or Windows build for compressed audio codecs.';
  static const String errorWebYoutubeUnsupported =
      'Media platform URL streaming is available in native desktop/mobile builds. In web preview mode, use a direct WAV URL, upload a WAV file, or click Load Demo Sample.';
  static const String errorFilePathUnavailableOnWeb =
      'Direct file paths are unavailable in browser preview mode. Select a file via the picker instead.';

  /// JSON report export keys.
  static const String jsonKeySourceLabel = 'source';
  static const String jsonKeySampleRateHz = 'sample_rate_hz';
  static const String jsonKeyCarrierFrequencyHz = 'carrier_frequency_hz';
  static const String jsonKeyWindowStartSec = 'window_start_sec';
  static const String jsonKeyWindowEndSec = 'window_end_sec';
  static const String jsonKeySignalStartSec = 'signal_start_sec';
  static const String jsonKeySignalEndSec = 'signal_end_sec';
  static const String jsonKeyEstimatedWpm = 'estimated_wpm';
  static const String jsonKeyDashThresholdMs = 'dash_threshold_ms';
  static const String jsonKeyCharGapMs = 'char_gap_ms';
  static const String jsonKeyWordGapMs = 'word_gap_ms';
  static const String jsonKeyMorsePattern = 'morse_pattern';
  static const String jsonKeyInternationalGrouped = 'international_grouped';
  static const String jsonKeyInternationalJoined = 'international_joined';
  static const String jsonKeyWabunComposed = 'wabun_composed';
  static const String jsonKeyWabunRawGrouped = 'wabun_raw_grouped';
  static const String jsonKeyWabunJoined = 'wabun_joined';
  static const String jsonKeyPulses = 'pulses';
  static const String jsonKeyPulseStartSec = 'start_sec';
  static const String jsonKeyPulseEndSec = 'end_sec';
  static const String jsonKeyPulseDurationMs = 'duration_ms';
  static const String jsonKeyPulseGapMs = 'gap_ms';
  static const String jsonKeyPulseSymbol = 'symbol';
  static const String jsonKeyPulseGroupIndex = 'group_index';
}
