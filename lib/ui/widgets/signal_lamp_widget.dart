import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../constants/app_constants.dart';
import '../../constants/math_constants.dart';
import '../../constants/transmit_constants.dart';
import '../../constants/ui_strings.dart';
import '../../models/encoded_morse_sequence.dart';
import '../../services/audio/morse_transmitter.dart';

/// Animated glowing CW signal lamp synchronized with Morse audio playback.
class SignalLampWidget extends StatelessWidget {
  /// Creates a [SignalLampWidget].
  const SignalLampWidget({
    super.key,
    required this.visualState,
    this.compact = false,
  });

  /// Live transmission lamp and progress state.
  final TransmitVisualState visualState;

  /// When true, renders a small inline indicator without progress timeline.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final bool lit = visualState.isLampLit;
    final double size = compact
        ? TransmitConstants.lampSizeCompact
        : TransmitConstants.lampSizeLarge;
    final double blur = compact
        ? TransmitConstants.lampCompactGlowBlur
        : TransmitConstants.lampGlowBlur;
    final double spread = compact
        ? TransmitConstants.lampCompactGlowSpread
        : TransmitConstants.lampGlowSpread;

    const Color litColor = Color(TransmitConstants.colorLampLit);
    const Color coreColor = Color(TransmitConstants.colorLampCore);
    const Color offColor = Color(TransmitConstants.colorLampOff);

    final Widget lamp = AnimatedContainer(
      duration: const Duration(milliseconds: TransmitConstants.lampAnimationMs),
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: lit
            ? coreColor
            : offColor.withValues(alpha: TransmitConstants.lampOffOpacity),
        border: Border.all(
          color: lit ? litColor : offColor,
          width: TransmitConstants.lampBorderWidth,
        ),
        boxShadow: lit
            ? <BoxShadow>[
                BoxShadow(
                  color: litColor,
                  blurRadius: blur,
                  spreadRadius: spread,
                ),
              ]
            : const <BoxShadow>[],
      ),
      child: Center(
        child: Icon(
          lit ? Icons.flash_on : Icons.radio_button_unchecked,
          size: compact ? AppConstants.iconSizeSm : AppConstants.iconSizeLg,
          color: lit ? litColor : offColor,
        ),
      ),
    );

    if (compact) {
      return lamp;
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        lamp,
        const SizedBox(height: AppConstants.spacingXs),
        Text(
          visualState.isTransmitting
              ? UiStrings.lampActiveLabel
              : UiStrings.lampIdleLabel,
          style: theme.textTheme.labelMedium?.copyWith(
            color: lit
                ? litColor
                : theme.colorScheme.onSurface
                    .withValues(alpha: AppConstants.opacityMuted),
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: AppConstants.spacingXs),
        MorseSignalProgressBar(visualState: visualState),
      ],
    );
  }
}

/// Timeline indicator displaying the live Morse dot/dash pulse pattern and
/// playhead at a uniform dot/dash scale across all pages, scrolling
/// horizontally when the signal exceeds the available width.
class MorseSignalProgressBar extends StatefulWidget {
  /// Creates a [MorseSignalProgressBar].
  const MorseSignalProgressBar({
    super.key,
    required this.visualState,
    this.height = TransmitConstants.morseTimelineHeight,
  });

  /// Current transmission state including pulses, duration, and playhead.
  final TransmitVisualState visualState;

  /// Height of the rendered timeline widget in logical pixels.
  final double height;

  /// Computes a uniform horizontal scale (logical pixels per second) so a
  /// dot always renders at [TransmitConstants.morseDotWidthPx] and a dash at
  /// three times that width regardless of message length or WPM.
  static double computePixelsPerSecond(List<TransmitPulse> pulses) {
    final List<double> dotDurations = <double>[];
    final List<double> dashDurations = <double>[];
    for (final TransmitPulse pulse in pulses) {
      final double dur = pulse.endSec - pulse.startSec;
      if (dur <= 0.0) {
        continue;
      }
      if (pulse.isDash) {
        dashDurations.add(dur);
      } else {
        dotDurations.add(dur);
      }
    }

    double dotUnitSec;
    if (dotDurations.isNotEmpty) {
      dotUnitSec = _median(dotDurations);
    } else if (dashDurations.isNotEmpty) {
      dotUnitSec = _median(dashDurations) / TransmitConstants.dashUnits;
    } else {
      dotUnitSec = TransmitConstants.parisDotDurationNumeratorSec /
          TransmitConstants.defaultTxWpm;
    }
    if (dotUnitSec <= 0.0) {
      dotUnitSec = TransmitConstants.parisDotDurationNumeratorSec /
          TransmitConstants.defaultTxWpm;
    }
    return TransmitConstants.morseDotWidthPx / dotUnitSec;
  }

