import 'package:material_ui/material_ui.dart';

import '../../../constants/app_constants.dart';
import '../../../constants/transmit_constants.dart';
import '../../../constants/translation_constants.dart';
import '../../../constants/ui_strings.dart';
import '../../../models/morse_language.dart';
import '../../../models/translation_models.dart';
import '../../../services/audio/demo_morse_synthesizer.dart';
import '../../../services/audio/morse_transmitter.dart';
import '../../theme/app_l10n.dart';

/// Outgoing message composer with RX capture buttons, optional translation
/// preview editor, Wabun Kana conversion action, and primary TX button.
class ConversationComposer extends StatelessWidget {
  /// Creates a [ConversationComposer].
  const ConversationComposer({
    super.key,
    required this.language,
    required this.isTranslationPairActive,
    required this.autoSendTranslatedTx,
    required this.isRecording,
    required this.isTranslatingTx,
    required this.hasTxPreview,
    required this.visualState,
    required this.composerController,
    required this.txPreviewController,
    required this.txPreviewEngine,
    required this.txPreviewUnencodableChars,
    required this.demoOptions,
    required this.onToggleMic,
    required this.onReceiveFile,
    required this.onReceiveDemoSample,
    required this.onTranslateTxPreview,
    required this.onClearTxPreview,
    required this.onTxPreviewChanged,
    required this.onSendMessage,
    required this.onStopTransmit,
  });

  final MorseLanguage language;
  final bool isTranslationPairActive;
  final bool autoSendTranslatedTx;
  final bool isRecording;
  final bool isTranslatingTx;
  final bool hasTxPreview;
  final TransmitVisualState visualState;
  final TextEditingController composerController;
  final TextEditingController txPreviewController;
  final TranslationEngine? txPreviewEngine;
  final List<String> txPreviewUnencodableChars;
  final List<DemoSampleOption> demoOptions;
  final VoidCallback onToggleMic;
  final VoidCallback onReceiveFile;
  final ValueChanged<DemoSampleOption>? onReceiveDemoSample;
  final VoidCallback onTranslateTxPreview;
  final VoidCallback onClearTxPreview;
  final ValueChanged<String> onTxPreviewChanged;
  final VoidCallback onSendMessage;
  final VoidCallback onStopTransmit;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final bool needsPreview =
        isTranslationPairActive && !autoSendTranslatedTx && !hasTxPreview;
    final bool showConvertKana = language == MorseLanguage.japanese &&
        !isTranslationPairActive &&
        !hasTxPreview;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppConstants.spacingSm),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            if (hasTxPreview || isTranslatingTx)
              _TxPreviewPanel(
                isTranslatingTx: isTranslatingTx,
                txPreviewController: txPreviewController,
                txPreviewEngine: txPreviewEngine,
                unencodableChars: txPreviewUnencodableChars,
                onClear: onClearTxPreview,
                onChanged: onTxPreviewChanged,
              ),
            _buildRxActions(context, showConvertKana),
            const SizedBox(height: AppConstants.spacingXs),
            _buildInputRow(context, theme, needsPreview),
          ],
        ),
      ),
    );
  }

  Widget _buildRxActions(BuildContext context, bool showConvertKana) {
    return Wrap(
      spacing: AppConstants.spacingXs,
      runSpacing: AppConstants.spacingXs,
      children: <Widget>[
        FilledButton.tonalIcon(
          onPressed: onToggleMic,
          icon: Icon(
            isRecording ? Icons.stop : Icons.mic,
            size: AppConstants.iconSizeSm,
          ),
          label: Text(
            isRecording
                ? context.tr(UiStrings.micStopButton)
                : context.tr(UiStrings.micStartButton),
          ),
        ),
        OutlinedButton.icon(
          onPressed: isRecording ? null : onReceiveFile,
          icon: const Icon(
            Icons.audio_file_outlined,
            size: AppConstants.iconSizeSm,
          ),
          label: Text(context.tr(UiStrings.fileRxButton)),
        ),
        if (demoOptions.isNotEmpty && onReceiveDemoSample != null)
          _buildSampleRxMenu(context),
        if (showConvertKana) _buildConvertKanaButton(context),
      ],
    );
  }

  Widget _buildSampleRxMenu(BuildContext context) {
    return PopupMenuButton<DemoSampleOption>(
      enabled: !isRecording,
      tooltip: context.tr(UiStrings.sampleRxTooltip),
      onSelected: onReceiveDemoSample,
      itemBuilder: (BuildContext context) => demoOptions
          .map(
            (DemoSampleOption option) => PopupMenuItem<DemoSampleOption>(
              value: option,
              child: Text(option.label, overflow: TextOverflow.ellipsis),
            ),
          )
          .toList(growable: false),
      child: IgnorePointer(
        child: OutlinedButton.icon(
          onPressed: isRecording ? null : () {},
          icon: const Icon(
            Icons.science_outlined,
            size: AppConstants.iconSizeSm,
          ),
          label: Text(context.tr(UiStrings.sampleRxButton)),
        ),
      ),
    );
  }

  Widget _buildConvertKanaButton(BuildContext context) {
    return FilledButton.tonalIcon(
      onPressed: isTranslatingTx ? null : onTranslateTxPreview,
      icon: isTranslatingTx
          ? const _InlineSpinner()
          : const Icon(Icons.translate, size: AppConstants.iconSizeSm),
      label: Text(
        isTranslatingTx
            ? context.tr(UiStrings.convertingToKanaStatus)
            : context.tr(UiStrings.convertToKanaButton),
      ),
    );
  }

  Widget _buildInputRow(
    BuildContext context,
    ThemeData theme,
    bool needsPreview,
  ) {
    final bool transmitting = visualState.isTransmitting;
    final VoidCallback? primaryAction = transmitting
        ? onStopTransmit
        : (isTranslatingTx
            ? null
            : (needsPreview ? onTranslateTxPreview : onSendMessage));
    final Widget primaryIcon = transmitting
        ? const Icon(Icons.stop, size: AppConstants.iconSizeSm)
        : (isTranslatingTx
            ? const _InlineSpinner()
            : Icon(
                needsPreview ? Icons.translate : Icons.send,
                size: AppConstants.iconSizeSm,
              ));
    final String primaryLabel = transmitting
        ? context.tr(UiStrings.stopTransmitButton)
        : (isTranslatingTx
            ? context.tr(UiStrings.translatingStatus)
            : (needsPreview
                ? context.tr(UiStrings.translateButton)
                : context.tr(UiStrings.sendTransmitButton)));

    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: <Widget>[
        Expanded(
          child: TextField(
            controller: composerController,
            maxLines: TransmitConstants.chatComposerMaxLinesInt,
            minLines: 1,
            onSubmitted: (_) {
              if (composerController.value.isComposingRangeValid ||
                  transmitting ||
                  isTranslatingTx) {
                return;
              }
              if (needsPreview) {
                onTranslateTxPreview();
              } else {
                onSendMessage();
              }
            },
            decoration: InputDecoration(
              hintText: context.tr(UiStrings.conversationComposerHint),
            ),
          ),
        ),
        const SizedBox(width: AppConstants.spacingXs),
        FilledButton.icon(
          onPressed: primaryAction,
          icon: primaryIcon,
          label: Text(primaryLabel),
        ),
      ],
    );
  }
}

