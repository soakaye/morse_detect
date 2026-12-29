/// Color palette, canvas layout geometry, and Magma colormap constants.
abstract final class ChartConstants {
  /// Application theme color hex values (dark signal workbench palette).
  static const int colorBackgroundDark = 0xFF0B1120;
  static const int colorSurfaceDark = 0xFF111827;
  static const int colorSurfaceElevatedDark = 0xFF1E293B;
  static const int colorBorderDark = 0xFF334155;
  static const int colorTextPrimaryDark = 0xFFF1F5F9;
  static const int colorTextSecondaryDark = 0xFF94A3B8;
  static const int colorAccentCyan = 0xFF38BDF8;
  static const int colorAccentBlue = 0xFF3B82F6;
  static const int colorAccentEmerald = 0xFF10B981;
  static const int colorAccentAmber = 0xFFF59E0B;
  static const int colorAccentRed = 0xFFEF4444;
  static const int colorAccentViolet = 0xFFA855F7;

  /// Light mode theme color hex values.
  static const int colorBackgroundLight = 0xFFF8FAFC;
  static const int colorSurfaceLight = 0xFFFFFFFF;
  static const int colorSurfaceElevatedLight = 0xFFF1F5F9;
  static const int colorBorderLight = 0xFFCBD5E1;
  static const int colorTextPrimaryLight = 0xFF0F172A;
  static const int colorTextSecondaryLight = 0xFF475569;

  /// Signal plot colors.
  static const int colorWaveformLine = 0xFF38BDF8;
  static const int colorWaveformRegionFill = 0x1F38BDF8;
  static const int colorWaveformRegionBorder = 0x9938BDF8;
  static const int colorCarrierLine = 0xFF38BDF8;
  static const int colorEnvelopeLine = 0xFFF87171;
  static const int colorThresholdLine = 0xFFF59E0B;
  static const int colorDotSpanFill = 0x38F59E0B;
  static const int colorDashSpanFill = 0x38EF4444;
  static const int colorDotSpanText = 0xFFFCD34D;
  static const int colorDashSpanText = 0xFFFCA5A5;
  static const int colorPlayheadLine = 0xFF10B981;
  static const int colorHoverCrosshair = 0x99F8FAFC;
  static const int colorGridLine = 0x2694A3B8;
  static const int colorAxisLine = 0x6694A3B8;
  static const int colorCanvasBackground = 0xFF090E1A;
  static const int colorLabelBackground = 0xCC0F172A;
  static const int colorWhite = 0xFFFFFFFF;

  /// Chart panel dimensions in logical pixels.
  static const double waveformPanelHeight = 165.0;
  static const double spectrogramPanelHeight = 195.0;
  static const double envelopePanelHeight = 185.0;
  static const double plotPaddingLeft = 58.0;
  static const double plotPaddingRight = 18.0;
  static const double plotPaddingTop = 26.0;
  static const double plotPaddingBottom = 26.0;

  /// Stroke widths and dash geometry.
  static const double strokeWaveform = 1.25;
  static const double strokeEnvelope = 1.9;
  static const double strokeThreshold = 1.2;
  static const double strokeCarrier = 1.3;
  static const double strokeGrid = 0.7;
  static const double strokeAxis = 1.0;
  static const double strokePlayhead = 1.8;
  static const double selectionOverlayAlpha = 0.22;
  static const double strokeCrosshair = 1.0;
  static const double dashSegmentLength = 6.0;
  static const double dashGapLength = 4.0;

  /// Axis tick counts and typography.
  static const int horizontalGridCount = 4;
  static const int verticalGridCount = 6;
  static const double axisFontSize = 10.5;
  static const double titleFontSize = 11.5;
  static const double badgeFontSize = 10.0;
  static const double pulseLabelMinWidth = 22.0;
  static const double envelopeHeadroomFactor = 1.26;
  static const double pulseLabelHeightFactor = 1.05;
  static const double carrierLabelOffsetX = 8.0;
  static const double carrierLabelOffsetY = 16.0;
  static const double labelBoxPaddingH = 6.0;
  static const double labelBoxPaddingV = 3.0;
  static const double labelBoxRadius = 4.0;
  static const double tickLabelOffsetX = 6.0;
  static const double tickLabelOffsetY = 4.0;
  static const double zeroLineAmpMin = -1.0;
  static const double zeroLineAmpMax = 1.0;
  static const double waveformAmpPadding = 1.08;
  static const double spectrogramMinCellExtent = 0.5;

  /// Magma perceptual colormap keyframes (RGB triplets from 0.0 to 1.0).
  static const List<List<int>> magmaColorStops = <List<int>>[
    <int>[0, 0, 4],
    <int>[28, 16, 68],
    <int>[79, 18, 123],
    <int>[129, 37, 129],
    <int>[181, 54, 122],
    <int>[229, 80, 100],
    <int>[251, 135, 97],
    <int>[254, 194, 135],
    <int>[252, 253, 191],
  ];

  /// Color channel indices within each RGB keyframe.
  static const int rgbIndexRed = 0;
  static const int rgbIndexGreen = 1;
  static const int rgbIndexBlue = 2;
  static const int alphaOpaque = 255;
}