  static double _median(List<double> values) {
    final List<double> sorted = List<double>.from(values)..sort();
    final int mid = sorted.length ~/ MathConstants.intTwo;
    if (sorted.length.isOdd) {
      return sorted[mid];
    }
    return (sorted[mid - MathConstants.intOne] + sorted[mid]) *
        MathConstants.doubleHalf;
  }

  @override
  State<MorseSignalProgressBar> createState() => _MorseSignalProgressBarState();
}

class _MorseSignalProgressBarState extends State<MorseSignalProgressBar> {
  final ScrollController _scrollController = ScrollController();
  double _lastViewportWidth = 0.0;
  double _lastPixelsPerSecond = 0.0;

  @override
  void initState() {
    super.initState();
    _scheduleScrollSync();
  }

  @override
  void didUpdateWidget(covariant MorseSignalProgressBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.visualState.progress != widget.visualState.progress ||
        oldWidget.visualState.isTransmitting !=
            widget.visualState.isTransmitting ||
        oldWidget.visualState.totalDurationSec !=
            widget.visualState.totalDurationSec ||
        oldWidget.visualState.pulses != widget.visualState.pulses) {
      _scheduleScrollSync();
    }
  }

  void _scheduleScrollSync() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) {
        return;
      }
      final double maxScroll = _scrollController.position.maxScrollExtent;
      if (maxScroll <= 0.0) {
        return;
      }
      final TransmitVisualState state = widget.visualState;
      if (!state.isTransmitting || state.totalDurationSec <= 0.0) {
        if (_scrollController.offset > TransmitConstants.morseScrollSyncEpsilonPx) {
          _scrollController.jumpTo(0.0);
        }
        return;
      }
      final double progress =
          state.progress.clamp(0.0, MathConstants.doubleOne);
      final double playheadX = TransmitConstants.morseHorizontalPaddingPx +
          progress * state.totalDurationSec * _lastPixelsPerSecond;
      final double targetOffset = (playheadX -
              _lastViewportWidth * MathConstants.doubleHalf)
          .clamp(0.0, maxScroll);
      if ((targetOffset - _scrollController.offset).abs() >
          TransmitConstants.morseScrollSyncEpsilonPx) {
        _scrollController.jumpTo(targetOffset);
      }
    });
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final TransmitVisualState state = widget.visualState;
    final Color trackColor = theme.colorScheme.onSurface
        .withValues(alpha: TransmitConstants.morseTrackOpacity);
    final Color upcomingColor = theme.colorScheme.onSurface
        .withValues(alpha: TransmitConstants.morseUpcomingOpacity);
    final double pixelsPerSecond =
        MorseSignalProgressBar.computePixelsPerSecond(state.pulses);
    _lastPixelsPerSecond = pixelsPerSecond;

    return SizedBox(
      width: double.infinity,
      height: widget.height,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppConstants.radiusSm),
        child: ColoredBox(
          color: trackColor,
          child: LayoutBuilder(
            builder: (BuildContext context, BoxConstraints constraints) {
              final double viewportWidth = constraints.maxWidth.isFinite
                  ? constraints.maxWidth
                  : 0.0;
              _lastViewportWidth = viewportWidth;

              final double rawContentWidth = state.isTransmitting &&
                      state.pulses.isNotEmpty &&
                      state.totalDurationSec > 0.0
                  ? TransmitConstants.morseHorizontalPaddingPx *
                          MathConstants.doubleTwo +
                      state.totalDurationSec * pixelsPerSecond
                  : 0.0;
              final double contentWidth =
                  math.max(viewportWidth, rawContentWidth);

              return SingleChildScrollView(
                controller: _scrollController,
                scrollDirection: Axis.horizontal,
                physics: const ClampingScrollPhysics(),
                child: SizedBox(
                  width: contentWidth,
                  height: widget.height,
                  child: CustomPaint(
                    painter: _MorseSignalTimelinePainter(
                      visualState: state,
                      pixelsPerSecond: pixelsPerSecond,
                      upcomingColor: upcomingColor,
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _MorseSignalTimelinePainter extends CustomPainter {
  const _MorseSignalTimelinePainter({
    required this.visualState,
    required this.pixelsPerSecond,
    required this.upcomingColor,
  });

  final TransmitVisualState visualState;
  final double pixelsPerSecond;
  final Color upcomingColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0.0 || size.height <= 0.0) {
      return;
    }

    final double totalDuration = visualState.totalDurationSec;
    final List<TransmitPulse> pulses = visualState.pulses;
    if (!visualState.isTransmitting ||
        pulses.isEmpty ||
        totalDuration <= 0.0 ||
        pixelsPerSecond <= 0.0) {
      return;
    }

    const Color litColor = Color(TransmitConstants.colorLampLit);
    const Color coreColor = Color(TransmitConstants.colorLampCore);

    const double padX = TransmitConstants.morseHorizontalPaddingPx;
    final double barHeight =
        math.min(size.height, TransmitConstants.morsePulseBarHeightPx);
    final double barTop = (size.height - barHeight) * MathConstants.doubleHalf;
    final Radius barRadius =
        Radius.circular(barHeight * MathConstants.doubleHalf);
    final double progress =
        visualState.progress.clamp(0.0, MathConstants.doubleOne);
    final double elapsedSec = progress * totalDuration;

    final Paint upcomingPaint = Paint()..color = upcomingColor;
    final Paint completedPaint = Paint()..color = litColor;
    final Paint activePaint = Paint()..color = coreColor;
    final Paint glowPaint = Paint()
      ..color = litColor
      ..maskFilter = const MaskFilter.blur(
        BlurStyle.normal,
        TransmitConstants.morsePulseGlowSigma,
      );

    for (int i = 0; i < pulses.length; i++) {
      final TransmitPulse pulse = pulses[i];
      final double clampedStart =
          pulse.startSec.clamp(0.0, totalDuration);
      final double clampedEnd = pulse.endSec.clamp(0.0, totalDuration);
      final double left = padX + clampedStart * pixelsPerSecond;
      final double rawWidth = (clampedEnd - clampedStart) * pixelsPerSecond;
      final double width = math.max(
        TransmitConstants.morseMinPulseWidthPx,
        rawWidth,
      );
      final double right = left + width;
      if (right <= left) {
        continue;
      }

      final RRect pulseRect = RRect.fromRectAndRadius(
        Rect.fromLTRB(left, barTop, right, barTop + barHeight),
        barRadius,
      );

      if (i == visualState.activePulseIndex) {
        canvas.drawRRect(pulseRect, glowPaint);
        canvas.drawRRect(pulseRect, activePaint);
      } else if (pulse.endSec <= elapsedSec) {
        canvas.drawRRect(pulseRect, completedPaint);
      } else {
        canvas.drawRRect(pulseRect, upcomingPaint);
      }
    }

    final double playheadX = padX + elapsedSec * pixelsPerSecond;
    final Paint playheadPaint = Paint()
      ..color = visualState.isLampLit ? coreColor : litColor
      ..strokeWidth = TransmitConstants.morsePlayheadWidth;
    canvas.drawLine(
      Offset(playheadX, 0.0),
      Offset(playheadX, size.height),
      playheadPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _MorseSignalTimelinePainter oldDelegate) {
    return oldDelegate.visualState.isTransmitting !=
            visualState.isTransmitting ||
        oldDelegate.visualState.isLampLit != visualState.isLampLit ||
        oldDelegate.visualState.activePulseIndex !=
            visualState.activePulseIndex ||
        oldDelegate.visualState.progress != visualState.progress ||
        oldDelegate.visualState.totalDurationSec !=
            visualState.totalDurationSec ||
        oldDelegate.visualState.pulses != visualState.pulses ||
        oldDelegate.pixelsPerSecond != pixelsPerSecond ||
        oldDelegate.upcomingColor != upcomingColor;
  }
}
