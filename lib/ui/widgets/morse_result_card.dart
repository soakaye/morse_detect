import 'package:material_ui/material_ui.dart';

import '../../constants/app_constants.dart';
import '../../constants/chart_constants.dart';
import '../../constants/math_constants.dart';
import '../../constants/transmit_constants.dart';
import '../../constants/ui_strings.dart';
import '../../models/abbreviation_transform_result.dart';
import '../../models/morse_block_result.dart';
import '../../models/morse_decode_result.dart';
import '../theme/app_l10n.dart';

/// Filter controlling which decoded language outputs are visible.
enum ResultDisplayFilter {
  /// Show both International and Japanese Wabun outputs.
  both,

  /// Show only International (English) output.
  english,

  /// Show only Japanese Wabun output.
  japanese,
}

/// Displays detected Morse patterns alongside International and Japanese Wabun
/// decoded text, expanded sentences with abbreviation annotations, telemetry
/// badges, and copy-to-clipboard actions for a single extracted block.
class MorseResultCard extends StatefulWidget {
  /// Creates a [MorseResultCard].
  const MorseResultCard({
    super.key,
    required this.block,
    required this.sampleRateHz,
    required this.onCopyText,
    this.totalBlockCount = 1,
    this.englishExpansion,
    this.japaneseExpansion,
  });

  final MorseBlockResult block;
  final int sampleRateHz;
  final int totalBlockCount;
  final ValueChanged<String> onCopyText;
  final TextExpansionResult? englishExpansion;
  final TextExpansionResult? japaneseExpansion;

  @override
  State<MorseResultCard> createState() => _MorseResultCardState();
}

