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
  static const String clearFileTooltip = 'Clear selected file';
  static const String clearFieldTooltip = 'Clear input';
  static const String demoSampleSelectorLabel = 'Demo Sample (Debug)';
  static const String loadDemoSampleButton = 'Load Demo Sample';
  static const String demoSampleLabelWabunIntl =
      'Wabun + Intl QSO (2-block, interference)';
  static const String demoSampleLabelIntl = 'International Morse (Clean)';
  static const String demoSampleLabelWabun = 'Japanese Wabun Morse (Clean)';
  static const String demoSampleLabelSos = 'SOS Pattern (Interference)';
  static const String demoSampleAssetBadgePrefix = 'Asset: ';
  static const String demoSampleSourceLabel = 'demo_morse_wabun_intl.wav';
  static const String demoSampleSourceLabelIntl = 'demo_morse_intl.wav';
  static const String demoSampleSourceLabelWabun = 'demo_morse_wabun.wav';
  static const String demoSampleSourceLabelSos = 'demo_morse_sos.wav';
  static const String noFileSelectedHint =
      'Select a supported audio file (e.g., WAV, MP3, M4A, AAC, FLAC)';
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
  static const String highPassCutoffLabel = 'High-Pass (Hz)';
  static const String lowPassCutoffLabel = 'Low-Pass (Hz)';
  static const String bandpassWidthLabel = 'Bandpass Width (±Hz)';
  static const String harmonicRejectionLabel =
      'Reject Vocal / Music Harmonics';
  static const String offHint = 'Off';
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
  static const String shortPlaySurrounding = 'Surrounding';
  static const String shortPlayIsolated = 'Isolated';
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
      'URL must start with https:// (or http://localhost).';
  static const String errorHttpsRequired =
      'Only HTTPS audio URLs are supported (HTTP is allowed only for localhost).';
  static const String errorUnsupportedFormat =
      'Unsupported audio format on this platform. macOS/iOS/Windows support WAV, MP3, M4A, AAC, and FLAC; Linux supports WAV; Android/Web also support OGG, WebM, and Opus.';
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
  static const String errorYoutubeNoAudioStream =
      'No compatible audio stream was found for the provided media URL.';
  static const String errorAudioPlaybackPrefix = 'Audio playback error: ';
  static const String errorAnalysisFailedPrefix = 'Analysis failed: ';
  static const String errorWebAudioDecodeFailedPrefix =
      'Unable to decode audio in the browser: ';
  static const String errorWebRequiresWav =
      'In-memory compressed audio decoding is unavailable in this runtime. Provide a WAV file or use a native or web build.';
  static const String errorWebYoutubeUnsupported =
      'Media platform URL streaming is available in native desktop/mobile builds. In web builds, use a direct CORS-enabled audio URL, upload an audio file, or click Load Demo Sample.';
  static const String errorFilePathUnavailableOnWeb =
      'Direct file paths are unavailable in browser builds. Select a file via the picker instead.';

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

  /// Navigation tab labels.
  static const String tabAnalyze = 'Analyze';
  static const String tabTransmit = 'Transmit';
  static const String tabConversation = 'Conversation';
  static const String tabAbbreviations = 'Abbreviations';

  /// Expanded sentence and annotation strings.
  static const String expandedEnglishLabel = 'Expanded English Sentence';
  static const String expandedJapaneseLabel = 'Expanded Japanese Sentence';
  static const String annotationsPrefix = 'Expansions: ';
  static const String annotationArrow = ' -> ';
  static const String noAbbreviationsMatched =
      'No abbreviations matched in this message.';

  /// Transmit tab strings.
  static const String transmitHeader = 'Morse Code Transmitter';
  static const String languageLabel = 'Language';
  static const String languageEnglish = 'English';
  static const String languageJapanese = 'Japanese (Wabun)';
  static const String autoAbbreviateLabel = 'Auto-abbreviate phrases';
  static const String transmitInputLabel = 'Message to Transmit';
  static const String transmitInputHintEnglish =
      'Enter English text (e.g., Thank you, location is Tokyo, best regards)';
  static const String transmitInputHintJapanese =
      'Enter Japanese kanji, hiragana, or katakana';
  static const String convertToKanaButton = 'Convert to Kana';
  static const String convertingToKanaStatus = 'Converting...';
  static const String convertedCwTextLabel = 'Encoded CW Text';
  static const String morsePreviewLabel = 'Morse Pattern Preview';
  static const String transmitFreqLabel = 'Carrier Frequency';
  static const String transmitWpmLabel = 'Transmit Speed';
  static const String transmitDurationLabel = 'Duration';
  static const String transmitButton = 'Transmit CW';
  static const String stopTransmitButton = 'Stop TX';
  static const String exportTransmitWavButton = 'Export CW WAV';
  static const String lampActiveLabel = 'TX Signal Active';
  static const String lampIdleLabel = 'TX Standby';
  static const String unsupportedCharsPrefix = 'Skipped unsupported chars: ';
  static const String errorEmptyTransmitText =
      'Enter a message to encode and transmit.';
  static const String errorNoEncodableSymbols =
      'No encodable Morse symbols were found in the input text.';

  /// Conversation tab strings.
  static const String conversationHeader = 'Morse QSO Conversation';
  static const String silenceAutoCommitLabel = 'Auto-commit on silence';
  static const String clearConversationTooltip = 'Clear conversation history';
  static const String conversationEmptyTitle = 'No messages yet';
  static const String conversationEmptyDescription =
      'Receive Morse from microphone or audio file, or type a reply below to encode and transmit.';
  static const String micStartButton = 'Mic RX';
  static const String micStopButton = 'Stop & Decode';
  static const String fileRxButton = 'File RX';
  static const String sampleRxButton = 'Sample RX';
  static const String sampleRxTooltip =
      'Receive a sample Morse message for testing';
  static const String sendTransmitButton = 'Send TX';
  static const String conversationComposerHint = 'Type message to send...';
  static const String sourceBadgeMic = 'RX Mic';
  static const String sourceBadgeFile = 'RX File';
  static const String sourceBadgeDemo = 'RX Sample';
  static const String sourceBadgeTx = 'TX';
  static const String replayAudioTooltip = 'Replay audio';
  static const String inspectWaveformButton = 'Inspect Waveform';
  static const String recordingStatusPrefix = 'Listening... Silence commit: ';
  static const String errorMicPermissionDenied =
      'Microphone permission is required to receive live Morse audio.';
  static const String errorMicCaptureFailedPrefix =
      'Microphone capture failed: ';
  static const String errorMicTooShort =
      'Captured microphone audio is too short to analyze.';

  /// Abbreviations tab strings.
  static const String abbreviationsHeader = 'Abbreviation Definitions';
  static const String filterAll = 'All';
  static const String searchAbbreviationsHint =
      'Search code, expansion, or alias...';
  static const String addAbbreviationButton = 'Add';
  static const String importJsonButton = 'Import JSON';
  static const String exportAbbrevJsonButton = 'Export JSON';
  static const String resetAbbrevButton = 'Reset Defaults';
  static const String editAbbreviationTitle = 'Edit Abbreviation';
  static const String addAbbreviationTitle = 'Add Abbreviation';
  static const String abbrevCodeLabel = 'Short Code';
  static const String abbrevExpansionLabel = 'Full Expansion / Meaning';
  static const String abbrevAliasesLabel = 'Reverse-Match Aliases (comma-separated)';
  static const String saveButton = 'Save';
  static const String cancelButton = 'Cancel';
  static const String deleteTooltip = 'Delete entry';
  static const String editTooltip = 'Edit entry';
  static const String badgeDefault = 'Default';
  static const String badgeCustom = 'Custom';
  static const String abbrevCountPrefix = 'Entries: ';
  static const String aliasesPrefix = 'Aliases: ';
  static const String abbrevSavedNotice = 'Abbreviation definitions saved.';
  static const String abbrevResetNotice =
      'Abbreviation table restored to defaults.';
  static const String abbrevImportedPrefix = 'Imported abbreviations: ';
  static const String errorAbbrevRequiredFields =
      'Both short code and full expansion are required.';
  static const String errorAbbrevInvalidJson =
      'Invalid abbreviation JSON file format.';
  static const String confirmResetTitle = 'Reset Abbreviations?';
  static const String confirmResetBody =
      'Restore all built-in English and Japanese CW abbreviations? Custom edits will be replaced.';
  static const String resetConfirmButton = 'Reset';

  /// Abbreviation JSON persistence keys.
  static const String jsonKeyAbbrevId = 'id';
  static const String jsonKeyAbbrevLanguage = 'language';
  static const String jsonKeyAbbrevCode = 'code';
  static const String jsonKeyAbbrevExpansion = 'expansion';
  static const String jsonKeyAbbrevAliases = 'aliases';
  static const String jsonKeyAbbrevIsDefault = 'is_default';
  static const String jsonKeyExpandedEnglish = 'expanded_english';
  static const String jsonKeyExpandedJapanese = 'expanded_japanese';
  static const String jsonKeyAbbrevVersion = 'version';
  static const String jsonKeyAbbrevItems = 'items';
  static const int abbrevSchemaVersion = 1;

  /// Multi-block extraction UI labels and JSON export keys.
  static const String detectedBlocksHeader = 'Detected Morse Blocks';
  static const String blockLabelPrefix = 'Block #';
  static const String blockOfSeparator = ' / ';
  static const String blockTimeRangeSeparator = ' - ';
  static const String allBlocksSummaryTitle =
      'Combined Transcript (All Blocks)';
  static const String copyCombinedEnglishTooltip = 'Copy combined English';
  static const String copyCombinedJapaneseTooltip = 'Copy combined Japanese';
  static const String blockMinGapLabel = 'Block Split Gap';
  static const String blockMinPulsesLabel = 'Min Pulses / Block';
  static const String pulseCountSuffix = ' pulses';
  static const String blockTimelineLabel = 'Track Timeline';
  static const String timelineDragHint =
      'Drag timeline to select a range and re-analyze';
  static const String reanalyzeRangeButton = 'Re-analyze Range';
  static const String resetFullTrackButton = 'Full Track';
  static const String clearRangeTooltip = 'Clear selected range';
  static const String midDotSeparator = '|';
  static const String newlineSeparator = '\n';
  static const String jsonKeyTotalDurationSec = 'total_duration_sec';
  static const String jsonKeyBaseOffsetSec = 'base_offset_sec';
  static const String jsonKeyBlockCount = 'block_count';
  static const String jsonKeyBlocks = 'blocks';
  static const String jsonKeyBlockIndex = 'block_index';
  static const String jsonKeyCombinedMorsePattern = 'combined_morse_pattern';
  static const String jsonKeyCombinedInternational = 'combined_international';
  static const String jsonKeyCombinedWabun = 'combined_wabun';

  /// Bidirectional translation language labels.
  static const String translationOffLabel = 'Translation: Off';
  static const String myLanguageLabel = 'My Language';
  static const String langNameEnglish = 'English';
  static const String langNameJapanese = 'Japanese';
  static const String langNameChineseSimplified = 'Chinese (Simplified)';
  static const String langNameKorean = 'Korean';
  static const String langNameSpanish = 'Spanish';
  static const String langNameFrench = 'French';
  static const String langNameGerman = 'German';
  static const String langNameItalian = 'Italian';
  static const String langNamePortuguese = 'Portuguese';
  static const String langNameRussian = 'Russian';
  static const String langNameArabic = 'Arabic';
  static const String langNameHindi = 'Hindi';
  static const String langNameThai = 'Thai';
  static const String langNameVietnamese = 'Vietnamese';
  static const String langNameIndonesian = 'Indonesian';

  /// Translation engine badges.
  static const String engineBadgeMlKit = 'Offline ML Kit';
  static const String engineBadgeGoogle = 'Google Free';
  static const String engineBadgeMyMemory = 'MyMemory Free';

  /// Conversation translation controls and status labels.
  static const String autoSendTranslationLabel = 'Auto-send translated TX';
  static const String offlineModelsButton = 'Offline Models';
  static const String offlineModelsTooltip =
      'Manage on-device offline translation models';
  static const String translateButton = 'Translate';
  static const String translatingStatus = 'Translating...';
  static const String retryTranslateButton = 'Retry';
  static const String txPreviewLabel = 'Translated Morse Preview (editable)';
  static const String clearPreviewTooltip = 'Clear translation preview';
  static const String originalInputPrefix = 'Original: ';
  static const String translatedPrefix = 'Translated: ';
  static const String wabunKanjiWarningPrefix =
      'Unencodable Wabun characters (edit to Kana before sending): ';
  static const String translationFailedPrefix = 'Translation failed: ';
  static const String errorTranslationBothBackendsFailed =
      'Translation failed on both online providers. Check network connectivity or download offline models on mobile.';
  static const String errorTranslationEmptyResponse =
      'Translation provider returned an empty response.';
  static const String errorTranslationHttpPrefix = 'Translation HTTP error: ';
  static const String errorTranslationTimeout =
      'Translation request timed out.';
  static const String errorMlKitUnsupportedPlatform =
      'Offline ML Kit translation is only supported on Android and iOS.';

  /// Offline translation model management dialog strings.
  static const String offlineModelsDialogTitle =
      'Offline Translation Models (ML Kit)';
  static const String offlineModelsDialogSubtitle =
      'Download language models (~30 MB each) for offline translation on Android/iOS. Both your language and the Morse language (English or Japanese) must be downloaded to translate offline; other languages use free online APIs.';
  static const String modelStatusDownloaded = 'Downloaded';
  static const String modelStatusNotDownloaded = 'Not downloaded';
  static const String modelStatusDownloading = 'Downloading...';
  static const String downloadModelButton = 'Download';
  static const String deleteModelTooltip = 'Delete offline model';
  static const String closeButton = 'Close';
  static const String modelDownloadSuccessPrefix = 'Downloaded offline model: ';
  static const String modelDownloadFailedPrefix =
      'Failed to download offline model: ';
  static const String modelDeleteSuccessPrefix = 'Deleted offline model: ';

  /// UI modernization, confirmation, and localization strings.
  static const String clipRangeOptionalLabel = 'Clip Range (Optional)';
  static const String resultViewBoth = 'Both';
  static const String sectionDetectionWindow = 'Detection Window';
  static const String sectionFrequencyFilter = 'Frequency & Filter';
  static const String sectionPulseTiming = 'Pulse Timing';
  static const String pendingChangesBadge = 'Pending changes';
  static const String conversationOptionsTooltip = 'Conversation options';
  static const String conversationOptionsTitle = 'Conversation Options';
  static const String onlinePrivacyNotice =
      'Note: When offline models are not active, translation sends message text to external free REST APIs (Google Translate / MyMemory).';
  static const String confirmClearHistoryTitle = 'Clear Conversation History?';
  static const String confirmClearHistoryBody =
      'This will permanently remove all messages from the current timeline.';
  static const String clearConfirmButton = 'Clear';
  static const String confirmDeleteAbbrevTitle = 'Delete Abbreviation?';
  static const String confirmDeleteAbbrevBody =
      'Remove this abbreviation definition from the list?';
  static const String emptySearchTitle = 'No matching abbreviations';
  static const String clearSearchButton = 'Clear search';
  static const String wpmPresetSlow = 'Slow (12)';
  static const String wpmPresetStandard = 'Standard (18)';
  static const String wpmPresetFast = 'Fast (25)';
  static const String dakutenNoteLabel =
      'Dakuten/handakuten marks are decomposed for Wabun Morse (e.g., voiced syllables become base + mark).';
  static const String toggleLanguageTooltip = 'Switch UI language (EN / JA)';
  static const String seekHint = 'Tap chart to seek while playing';
  static const String chartDragRangeHint =
      'Drag chart to select a range and re-analyze';
  static const String undoButton = 'Undo';
  static const String deletedAbbrevPrefix = 'Deleted: ';
  static const String hobbyDisclaimerText =
      'Hobby project for fun — not a high-precision tool. No future updates planned.';
  static const String githubLinkLabel = 'GitHub';
  static const String githubLinkTooltip = 'Open GitHub repository';
}
