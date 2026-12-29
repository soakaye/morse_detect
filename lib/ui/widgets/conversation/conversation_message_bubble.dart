import 'package:material_ui/material_ui.dart';

import '../../../constants/app_constants.dart';
import '../../../constants/chart_constants.dart';
import '../../../constants/transmit_constants.dart';
import '../../../constants/translation_constants.dart';
import '../../../constants/ui_strings.dart';
import '../../../models/abbreviation_transform_result.dart';
import '../../../models/conversation_message.dart';
import '../../../models/morse_language.dart';
import '../../../models/translation_models.dart';

/// Chat bubble presenting a received or transmitted Morse message alongside
/// decoded text, optional translations, abbreviation chips, and actions.
class ConversationMessageBubble extends StatelessWidget {
  /// Creates a [ConversationMessageBubble].
  const ConversationMessageBubble({
    super.key,
    required this.message,
    required this.onReplay,
    required this.onRetryTranslate,
    this.onInspect,
  });

  final ConversationMessage message;
  final VoidCallback onReplay;
  final VoidCallback onRetryTranslate;
  final VoidCallback? onInspect;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final bool isSent = message.direction == MessageDirection.sent;
    final Color accentColor = Color(
      isSent
          ? ChartConstants.colorAccentCyan
          : ChartConstants.colorAccentEmerald,
    );