class _MorseResultCardState extends State<MorseResultCard> {
  ResultDisplayFilter _displayFilter = ResultDisplayFilter.both;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final MorseBlockResult block = widget.block;
    final MorseDecodeResult decode = block.decodeResult;
    final bool showEn = _displayFilter != ResultDisplayFilter.japanese;
    final bool showJa = _displayFilter != ResultDisplayFilter.english;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppConstants.spacingMd),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Wrap(
              spacing: AppConstants.spacingXs,
              runSpacing: AppConstants.spacingXs,
              crossAxisAlignment: WrapCrossAlignment.center,
              alignment: WrapAlignment.spaceBetween,
              children: <Widget>[
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Icon(
                      Icons.translate,
                      size: AppConstants.iconSizeMd,
                      color: theme.colorScheme.primary,
                    ),
                    const SizedBox(width: AppConstants.spacingXs),
                    Text(
                      context.tr(UiStrings.decodedResultsHeader),
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (widget.totalBlockCount > 1) ...<Widget>[
                      const SizedBox(width: AppConstants.spacingXs),
                      Chip(
                        visualDensity: VisualDensity.compact,
                        label: Text(
                          '${UiStrings.blockLabelPrefix}${block.blockIndex + 1}${UiStrings.blockOfSeparator}${widget.totalBlockCount}',
                          style: theme.textTheme.labelSmall?.copyWith(
                            fontFamily: AppConstants.monospaceFontFamily,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                if (decode.hasDecodedContent)
                  SegmentedButton<ResultDisplayFilter>(
                    style: const ButtonStyle(
                      visualDensity: VisualDensity.compact,
                    ),
                    segments: <ButtonSegment<ResultDisplayFilter>>[
                      ButtonSegment<ResultDisplayFilter>(
                        value: ResultDisplayFilter.both,
                        label: Text(context.tr(UiStrings.resultViewBoth)),
                      ),
                      ButtonSegment<ResultDisplayFilter>(
                        value: ResultDisplayFilter.english,
                        label: Text(
                          TransmitConstants.languageKeyEnglish.toUpperCase(),
                        ),
                      ),
                      ButtonSegment<ResultDisplayFilter>(
                        value: ResultDisplayFilter.japanese,
                        label: Text(
                          TransmitConstants.languageKeyJapanese.toUpperCase(),
                        ),
                      ),
                    ],
                    selected: <ResultDisplayFilter>{_displayFilter},
                    onSelectionChanged: (Set<ResultDisplayFilter> sel) {
                      if (sel.isNotEmpty) {
                        setState(() {
                          _displayFilter = sel.first;
                        });
                      }
                    },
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
                  context.tr(UiStrings.noMorseDetectedMessage),
                  style: theme.textTheme.bodyMedium,
                ),
              )
            else ...<Widget>[
              _DecodeOutputBlock(
                label: context.tr(UiStrings.morsePatternLabel),
                primaryValue: decode.formattedPattern,
                accentColor: const Color(ChartConstants.colorAccentCyan),
                monospace: true,
                onCopy: () => widget.onCopyText(decode.formattedPattern),
              ),
              const SizedBox(height: AppConstants.spacingSm),
              LayoutBuilder(
                builder: (BuildContext context, BoxConstraints constraints) {
                  final bool sideBySide =
                      constraints.maxWidth >= AppConstants.tabletBreakpoint;
                  final List<Widget> outputBlocks = <Widget>[
                    if (showEn)
                      _DecodeOutputBlock(
                        label: context.tr(UiStrings.internationalMorseLabel),
                        primaryValue: decode.internationalGrouped,
                        secondaryValue:
                            '${UiStrings.joinedLookupPrefix}${decode.internationalJoined}',
                        accentColor:
                            const Color(ChartConstants.colorAccentEmerald),
                        monospace: false,
                        onCopy: () =>
                            widget.onCopyText(decode.internationalGrouped),
                      ),
                    if (showJa)
                      _DecodeOutputBlock(
                        label: context.tr(UiStrings.wabunComposedLabel),
                        primaryValue: decode.wabunComposed,
                        secondaryValue:
                            '${context.tr(UiStrings.wabunRawLabel)}${UiStrings.colonSpace}${decode.wabunRawGrouped} (${UiStrings.joinedLookupPrefix}${decode.wabunJoined})',
                        accentColor:
                            const Color(ChartConstants.colorAccentAmber),
                        monospace: false,
                        onCopy: () => widget.onCopyText(decode.wabunComposed),
                      ),
                  ];

                  if (sideBySide && outputBlocks.length == 2) {
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Expanded(child: outputBlocks[0]),
                        const SizedBox(width: AppConstants.spacingSm),
                        Expanded(child: outputBlocks[1]),
                      ],
                    );
                  }
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      for (int i = 0; i < outputBlocks.length; i++) ...<Widget>[
                        if (i > 0) const SizedBox(height: AppConstants.spacingSm),
                        outputBlocks[i],
                      ],
                    ],
                  );
                },
              ),
              if ((showEn && widget.englishExpansion != null) ||
                  (showJa && widget.japaneseExpansion != null)) ...<Widget>[
                const SizedBox(height: AppConstants.spacingSm),
                LayoutBuilder(
                  builder: (BuildContext context, BoxConstraints constraints) {
                    final bool sideBySide =
                        constraints.maxWidth >= AppConstants.tabletBreakpoint;
                    final List<Widget> blocks = <Widget>[
                      if (showEn && widget.englishExpansion != null)
                        _ExpansionBlock(
                          label: context.tr(UiStrings.expandedEnglishLabel),
                          result: widget.englishExpansion!,
                          accentColor:
                              const Color(ChartConstants.colorAccentEmerald),
                          onCopy: () => widget.onCopyText(
                            widget.englishExpansion!.expandedSentence,
                          ),
                        ),
                      if (showJa && widget.japaneseExpansion != null)
                        _ExpansionBlock(
                          label: context.tr(UiStrings.expandedJapaneseLabel),
                          result: widget.japaneseExpansion!,
                          accentColor:
                              const Color(ChartConstants.colorAccentAmber),
                          onCopy: () => widget.onCopyText(
                            widget.japaneseExpansion!.expandedSentence,
                          ),
                        ),
                    ];
                    if (sideBySide && blocks.length == 2) {
                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Expanded(child: blocks[0]),
                          const SizedBox(width: AppConstants.spacingSm),
                          Expanded(child: blocks[1]),
                        ],
                      );
                    }
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        for (int i = 0; i < blocks.length; i++) ...<Widget>[
                          if (i > 0)
                            const SizedBox(height: AppConstants.spacingSm),
                          blocks[i],
                        ],
                      ],
                    );
                  },
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildTelemetryBadges(ThemeData theme) {
    final MorseBlockResult block = widget.block;
    final int sampleRateHz = widget.sampleRateHz;
    final MorseDecodeResult decode = block.decodeResult;
    final String spanValue =
        '${block.plotData.signalStartSec.toStringAsFixed(MathConstants.decimalsTwo)}${UiStrings.unitSecondsCompact}${UiStrings.dashRangeSeparator}${block.plotData.signalEndSec.toStringAsFixed(MathConstants.decimalsTwo)}${UiStrings.unitSecondsCompact}';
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
              '${block.carrierFrequencyHz.toStringAsFixed(MathConstants.decimalsOne)}${UiStrings.unitHz}',
        ),
        _MetricBadge(
          label: UiStrings.metricSampleRate,
          value: '$sampleRateHz${UiStrings.unitHz}',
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
          value: block.pulses.length.toString(),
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

class _ExpansionBlock extends StatelessWidget {
  const _ExpansionBlock({
    required this.label,
    required this.result,
    required this.accentColor,
    required this.onCopy,
  });

  final String label;
  final TextExpansionResult result;
  final Color accentColor;
  final VoidCallback onCopy;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(AppConstants.spacingSm),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(AppConstants.radiusSm),
        border: Border.all(
          color: theme.colorScheme.outline,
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
          SelectableText(
            result.expandedSentence,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w600,
              height: AppConstants.lineHeightRelaxed,
            ),
          ),
          if (result.hasMatches) ...<Widget>[
            const SizedBox(height: AppConstants.spacingXs),
            Wrap(
              spacing: AppConstants.spacingXxs,
              runSpacing: AppConstants.spacingXxs,
              children: result.matches.map((AbbreviationMatch match) {
                return Chip(
                  visualDensity: VisualDensity.compact,
                  label: Text(
                    '${match.code}${UiStrings.annotationArrow}${match.expansion}',
                    style: theme.textTheme.bodySmall,
                  ),
                );
              }).toList(growable: false),
            ),
          ],
        ],
      ),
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
