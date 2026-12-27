import 'package:material_ui/material_ui.dart';

import '../../constants/app_constants.dart';
import '../../constants/transmit_constants.dart';
import '../../constants/ui_strings.dart';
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

  /// When true, renders a small inline indicator without progress bar.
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
        ClipRRect(
          borderRadius: BorderRadius.circular(AppConstants.radiusSm),
          child: LinearProgressIndicator(
            value: visualState.isTransmitting ? visualState.progress : 0.0,
            minHeight: TransmitConstants.lampProgressHeight,
          ),
        ),
      ],
    );
  }
}
