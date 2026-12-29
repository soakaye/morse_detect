import 'package:material_ui/material_ui.dart';

import '../../../constants/app_constants.dart';
import '../../../constants/ui_strings.dart';
import '../../../models/abbreviation_entry.dart';
import '../../../models/morse_block_result.dart';
import '../../../models/morse_language.dart';
import '../../../services/morse/abbreviation_service.dart';

/// Displays combined expanded English and Japanese transcripts across blocks.
class CombinedBlocksSummary extends StatelessWidget {
  /// Creates a [CombinedBlocksSummary].
  const CombinedBlocksSummary({
    super.key,
    required this.blocks,
    required this.abbreviations,
    required this.onCopyText,
  });

  /// Extracted Morse blocks contributing to the combined transcript.
  final List<MorseBlockResult> blocks;

  /// Active abbreviation definitions used for expansion.
  final List<AbbreviationEntry> abbreviations;

  /// Invoked when the user copies combined English or Japanese text.
  final ValueChanged<String> onCopyText;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final String combinedEn = _combineExpanded(MorseLanguage.english);
    final String combinedJa = _combineExpanded(MorseLanguage.japanese);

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
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            UiStrings.allBlocksSummaryTitle,
            style: theme.textTheme.labelMedium?.copyWith(
              fontWeight: FontWeight.w600,
              color: theme.colorScheme.primary,
            ),
          ),
          const SizedBox(height: AppConstants.spacingXs),
          if (combinedEn.isNotEmpty)
            _SummaryRow(
              label: UiStrings.expandedEnglishLabel,
              value: combinedEn,
              tooltip: UiStrings.copyCombinedEnglishTooltip,
              onCopy: () => onCopyText(combinedEn),
            ),
          if (combinedEn.isNotEmpty && combinedJa.isNotEmpty)
            const SizedBox(height: AppConstants.spacingXxs),
          if (combinedJa.isNotEmpty)
            _SummaryRow(
              label: UiStrings.expandedJapaneseLabel,
              value: combinedJa,
              tooltip: UiStrings.copyCombinedJapaneseTooltip,
              onCopy: () => onCopyText(combinedJa),
            ),
        ],
      ),
    );
  }

  String _combineExpanded(MorseLanguage language) {
    return blocks
        .map(
          (MorseBlockResult b) => AbbreviationService.expand(
            text: language == MorseLanguage.english
                ? b.decodeResult.internationalGrouped
                : b.decodeResult.wabunComposed,
            language: language,
            entries: abbreviations,
          ).expandedSentence,
        )
        .where((String line) => line.isNotEmpty)
        .join(UiStrings.newlineSeparator);
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({
    required this.label,
    required this.value,
    required this.tooltip,
    required this.onCopy,
  });

  final String label;
  final String value;
  final String tooltip;
  final VoidCallback onCopy;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                label,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.onSurface
                      .withValues(alpha: AppConstants.opacityMuted),
                ),
              ),
              SelectableText(
                value,
                style: theme.textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
        IconButton(
          onPressed: onCopy,
          icon: const Icon(Icons.copy, size: AppConstants.iconSizeSm),
          tooltip: tooltip,
          visualDensity: VisualDensity.compact,
        ),
      ],
    );
  }
}
