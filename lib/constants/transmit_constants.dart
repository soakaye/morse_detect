/// Constants governing CW transmission, visual signal lamp, mic RX, and tabs.
abstract final class TransmitConstants {
  /// Primary navigation tab indices.
  static const int tabAnalyze = 0;
  static const int tabTransmit = 1;
  static const int tabConversation = 2;
  static const int tabAbbreviations = 3;

  /// CW tone synthesis bounds and defaults.
  static const double defaultTxFreqHz = 750.0;
  static const double minTxFreqHz = 300.0;
  static const double maxTxFreqHz = 2000.0;
  static const double defaultTxWpm = 18.0;
  static const double txWpmPresetSlow = 12.0;
  static const double txWpmPresetStandard = 18.0;
  static const double txWpmPresetFast = 25.0;
  static const double minTxWpm = 5.0;
  static const double maxTxWpm = 40.0;
  static const int txSampleRateHz = 22050;
  static const double txAmplitude = 0.78;
  static const double txEdgeRampSec = 0.005;
  static const double txPaddingSec = 0.25;

  /// ITU-R M.1677-1 relative element durations (dot = 1 unit).
  static const double parisDotDurationNumeratorSec = 1.2;
  static const int dashUnits = 3;
  static const int intraCharGapUnits = 1;
  static const int charGapUnits = 3;
  static const int wordGapUnits = 7;

  /// Signal lamp visual geometry and timer polling.
  static const int lampTickMs = 16;
  static const double lampSizeLarge = 68.0;
  static const double lampSizeCompact = 28.0;
  static const double lampGlowBlur = 24.0;
  static const double lampGlowSpread = 4.0;
  static const double lampOffOpacity = 0.18;
  static const double lampBorderWidth = 2.5;
  static const double lampProgressHeight = 6.0;
  static const double morseTimelineHeight = 22.0;
  static const double morseDotWidthPx = 10.0;
  static const double morsePulseBarHeightPx = 12.0;
  static const double morseMinPulseWidthPx = 2.0;
  static const double morsePulseGlowSigma = 3.0;
  static const double morseUpcomingOpacity = 0.35;
  static const double morseTrackOpacity = 0.16;
  static const double morsePlayheadWidth = 2.0;
  static const double morseHorizontalPaddingPx = 8.0;
  static const double morseScrollSyncEpsilonPx = 0.5;
  static const double lampCompactGlowBlur = 12.0;
  static const double lampCompactGlowSpread = 2.0;
  static const int lampAnimationMs = 45;

  /// Microphone capture and hybrid silence auto-commit settings.
  static const int micSampleRateHz = 16000;
  static const int micChannels = 1;
  static const double defaultSilenceCommitSec = 1.8;
  static const double minSilenceCommitSec = 0.8;
  static const double maxSilenceCommitSec = 4.0;
  static const double micOnsetRmsThreshold = 0.03;
  static const double micSilenceRmsThreshold = 0.015;
  static const double micMaxRecordingSec = 30.0;
  static const double micLevelBoost = 4.0;
  static const int micPollIntervalMs = 50;
  static const int micPcm16BytesPerSample = 2;

  /// Conversation UI layout limits.
  static const double chatBubbleMaxWidthFactor = 0.84;
  static const double chatMinListHeight = 280.0;
  static const double chatComposerMaxLines = 3;
  static const int chatComposerMaxLinesInt = 3;
  static const int chatScrollAnimationMs = 220;
  static const int transmitInputMinLines = 3;
  static const int transmitInputMaxLines = 6;
  static const int hourMinutePadWidth = 2;
  static const String padZeroChar = '0';
  static const String timeColon = ':';

  /// Abbreviation persistence and ID generation prefixes.
  static const String customIdPrefix = 'custom_';
  static const String messageIdPrefix = 'msg_';
  static const String languageKeyEnglish = 'en';
  static const String languageKeyJapanese = 'ja';
  static const String idUnderscore = '_';

  /// Default color values for the signal lamp.
  static const int colorLampLit = 0xFFF59E0B;
  static const int colorLampCore = 0xFFFEF3C7;
  static const int colorLampOff = 0xFF475569;
}