class _TxPreviewPanel extends StatelessWidget {
  const _TxPreviewPanel({
    required this.isTranslatingTx,
    required this.txPreviewController,
    required this.txPreviewEngine,
    required this.unencodableChars,
    required this.onClear,
    required this.onChanged,
  });

  final bool isTranslatingTx;
  final TextEditingController txPreviewController;
  final TranslationEngine? txPreviewEngine;
  final List<String> unencodableChars;
  final VoidCallback onClear;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final String engineLabel = txPreviewEngine?.displayLabel ?? '';
    return Container(
      margin: const EdgeInsets.only(bottom: AppConstants.spacingXs),
      padding: const EdgeInsets.all(AppConstants.spacingXs),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(AppConstants.radiusSm),
        border: Border.all(
          color: theme.colorScheme.outline
              .withValues(alpha: AppConstants.opacityBorder),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _buildHeader(context, theme, engineLabel),
          if (isTranslatingTx)
            Padding(
              padding: const EdgeInsets.symmetric(
                vertical: AppConstants.spacingXs,
              ),
              child: Row(
                children: <Widget>[
                  const _InlineSpinner(),
                  const SizedBox(width: AppConstants.spacingXs),
                  Text(context.tr(UiStrings.translatingStatus)),
                ],
              ),
            )
          else ...<Widget>[
            TextField(
              controller: txPreviewController,
              minLines: TranslationConstants.txPreviewMinLines,
              maxLines: TranslationConstants.txPreviewMaxLines,
              onChanged: onChanged,
              decoration: const InputDecoration(isDense: true),
            ),
            if (unencodableChars.isNotEmpty) _buildWarning(theme),
          ],
        ],
      ),
    );
  }

  Widget _buildHeader(
    BuildContext context,
    ThemeData theme,
    String engineLabel,
  ) {
    return Row(
      children: <Widget>[
        Expanded(
          child: Wrap(
            spacing: AppConstants.spacingXs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              Text(
                context.tr(UiStrings.txPreviewLabel),
                style: theme.textTheme.labelSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (engineLabel.isNotEmpty)
                Chip(
                  visualDensity: VisualDensity.compact,
                  label: Text(engineLabel, style: theme.textTheme.labelSmall),
                ),
            ],
          ),
        ),
        IconButton(
          onPressed: onClear,
          icon: const Icon(Icons.close, size: AppConstants.iconSizeSm),
          tooltip: context.tr(UiStrings.clearPreviewTooltip),
          visualDensity: VisualDensity.compact,
        ),
      ],
    );
  }

  Widget _buildWarning(ThemeData theme) {
    return Padding(
      padding: const EdgeInsets.only(top: AppConstants.spacingXxs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Icon(
            Icons.warning_amber_rounded,
            size: AppConstants.iconSizeSm,
            color: Color(TransmitConstants.colorLampLit),
          ),
          const SizedBox(width: AppConstants.spacingXxs),
          Expanded(
            child: Text(
              '${UiStrings.wabunKanjiWarningPrefix}${unencodableChars.join(', ')}',
              style: theme.textTheme.bodySmall?.copyWith(
                color: const Color(TransmitConstants.colorLampLit),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _InlineSpinner extends StatelessWidget {
  const _InlineSpinner();

  @override
  Widget build(BuildContext context) {
    return const SizedBox(
      width: TranslationConstants.inlineSpinnerSize,
      height: TranslationConstants.inlineSpinnerSize,
      child: CircularProgressIndicator(
        strokeWidth: TranslationConstants.inlineSpinnerStrokeWidth,
      ),
    );
  }
}
