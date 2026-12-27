import 'package:material_ui/material_ui.dart';

import '../../constants/app_constants.dart';
import '../../constants/chart_constants.dart';
import '../../constants/math_constants.dart';
import '../../constants/ui_strings.dart';
import '../../models/analysis_result.dart';
import '../../models/morse_decode_result.dart';

/// Displays detected Morse patterns alongside International and Japanese Wabun
/// decoded text, signal telemetry badges, and copy-to-clipboard actions.
class MorseResultCard extends StatelessWidget {
  /// Creates a [MorseResultCard].
  const MorseResultCard({
    super.key,
    required this.result,
    required this.onCopyText,
  });

  /// Completed analysis result to present.
  final AnalysisResult result;

  /// Callback invoked when the user copies a decoded string.
  final ValueChanged<String> onCopyText;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final MorseDecodeResult decode = result.decodeResult;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppConstants.spacingMd),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                Icon(
                  Icons.translate,
                  size: AppConstants.iconSizeMd,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(width: AppConstants.spacingXs),
                Expanded(
                  child: Text(
                    UiStrings.decodedResultsHeader,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppConstants.spacingSm),
            _buildTelemetryBadges(theme),
            const SizedBox(height: AppConstants.spacingMd),
            if (!decode.hasDecodedContent)
              Container(
                padding: const EdgeInsets.all(AppConstants.spacingMd),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(AppConstants.radiusSm),
                ),
                child: Text(
                  UiStrings.noMorseDetectedMessage,
                  style: theme.textTheme.bodyMedium,
                ),
              )
            else ...<Widget>[
              _DecodeOutputBlock(
                label: UiStrings.morsePatternLabel,
                primaryValue: decode.formattedPattern,
                accentColor: const Color(ChartConstants.colorAccentCyan),
                monospace: true,
                onCopy: () => onCopyText(decode.formattedPattern),
              ),
              const SizedBox(height: AppConstants.spacingSm),
              LayoutBuilder(
                builder: (BuildContext context, BoxConstraints constraints) {
                  final bool sideBySide =
                      constraints.maxWidth >= AppConstants.tabletBreakpoint;
                  final Widget intlBlock = _DecodeOutputBlock(
                    label: UiStrings.internationalMorseLabel,
                    primaryValue: decode.internationalGrouped,
                    secondaryValue:
                        '${UiStrings.joinedLookupPrefix}${decode.internationalJoined}',
                    accentColor: const Color(ChartConstants.colorAccentEmerald),
                    monospace: false,
                    onCopy: () => onCopyText(decode.internationalGrouped),
                  );
                  final Widget wabunBlock = _DecodeOutputBlock(
                    label: UiStrings.wabunComposedLabel,
                    primaryValue: decode.wabunComposed,
                    secondaryValue:
                        '${UiStrings.wabunRawLabel}${UiStrings.colonSpace}${decode.wabunRawGrouped}${UiStrings.openParen}${UiStrings.joinedLookupPrefix}${decode.wabunJoined}${UiStrings.closeParen}',
                    accentColor: const Color(ChartConstants.colorAccentAmber),
                    monospace: false,
                    onCopy: () => onCopyText(decode.wabunComposed),
                  );

                  if (sideBySide) {
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Expanded(child: intlBlock),
                        const SizedBox(width: AppConstants.spacingSm),
                        Expanded(child: wabunBlock),
                      ],
                    );
                  }
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      intlBlock,
                      const SizedBox(height: AppConstants.spacingSm),
                      wabunBlock,
                    ],
                  );
                },
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildTelemetryBadges(ThemeData theme) {
    final MorseDecodeResult decode = result.decodeResult;
    final String spanValue =
        '${result.plotData.signalStartSec.toStringAsFixed(MathConstants.decimalsTwo)}${UiStrings.unitSecondsCompact}${UiStrings.dashRangeSeparator}${result.plotData.signalEndSec.toStringAsFixed(MathConstants.decimalsTwo)}${UiStrings.unitSecondsCompact}';
    final String speedValue = decode.estimatedWpm > 0.0
        ? '${decode.estimatedWpm.toStringAsFixed(MathConstants.decimalsOne)}${UiStrings.unitWpm}'
        : UiStrings.notAvailable;

    return Wrap(
      spacing: AppConstants.spacingXs,
      runSpacing: AppConstants.spacingXs,
      children: <Widget>[
        _MetricBadge(
          label: UiStrings.metricCarrier,
          value:
              '${result.carrierFrequencyHz.toStringAsFixed(MathConstants.decimalsOne)}${UiStrings.unitHz}',
        ),
        _MetricBadge(
          label: UiStrings.metricSampleRate,
          value: '${result.sampleRateHz}${UiStrings.unitHz}',
        ),
        _MetricBadge(
          label: UiStrings.metricSignalSpan,
          value: spanValue,
        ),
        _MetricBadge(
          label: UiStrings.metricEstimatedSpeed,
          value: speedValue,
        ),
        _MetricBadge(
          label: UiStrings.metricPulseCount,
          value: result.pulses.length.toString(),
        ),
        _MetricBadge(
          label: UiStrings.metricDashThreshold,
          value:
              '${decode.effectiveDashThresholdMs.toStringAsFixed(MathConstants.decimalsOne)}${UiStrings.unitMilliseconds}',
        ),
        _MetricBadge(
          label: UiStrings.metricCharGap,
          value:
              '${decode.effectiveCharGapMs.toStringAsFixed(MathConstants.decimalsOne)}${UiStrings.unitMilliseconds}',
        ),
      ],
    );
  }
}

