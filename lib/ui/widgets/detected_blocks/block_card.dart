import 'package:material_ui/material_ui.dart';

import '../../../constants/app_constants.dart';
import '../../../constants/chart_constants.dart';
import '../../../constants/math_constants.dart';
import '../../../constants/ui_strings.dart';
import '../../../models/morse_block_result.dart';
import '../../theme/app_l10n.dart';

/// Compact card summarizing one detected Morse block with optional inline
/// playback buttons for surrounding and isolated clips.
class BlockCard extends StatelessWidget {
  /// Creates a [BlockCard].
  const BlockCard({
    super.key,
    required this.block,
    required this.isSelected,
    required this.isPlayingSurrounding,
    required this.isPlayingIsolated,
    required this.onTap,
    this.onPlaySurrounding,
    this.onPlayIsolated,
  });

  /// Extracted Morse block metadata and decode preview.
  final MorseBlockResult block;

  /// Whether this block is currently selected.
  final bool isSelected;

  /// Whether this block's surrounding clip is actively playing.
  final bool isPlayingSurrounding;

  /// Whether this block's isolated Morse clip is actively playing.
  final bool isPlayingIsolated;

  /// Callback invoked when the user taps the card itself.
  final VoidCallback onTap;

  /// Optional callback invoked when pressing the Surrounding button.
  final VoidCallback? onPlaySurrounding;

  /// Optional callback invoked when pressing the Isolated button.
  final VoidCallback? onPlayIsolated;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final Color accent = isSelected
        ? const Color(ChartConstants.colorAccentCyan)
        : theme.colorScheme.outline;

    return ConstrainedBox(
      constraints: const BoxConstraints(
        minWidth: AppConstants.blockCardMinWidth,
        maxWidth: AppConstants.blockCardMaxWidth,
      ),
      child: Material(
        color: isSelected
            ? accent.withValues(alpha: AppConstants.opacitySubtle)
            : theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(AppConstants.radiusSm),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppConstants.radiusSm),
          child: Container(
            padding: const EdgeInsets.all(AppConstants.spacingSm),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppConstants.radiusSm),
              border: Border.all(
                color: accent,
                width: isSelected
                    ? AppConstants.borderWidthMedium
                    : AppConstants.borderWidthThin,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                _buildHeader(theme),
                const SizedBox(height: AppConstants.spacingXxs),
                _buildMetadata(theme),
                if (onPlaySurrounding != null ||
                    onPlayIsolated != null) ...<Widget>[
                  const SizedBox(height: AppConstants.spacingXs),
                  _buildPlayRow(context),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(ThemeData theme) {
    return Row(
      children: <Widget>[
        Text(
          '${UiStrings.blockLabelPrefix}${block.blockIndex + MathConstants.intOne}',
          style: theme.textTheme.labelLarge?.copyWith(
            fontWeight: FontWeight.w700,
            color: isSelected
                ? const Color(ChartConstants.colorAccentCyan)
                : theme.colorScheme.onSurface,
          ),
        ),
        const Spacer(),
        Text(
          '${block.pulses.length}${UiStrings.pulseCountSuffix}',
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.onSurface
                .withValues(alpha: AppConstants.opacityMuted),
          ),
        ),
      ],
    );
  }

  Widget _buildMetadata(ThemeData theme) {
    final String rangeText =
        '${block.plotData.signalStartSec.toStringAsFixed(MathConstants.decimalsTwo)}${UiStrings.blockTimeRangeSeparator}${block.plotData.signalEndSec.toStringAsFixed(MathConstants.decimalsTwo)}${UiStrings.unitSecondsCompact}';
    final String wpmText = block.decodeResult.estimatedWpm > 0.0
        ? '${block.decodeResult.estimatedWpm.toStringAsFixed(MathConstants.decimalsOne)}${UiStrings.unitWpm}'
        : UiStrings.notAvailable;
    final String preview = block.decodeResult.internationalGrouped.isNotEmpty
        ? block.decodeResult.internationalGrouped
        : block.decodeResult.wabunComposed;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          rangeText,
          style: theme.textTheme.bodySmall?.copyWith(
            fontFamily: AppConstants.monospaceFontFamily,
          ),
        ),
        Text(
          '${block.carrierFrequencyHz.toStringAsFixed(MathConstants.decimalsOne)}${UiStrings.unitHz}${UiStrings.space}${UiStrings.midDotSeparator}${UiStrings.space}$wpmText',
          style: theme.textTheme.labelSmall?.copyWith(
            fontFamily: AppConstants.monospaceFontFamily,
            color: theme.colorScheme.onSurface
                .withValues(alpha: AppConstants.opacityMuted),
          ),
        ),
        const SizedBox(height: AppConstants.spacingXxs),
        Text(
          preview.isEmpty ? UiStrings.notAvailable : preview,
          maxLines: AppConstants.maxLinesSingle,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.bodySmall?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  Widget _buildPlayRow(BuildContext context) {
    return Row(
      children: <Widget>[
        if (onPlaySurrounding != null)
          Expanded(
            child: _CompactPlayButton(
              icon: isPlayingSurrounding ? Icons.stop : Icons.play_arrow,
              label: context.tr(UiStrings.shortPlaySurrounding),
              tooltip: context.tr(
                isPlayingSurrounding
                    ? UiStrings.stopAudioButton
                    : UiStrings.playSurroundingButton,
              ),
              isActive: isPlayingSurrounding,
              onPressed: onPlaySurrounding!,
            ),
          ),
        if (onPlaySurrounding != null && onPlayIsolated != null)
          const SizedBox(width: AppConstants.spacingXxs),
        if (onPlayIsolated != null)
          Expanded(
            child: _CompactPlayButton(
              icon: isPlayingIsolated ? Icons.stop : Icons.graphic_eq,
              label: context.tr(UiStrings.shortPlayIsolated),
              tooltip: context.tr(
                isPlayingIsolated
                    ? UiStrings.stopAudioButton
                    : UiStrings.playIsolatedButton,
              ),
              isActive: isPlayingIsolated,
              onPressed: onPlayIsolated!,
            ),
          ),
      ],
    );
  }
}

class _CompactPlayButton extends StatelessWidget {
  const _CompactPlayButton({
    required this.icon,
    required this.label,
    required this.tooltip,
    required this.isActive,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final String tooltip;
  final bool isActive;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final Color fgColor = isActive
        ? theme.colorScheme.onPrimaryContainer
        : theme.colorScheme.onSurface;
    final Color bgColor = isActive
        ? theme.colorScheme.primaryContainer
        : theme.colorScheme.surface;

    return Tooltip(
      message: tooltip,
      child: Material(
        color: bgColor,
        borderRadius: BorderRadius.circular(AppConstants.radiusSm),
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(AppConstants.radiusSm),
          child: Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppConstants.spacingXxs,
              vertical: AppConstants.spacingXxs,
            ),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppConstants.radiusSm),
              border: Border.all(
                color: isActive
                    ? theme.colorScheme.primary
                    : theme.colorScheme.outline,
                width: AppConstants.borderWidthThin,
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                Icon(icon, size: AppConstants.iconSizeSm, color: fgColor),
                const SizedBox(width: AppConstants.spacingXxs),
                Flexible(
                  child: Text(
                    label,
                    maxLines: AppConstants.maxLinesSingle,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: fgColor,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