    return Align(
      alignment: isSent ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width *
              TransmitConstants.chatBubbleMaxWidthFactor,
        ),
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: AppConstants.spacingXxs),
          padding: const EdgeInsets.all(AppConstants.spacingSm),
          decoration: BoxDecoration(
            color: accentColor.withValues(alpha: AppConstants.opacitySubtle),
            borderRadius: BorderRadius.circular(AppConstants.radiusMd),
            border: Border.all(
              color: accentColor.withValues(alpha: AppConstants.opacityBorder),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              _buildMetaHeader(theme, isSent, accentColor),
              const SizedBox(height: AppConstants.spacingXxs),
              _buildTextBody(theme, isSent),
              if (!isSent && (message.isTranslating || message.translationError != null))
                _buildTranslationStatus(theme),
              if (message.annotations.isNotEmpty) _buildAnnotations(theme),
              const SizedBox(height: AppConstants.spacingXxs),
              _buildActions(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMetaHeader(ThemeData theme, bool isSent, Color accentColor) {
    final String sourceBadge = isSent
        ? UiStrings.sourceBadgeTx
        : switch (message.source) {
            ReceiveSource.microphone => UiStrings.sourceBadgeMic,
            ReceiveSource.demo => UiStrings.sourceBadgeDemo,
            ReceiveSource.audioFile || null => UiStrings.sourceBadgeFile,
          };
    final String timeStr =
        '${message.timestamp.hour.toString().padLeft(TransmitConstants.hourMinutePadWidth, TransmitConstants.padZeroChar)}${TransmitConstants.timeColon}${message.timestamp.minute.toString().padLeft(TransmitConstants.hourMinutePadWidth, TransmitConstants.padZeroChar)}';
    final String engineLabel = message.translationEngine?.displayLabel ?? '';

    return Wrap(
      spacing: AppConstants.spacingXs,
      runSpacing: AppConstants.spacingXxs,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: <Widget>[
        Text(
          sourceBadge,
          style: theme.textTheme.labelSmall?.copyWith(
            color: accentColor,
            fontWeight: FontWeight.w700,
          ),
        ),
        Text(
          message.language.displayLabel,
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.onSurface
                .withValues(alpha: AppConstants.opacityMuted),
          ),
        ),
        if (engineLabel.isNotEmpty)
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppConstants.spacingXxs,
            ),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppConstants.radiusSm),
              border: Border.all(
                color: accentColor.withValues(alpha: AppConstants.opacityBorder),
              ),
            ),
            child: Text(
              engineLabel,
              style: theme.textTheme.labelSmall?.copyWith(color: accentColor),
            ),
          ),
        Text(
          timeStr,
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.onSurface
                .withValues(alpha: AppConstants.opacityMuted),
            fontFamily: AppConstants.monospaceFontFamily,
          ),
        ),
      ],
    );
  }

  Widget _buildTextBody(ThemeData theme, bool isSent) {
    final bool hasRxTranslation = !isSent &&
        message.translatedText != null &&
        message.translatedText!.isNotEmpty;
    final bool hasTxOriginal = isSent &&
        message.originalInputText != null &&
        message.originalInputText!.isNotEmpty &&
        message.originalInputText != message.expandedSentence;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        if (message.morsePattern.isNotEmpty)
          SelectableText(
            message.morsePattern,
            style: theme.textTheme.bodySmall?.copyWith(
              fontFamily: AppConstants.monospaceFontFamily,
              letterSpacing: AppConstants.letterSpacingHeader,
            ),
          ),
        const SizedBox(height: AppConstants.spacingXxs),
        if (hasRxTranslation) ...<Widget>[
          SelectableText(
            message.translatedText!,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: AppConstants.spacingXxs),
          SelectableText(
            message.expandedSentence,
            style: theme.textTheme.bodyMedium,
          ),
        ] else
          SelectableText(
            message.expandedSentence,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
        if (hasTxOriginal)
          SelectableText(
            '${UiStrings.originalInputPrefix}${message.originalInputText!}',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurface
                  .withValues(alpha: AppConstants.opacityMuted),
            ),
          ),
        if (message.rawText != message.expandedSentence)
          SelectableText(
            message.rawText,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurface
                  .withValues(alpha: AppConstants.opacityMuted),
            ),
          ),
      ],
    );
  }

  Widget _buildTranslationStatus(ThemeData theme) {
    if (message.isTranslating) {
      return Padding(
        padding: const EdgeInsets.only(top: AppConstants.spacingXxs),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const SizedBox(
              width: TranslationConstants.inlineSpinnerSize,
              height: TranslationConstants.inlineSpinnerSize,
              child: CircularProgressIndicator(
                strokeWidth: TranslationConstants.inlineSpinnerStrokeWidth,
              ),
            ),
            const SizedBox(width: AppConstants.spacingXxs),
            Text(UiStrings.translatingStatus, style: theme.textTheme.bodySmall),
          ],
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(top: AppConstants.spacingXxs),
      child: Wrap(
        spacing: AppConstants.spacingXs,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: <Widget>[
          Text(
            '${UiStrings.translationFailedPrefix}${message.translationError!}',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.error,
            ),
          ),
          TextButton.icon(
            onPressed: onRetryTranslate,
            icon: const Icon(Icons.refresh, size: AppConstants.iconSizeSm),
            label: const Text(UiStrings.retryTranslateButton),
          ),
        ],
      ),
    );
  }

  Widget _buildAnnotations(ThemeData theme) {
    return Padding(
      padding: const EdgeInsets.only(top: AppConstants.spacingXxs),
      child: Wrap(
        spacing: AppConstants.spacingXxs,
        runSpacing: AppConstants.spacingXxs,
        children: message.annotations
            .map(
              (AbbreviationMatch m) => Chip(
                visualDensity: VisualDensity.compact,
                label: Text(
                  '${m.code}${UiStrings.annotationArrow}${m.expansion}',
                  style: theme.textTheme.bodySmall,
                ),
              ),
            )
            .toList(growable: false),
      ),
    );
  }

  Widget _buildActions() {
    return Wrap(
      spacing: AppConstants.spacingXs,
      children: <Widget>[
        if (message.wavBytes != null)
          TextButton.icon(
            onPressed: onReplay,
            icon: const Icon(Icons.play_arrow, size: AppConstants.iconSizeSm),
            label: const Text(UiStrings.replayAudioTooltip),
          ),
        if (onInspect != null)
          TextButton.icon(
            onPressed: onInspect,
            icon: const Icon(Icons.graphic_eq, size: AppConstants.iconSizeSm),
            label: const Text(UiStrings.inspectWaveformButton),
          ),
      ],
    );
  }
}