class _MetricBadge extends StatelessWidget {
  const _MetricBadge({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppConstants.spacingSm,
        vertical: AppConstants.spacingXxs,
      ),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(AppConstants.radiusSm),
        border: Border.all(
          color: theme.colorScheme.outline,
          width: AppConstants.borderWidthThin,
        ),
      ),
      child: Text.rich(
        TextSpan(
          children: <InlineSpan>[
            TextSpan(
              text: '$label${UiStrings.colonSpace}',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurface
                    .withValues(alpha: AppConstants.opacityMuted),
              ),
            ),
            TextSpan(
              text: value,
              style: theme.textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.w600,
                fontFamily: AppConstants.monospaceFontFamily,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DecodeOutputBlock extends StatelessWidget {
  const _DecodeOutputBlock({
    required this.label,
    required this.primaryValue,
    required this.accentColor,
    required this.monospace,
    required this.onCopy,
    this.secondaryValue,
  });

  final String label;
  final String primaryValue;
  final String? secondaryValue;
  final Color accentColor;
  final bool monospace;
  final VoidCallback onCopy;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(AppConstants.spacingSm),
      decoration: BoxDecoration(
        color: accentColor.withValues(alpha: AppConstants.opacitySubtle),
        borderRadius: BorderRadius.circular(AppConstants.radiusSm),
        border: Border.all(
          color: accentColor.withValues(alpha: AppConstants.opacityBorder),
          width: AppConstants.borderWidthThin,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  label,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: accentColor,
                    fontWeight: FontWeight.w700,
                    letterSpacing: AppConstants.letterSpacingHeader,
                  ),
                ),
              ),
              IconButton(
                onPressed: onCopy,
                icon: const Icon(Icons.copy, size: AppConstants.iconSizeSm),
                tooltip: UiStrings.copyTooltip,
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
          const SizedBox(height: AppConstants.spacingXxs),
          SelectableText(
            primaryValue,
            style: TextStyle(
              fontSize: AppConstants.fontSizeDisplay,
              fontWeight: FontWeight.w700,
              fontFamily: monospace ? AppConstants.monospaceFontFamily : null,
              letterSpacing: monospace ? AppConstants.letterSpacingMorse : 0.0,
              height: AppConstants.lineHeightRelaxed,
            ),
          ),
          if (secondaryValue != null) ...<Widget>[
            const SizedBox(height: AppConstants.spacingXxs),
            SelectableText(
              secondaryValue!,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurface
                    .withValues(alpha: AppConstants.opacityMuted),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
