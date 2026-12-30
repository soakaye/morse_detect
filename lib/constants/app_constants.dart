/// Application-wide identifiers, method channel contract, and layout constants.
abstract final class AppConstants {
  /// Platform channel name for native compressed audio decoding.
  static const String audioDecoderChannelName =
      'com.soakaye.morse_detect/audio_decoder';

  /// Method name invoked on the native audio decoder channel.
  static const String decodeToWavMethodName = 'decodeToWav';

  /// Method channel argument key for the input file path.
  static const String argInputPath = 'inputPath';

  /// Method channel argument key for the output WAV file path.
  static const String argOutputPath = 'outputPath';

  /// Method channel argument key for optional clip start offset in seconds.
  static const String argStartSeconds = 'startSeconds';

  /// Method channel argument key for optional clip duration in seconds.
  static const String argDurationSeconds = 'durationSeconds';

  /// Responsive layout breakpoints in logical pixels.
  static const double desktopBreakpoint = 980.0;
  static const double tabletBreakpoint = 680.0;
  static const double sidebarWidth = 370.0;
  static const double maxContentWidth = 1480.0;

  /// Standard spacing and sizing tokens in logical pixels.
  static const double spacingXxs = 4.0;
  static const double spacingXs = 8.0;
  static const double spacingSm = 12.0;
  static const double spacingMd = 16.0;
  static const double spacingLg = 24.0;
  static const double spacingXl = 32.0;

  /// Border radii and stroke widths.
  static const double radiusSm = 8.0;
  static const double radiusMd = 12.0;
  static const double radiusLg = 16.0;
  static const double borderWidthThin = 1.0;
  static const double borderWidthMedium = 1.5;

  /// Typography sizes.
  static const double fontSizeXs = 11.0;
  static const double fontSizeSm = 12.5;
  static const double fontSizeMd = 14.0;
  static const double fontSizeLg = 16.0;
  static const double fontSizeXl = 20.0;
  static const double fontSizeDisplay = 24.0;
  static const double letterSpacingMorse = 2.0;
  static const double letterSpacingHeader = 0.8;
  static const double lineHeightRelaxed = 1.5;

  /// Component sizing constants.
  static const double iconSizeSm = 16.0;
  static const double iconSizeMd = 20.0;
  static const double iconSizeLg = 28.0;
  static const double progressIndicatorSize = 18.0;
  static const double progressStrokeWidth = 2.2;
  static const double buttonMinHeight = 44.0;
  static const double pulseTableMaxHeight = 280.0;
  static const double snackbarDurationSeconds = 3.0;
  static const int snackbarDurationSecInt = 3;
  static const int jsonIndentSpaces = 2;
  static const int flexOne = 1;
  static const int flexTwo = 2;
  static const int maxLinesSingle = 1;
  static const int maxLinesTwo = 2;
  static const double opacitySubtle = 0.08;
  static const double opacityMuted = 0.65;
  static const double opacityBorder = 0.22;
  static const double opacityNavIndicator = 0.16;
  static const double opacityOutlineDark = 0.45;
  static const double opacityOutlineLight = 0.60;
  static const double opacityBorderDark = 0.55;

  /// Multi-block timeline and selector card layout constants.
  static const double timelineBarHeight = 36.0;
  static const double timelineMinSegmentWidth = 8.0;
  static const double blockCardMinWidth = 210.0;
  static const double blockCardMaxWidth = 260.0;
  static const double blockListHeight = 112.0;
  static const int blockScrollAnimationMs = 250;
  static const double minTimelineRangeSec = 0.2;

  /// Monospace font family name.
  static const String monospaceFontFamily = 'monospace';

  /// Repository URL and browser window flags for the web footer link.
  static const String githubRepoUrl = 'https://github.com/soakaye/morse_detect';
  static const String externalLinkTargetBlank = '_blank';
  static const String externalLinkFeatures = 'noopener,noreferrer';
}
