import 'package:material_ui/material_ui.dart';

import '../../../constants/app_constants.dart';
import '../../../constants/chart_constants.dart';
import '../../../constants/transmit_constants.dart';
import '../../../constants/translation_constants.dart';
import '../../../constants/ui_strings.dart';
import '../../../models/morse_language.dart';
import '../../../models/translation_language.dart';
import '../../../services/audio/morse_transmitter.dart';
import '../../theme/app_l10n.dart';
import '../signal_lamp_widget.dart';

/// Top toolbar of the Conversation tab controlling Morse language, user
/// translation language, offline models, options, and history clearing.
class ConversationToolbar extends StatelessWidget {
  /// Creates a [ConversationToolbar].
  const ConversationToolbar({
    super.key,
    required this.language,
    required this.userLanguage,
    required this.supportsOfflineModels,
    required this.hasMessages,
    required this.onLanguageChanged,
    required this.onUserLanguageChanged,
    required this.onManageOfflineModels,
    required this.onOpenOptions,
    required this.onClearHistory,
  });

  final MorseLanguage language;
  final TranslationLanguage userLanguage;
  final bool supportsOfflineModels;
  final bool hasMessages;
  final ValueChanged<MorseLanguage> onLanguageChanged;
  final ValueChanged<TranslationLanguage> onUserLanguageChanged;
  final VoidCallback onManageOfflineModels;
  final VoidCallback onOpenOptions;
  final VoidCallback onClearHistory;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppConstants.spacingSm,
          vertical: AppConstants.spacingXs,
        ),
        child: Wrap(
          spacing: AppConstants.spacingSm,
          runSpacing: AppConstants.spacingXs,
          crossAxisAlignment: WrapCrossAlignment.center,
          alignment: WrapAlignment.spaceBetween,
          children: <Widget>[
            _buildLanguageSelectors(context, theme),
            _buildActionButtons(context),
          ],
        ),
      ),
    );
  }

  Widget _buildLanguageSelectors(BuildContext context, ThemeData theme) {
    return Wrap(
      spacing: AppConstants.spacingXs,
      runSpacing: AppConstants.spacingXs,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: <Widget>[
        SegmentedButton<MorseLanguage>(
          segments: <ButtonSegment<MorseLanguage>>[
            ButtonSegment<MorseLanguage>(
              value: MorseLanguage.english,
              label: Text(context.tr(UiStrings.languageEnglish)),
            ),
            ButtonSegment<MorseLanguage>(
              value: MorseLanguage.japanese,
              label: Text(context.tr(UiStrings.languageJapanese)),
            ),
          ],
          selected: <MorseLanguage>{language},
          onSelectionChanged: (Set<MorseLanguage> selected) {
            if (selected.isNotEmpty) {
              onLanguageChanged(selected.first);
            }
          },
        ),
        Icon(
          Icons.swap_horiz,
          size: AppConstants.iconSizeSm,
          color: theme.colorScheme.onSurfaceVariant,
        ),
        ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: TranslationConstants.languageDropdownMaxWidth,
          ),
          child: InputDecorator(
            decoration: InputDecoration(
              labelText: context.tr(UiStrings.myLanguageLabel),
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: AppConstants.spacingXs,
                vertical: AppConstants.spacingXxs,
              ),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<TranslationLanguage>(
                isExpanded: true,
                isDense: true,
                value: userLanguage,
                items: TranslationLanguage.values
                    .map(
                      (TranslationLanguage lang) =>
                          DropdownMenuItem<TranslationLanguage>(
                        value: lang,
                        child: Text(
                          lang.displayLabel,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    )
                    .toList(growable: false),
                onChanged: (TranslationLanguage? next) {
                  if (next != null) {
                    onUserLanguageChanged(next);
                  }
                },
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildActionButtons(BuildContext context) {
    return Wrap(
      spacing: AppConstants.spacingXs,
      runSpacing: AppConstants.spacingXxs,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: <Widget>[
        if (supportsOfflineModels)
          OutlinedButton.icon(
            onPressed: onManageOfflineModels,
            icon: const Icon(
              Icons.download_for_offline_outlined,
              size: AppConstants.iconSizeSm,
            ),
            label: Text(context.tr(UiStrings.offlineModelsButton)),
          ),
        IconButton(
          onPressed: onOpenOptions,
          icon: const Icon(Icons.tune),
          tooltip: context.tr(UiStrings.conversationOptionsTooltip),
        ),
        IconButton(
          onPressed: hasMessages ? onClearHistory : null,
          icon: const Icon(Icons.delete_outline),
          tooltip: context.tr(UiStrings.clearConversationTooltip),
        ),
      ],
    );
  }
}

/// Compact live status banner shown while capturing microphone RX or sending TX.
class ConversationLiveStatusStrip extends StatelessWidget {
  /// Creates a [ConversationLiveStatusStrip].
  const ConversationLiveStatusStrip({
    super.key,
    required this.isRecording,
    required this.silenceTimeoutSec,
    required this.micLevel,
    required this.visualState,
    required this.onStopTransmit,
  });

  final bool isRecording;
  final double silenceTimeoutSec;
  final double micLevel;
  final TransmitVisualState visualState;
  final VoidCallback onStopTransmit;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppConstants.spacingXs),
      child: Card(
        color: theme.colorScheme.surfaceContainerHighest,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppConstants.spacingSm,
            vertical: AppConstants.spacingXs,
          ),
          child: Row(
            children: <Widget>[
              if (isRecording) ...<Widget>[
                const Icon(
                  Icons.mic,
                  color: Color(ChartConstants.colorAccentRed),
                  size: AppConstants.iconSizeMd,
                ),
                const SizedBox(width: AppConstants.spacingXs),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        '${UiStrings.recordingStatusPrefix}${silenceTimeoutSec.toStringAsFixed(1)}${UiStrings.unitSecondsCompact}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: AppConstants.spacingXxs),
                      LinearProgressIndicator(
                        value: micLevel,
                        minHeight: TransmitConstants.lampProgressHeight,
                      ),
                    ],
                  ),
                ),
              ] else ...<Widget>[
                SignalLampWidget(visualState: visualState, compact: true),
                const SizedBox(width: AppConstants.spacingXs),
                Expanded(
                  child: MorseSignalProgressBar(visualState: visualState),
                ),
                const SizedBox(width: AppConstants.spacingXs),
                TextButton(
                  onPressed: onStopTransmit,
                  child: Text(context.tr(UiStrings.stopTransmitButton)),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Placeholder displayed when the QSO conversation timeline has no messages.
class ConversationEmptyState extends StatelessWidget {
  /// Creates a [ConversationEmptyState].
  const ConversationEmptyState({super.key});

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppConstants.spacingLg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(
              Icons.forum_outlined,
              size: AppConstants.iconSizeLg,
              color: theme.colorScheme.primary,
            ),
            const SizedBox(height: AppConstants.spacingSm),
            Text(
              context.tr(UiStrings.conversationEmptyTitle),
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: AppConstants.spacingXxs),
            Text(
              context.tr(UiStrings.conversationEmptyDescription),
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurface
                    .withValues(alpha: AppConstants.opacityMuted),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
