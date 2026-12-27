import 'package:material_ui/material_ui.dart';

import '../../constants/app_constants.dart';
import '../../constants/chart_constants.dart';
import '../../constants/math_constants.dart';
import '../../constants/transmit_constants.dart';
import '../../constants/translation_constants.dart';
import '../../constants/ui_strings.dart';
import '../../models/abbreviation_transform_result.dart';
import '../../models/analysis_result.dart';
import '../../models/conversation_message.dart';
import '../../models/morse_language.dart';
import '../../models/translation_language.dart';
import '../../models/translation_models.dart';
import '../../services/audio/demo_morse_synthesizer.dart';
import '../../services/audio/morse_transmitter.dart';
import 'signal_lamp_widget.dart';

/// Two-way QSO Morse conversation tab supporting hybrid microphone RX, audio
/// file RX, English/Japanese switching, abbreviation expansion, bidirectional
/// multilingual translation, and CW TX.
class ConversationTab extends StatelessWidget {
  /// Creates a [ConversationTab].
  const ConversationTab({
    super.key,
    required this.messages,
    required this.language,
    required this.userLanguage,
    required this.autoAbbreviate,
    required this.autoCommitSilence,
    required this.autoSendTranslatedTx,
    required this.supportsOfflineModels,
    required this.silenceTimeoutSec,
    required this.isRecording,
    required this.isTranslatingTx,
    required this.hasTxPreview,
    required this.micLevel,
    required this.visualState,
    required this.composerController,
    required this.txPreviewController,
    required this.txPreviewEngine,
    required this.txPreviewUnencodableChars,
    required this.onLanguageChanged,
    required this.onUserLanguageChanged,
    required this.onAutoAbbreviateChanged,
    required this.onAutoCommitChanged,
    required this.onAutoSendTranslatedTxChanged,
    required this.onManageOfflineModels,
    required this.onTranslateTxPreview,
    required this.onClearTxPreview,
    required this.onTxPreviewChanged,
    required this.onRetryReceiveTranslation,
    required this.onToggleMic,
    required this.onReceiveFile,
    required this.onSendMessage,
    required this.onStopTransmit,
    required this.onReplayMessage,
    required this.onInspectWaveform,
    required this.onClearHistory,
    this.demoOptions = const <DemoSampleOption>[],
    this.onReceiveDemoSample,
  });

  /// Ordered QSO message history.
  final List<ConversationMessage> messages;

  /// Active Morse language mode for both RX expansion and TX encoding.
  final MorseLanguage language;

  /// Active user translation language (`off` disables translation).
  final TranslationLanguage userLanguage;

  /// Whether TX phrases auto-compress into CW abbreviations.
  final bool autoAbbreviate;

  /// Whether hybrid microphone RX auto-commits after trailing silence.
  final bool autoCommitSilence;

  /// Whether Send TX translates and transmits immediately without previewing.
  final bool autoSendTranslatedTx;

  /// Whether the active platform supports offline ML Kit models.
  final bool supportsOfflineModels;

  /// Configured trailing silence duration before auto-commit in seconds.
  final double silenceTimeoutSec;

  /// Whether microphone recording is currently active.
  final bool isRecording;

  /// Whether a TX translation preview request is currently in flight.
  final bool isTranslatingTx;

  /// Whether the editable TX translation preview panel is visible.
  final bool hasTxPreview;

  /// Normalized live microphone RMS level (0.0 to 1.0).
  final double micLevel;

  /// Live transmission lamp/progress state.
  final TransmitVisualState visualState;

  /// Text controller for outgoing conversation messages.
  final TextEditingController composerController;

  /// Text controller for the editable translated CW preview.
  final TextEditingController txPreviewController;

  /// Engine that generated the active TX preview.
  final TranslationEngine? txPreviewEngine;

  /// Unencodable Wabun characters detected inside [txPreviewController].
  final List<String> txPreviewUnencodableChars;

  /// Called when switching between English and Japanese Morse modes.
  final ValueChanged<MorseLanguage> onLanguageChanged;

  /// Called when changing the user's translation language.
  final ValueChanged<TranslationLanguage> onUserLanguageChanged;

  /// Called when toggling auto-abbreviation.
  final ValueChanged<bool> onAutoAbbreviateChanged;

  /// Called when toggling silence auto-commit.
  final ValueChanged<bool> onAutoCommitChanged;

  /// Called when toggling auto-send for translated TX.
  final ValueChanged<bool> onAutoSendTranslatedTxChanged;

  /// Opens the offline ML Kit model management dialog.
  final VoidCallback onManageOfflineModels;

  /// Translates the composer input into the editable TX preview.
  final VoidCallback onTranslateTxPreview;

  /// Clears and hides the TX translation preview.
  final VoidCallback onClearTxPreview;

  /// Called when the user edits the TX preview text manually.
  final ValueChanged<String> onTxPreviewChanged;

  /// Retries translation for a failed RX message bubble.
  final ValueChanged<ConversationMessage> onRetryReceiveTranslation;

  /// Starts or stops microphone capture.
  final VoidCallback onToggleMic;

  /// Opens an audio file and decodes it as a received message.
  final VoidCallback onReceiveFile;

  /// Encodes, transmits, and appends the outgoing message.
  final VoidCallback onSendMessage;

  /// Stops active CW transmission.
  final VoidCallback onStopTransmit;

  /// Replays a message's WAV audio.
  final ValueChanged<ConversationMessage> onReplayMessage;

  /// Navigates to the Analyze tab loaded with an RX message's waveform block.
  final void Function(AnalysisResult result, int blockIndex) onInspectWaveform;

  /// Clears all messages in the conversation timeline.
  final VoidCallback onClearHistory;

  /// Sample RX messages available for testing in debug builds.
  final List<DemoSampleOption> demoOptions;

  /// Called when the user selects a sample RX message to decode and append.
  final ValueChanged<DemoSampleOption>? onReceiveDemoSample;

  bool get _isTranslationPairActive =>
      userLanguage.isEnabled &&
      userLanguage != TranslationLanguageX.fromMorseLanguage(language);

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.all(AppConstants.spacingSm),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: AppConstants.maxContentWidth,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              _buildToolbar(theme),
              const SizedBox(height: AppConstants.spacingXs),
              if (isRecording || visualState.isTransmitting)
                _buildLiveStatusStrip(theme),
              Expanded(
                child: Card(
                  child: messages.isEmpty
                      ? _buildEmptyState(theme)
                      : ListView.builder(
                          padding: const EdgeInsets.all(AppConstants.spacingSm),
                          itemCount: messages.length,
                          itemBuilder: (BuildContext context, int index) {
                            final ConversationMessage msg = messages[index];
                            return _MessageBubble(
                              message: msg,
                              onReplay: () => onReplayMessage(msg),
                              onRetryTranslate: () =>
                                  onRetryReceiveTranslation(msg),
                              onInspect: msg.analysisResult != null
                                  ? () => onInspectWaveform(
                                        msg.analysisResult!,
                                        msg.analysisBlockIndex,
                                      )
                                  : null,
                            );
                          },
                        ),
                ),
              ),
              const SizedBox(height: AppConstants.spacingXs),
              _buildComposer(theme),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildToolbar(ThemeData theme) {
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
            Wrap(
              spacing: AppConstants.spacingSm,
              runSpacing: AppConstants.spacingXs,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: <Widget>[
                SegmentedButton<MorseLanguage>(
                  segments: const <ButtonSegment<MorseLanguage>>[
                    ButtonSegment<MorseLanguage>(
                      value: MorseLanguage.english,
                      label: Text(UiStrings.languageEnglish),
                    ),
                    ButtonSegment<MorseLanguage>(
                      value: MorseLanguage.japanese,
                      label: Text(UiStrings.languageJapanese),
                    ),
                  ],
                  selected: <MorseLanguage>{language},
                  onSelectionChanged: (Set<MorseLanguage> selected) {
                    if (selected.isNotEmpty) {
                      onLanguageChanged(selected.first);
                    }
                  },
                ),
                ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxWidth: TranslationConstants.languageDropdownMaxWidth,
                  ),
                  child: InputDecorator(
                    decoration: const InputDecoration(
                      labelText: UiStrings.myLanguageLabel,
                      isDense: true,
                      contentPadding: EdgeInsets.symmetric(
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
            ),
            Wrap(
              spacing: AppConstants.spacingXs,
              runSpacing: AppConstants.spacingXxs,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: <Widget>[
                FilterChip(
                  label: const Text(UiStrings.autoAbbreviateLabel),
                  selected: autoAbbreviate,
                  onSelected: onAutoAbbreviateChanged,
                ),
                FilterChip(
                  label: Text(
                    '${UiStrings.silenceAutoCommitLabel}${UiStrings.openParen}${silenceTimeoutSec.toStringAsFixed(MathConstants.decimalsOne)}${UiStrings.unitSecondsCompact}${UiStrings.closeParen}',
                  ),
                  selected: autoCommitSilence,
                  onSelected: onAutoCommitChanged,
                ),
                if (userLanguage.isEnabled)
                  FilterChip(
                    label: const Text(UiStrings.autoSendTranslationLabel),
                    selected: autoSendTranslatedTx,
                    onSelected: onAutoSendTranslatedTxChanged,
                  ),
                if (supportsOfflineModels)
                  OutlinedButton.icon(
                    onPressed: onManageOfflineModels,
                    icon: const Icon(
                      Icons.download_for_offline_outlined,
                      size: AppConstants.iconSizeSm,
                    ),
                    label: const Text(UiStrings.offlineModelsButton),
                  ),
                IconButton(
                  onPressed: messages.isEmpty ? null : onClearHistory,
                  icon: const Icon(Icons.delete_outline),
                  tooltip: UiStrings.clearConversationTooltip,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLiveStatusStrip(ThemeData theme) {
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
                        '${UiStrings.recordingStatusPrefix}${silenceTimeoutSec.toStringAsFixed(MathConstants.decimalsOne)}${UiStrings.unitSecondsCompact}',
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
                  child: const Text(UiStrings.stopTransmitButton),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState(ThemeData theme) {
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
              UiStrings.conversationEmptyTitle,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: AppConstants.spacingXxs),
            Text(
              UiStrings.conversationEmptyDescription,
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

  Widget _buildTxPreviewPanel(ThemeData theme) {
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
          Row(
            children: <Widget>[
              Expanded(
                child: Wrap(
                  spacing: AppConstants.spacingXs,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: <Widget>[
                    Text(
                      UiStrings.txPreviewLabel,
                      style: theme.textTheme.labelSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (engineLabel.isNotEmpty)
                      Chip(
                        visualDensity: VisualDensity.compact,
                        label: Text(
                          engineLabel,
                          style: theme.textTheme.labelSmall,
                        ),
                      ),
                  ],
                ),
              ),
              IconButton(
                onPressed: onClearTxPreview,
                icon: const Icon(Icons.close, size: AppConstants.iconSizeSm),
                tooltip: UiStrings.clearPreviewTooltip,
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
          if (isTranslatingTx)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: AppConstants.spacingXs),
              child: Row(
                children: <Widget>[
                  SizedBox(
                    width: TranslationConstants.inlineSpinnerSize,
                    height: TranslationConstants.inlineSpinnerSize,
                    child: CircularProgressIndicator(
                      strokeWidth:
                          TranslationConstants.inlineSpinnerStrokeWidth,
                    ),
                  ),
                  SizedBox(width: AppConstants.spacingXs),
                  Text(UiStrings.translatingStatus),
                ],
              ),
            )
          else ...<Widget>[
            TextField(
              controller: txPreviewController,
              minLines: TranslationConstants.txPreviewMinLines,
              maxLines: TranslationConstants.txPreviewMaxLines,
              onChanged: onTxPreviewChanged,
              decoration: const InputDecoration(
                isDense: true,
              ),
            ),
            if (txPreviewUnencodableChars.isNotEmpty) ...<Widget>[
              const SizedBox(height: AppConstants.spacingXxs),
              Row(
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
                      '${UiStrings.wabunKanjiWarningPrefix}${txPreviewUnencodableChars.join(TranslationConstants.listSeparatorCommaSpace)}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: const Color(TransmitConstants.colorLampLit),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ],
      ),
    );
  }

  Widget _buildComposer(ThemeData theme) {
    final bool needsTranslationPreview =
        _isTranslationPairActive && !autoSendTranslatedTx && !hasTxPreview;
    final bool showConvertKanaButton = language == MorseLanguage.japanese &&
        !_isTranslationPairActive &&
        !hasTxPreview;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppConstants.spacingSm),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            if (hasTxPreview || isTranslatingTx) _buildTxPreviewPanel(theme),
            Wrap(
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
                        ? UiStrings.micStopButton
                        : UiStrings.micStartButton,
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: isRecording ? null : onReceiveFile,
                  icon: const Icon(
                    Icons.audio_file_outlined,
                    size: AppConstants.iconSizeSm,
                  ),
                  label: const Text(UiStrings.fileRxButton),
                ),
                if (demoOptions.isNotEmpty && onReceiveDemoSample != null)
                  PopupMenuButton<DemoSampleOption>(
                    enabled: !isRecording,
                    tooltip: UiStrings.sampleRxTooltip,
                    onSelected: onReceiveDemoSample,
                    itemBuilder: (BuildContext context) => demoOptions
                        .map(
                          (DemoSampleOption option) =>
                              PopupMenuItem<DemoSampleOption>(
                            value: option,
                            child: Text(
                              option.label,
                              overflow: TextOverflow.ellipsis,
                            ),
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
                        label: const Text(UiStrings.sampleRxButton),
                      ),
                    ),
                  ),
                if (showConvertKanaButton)
                  FilledButton.tonalIcon(
                    onPressed: isTranslatingTx ? null : onTranslateTxPreview,
                    icon: isTranslatingTx
                        ? const SizedBox(
                            width: TranslationConstants.inlineSpinnerSize,
                            height: TranslationConstants.inlineSpinnerSize,
                            child: CircularProgressIndicator(
                              strokeWidth:
                                  TranslationConstants.inlineSpinnerStrokeWidth,
                            ),
                          )
                        : const Icon(
                            Icons.translate,
                            size: AppConstants.iconSizeSm,
                          ),
                    label: Text(
                      isTranslatingTx
                          ? UiStrings.convertingToKanaStatus
                          : UiStrings.convertToKanaButton,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: AppConstants.spacingXs),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: <Widget>[
                Expanded(
                  child: TextField(
                    controller: composerController,
                    maxLines: TransmitConstants.chatComposerMaxLinesInt,
                    minLines: MathConstants.intOne,
                    onSubmitted: (_) {
                      if (composerController.value.isComposingRangeValid ||
                          visualState.isTransmitting ||
                          isTranslatingTx) {
                        return;
                      }
                      if (needsTranslationPreview) {
                        onTranslateTxPreview();
                      } else {
                        onSendMessage();
                      }
                    },
                    decoration: const InputDecoration(
                      hintText: UiStrings.conversationComposerHint,
                    ),
                  ),
                ),
                const SizedBox(width: AppConstants.spacingXs),
                FilledButton.icon(
                  onPressed: visualState.isTransmitting
                      ? onStopTransmit
                      : (isTranslatingTx
                          ? null
                          : (needsTranslationPreview
                              ? onTranslateTxPreview
                              : onSendMessage)),
                  icon: visualState.isTransmitting
                      ? const Icon(
                          Icons.stop,
                          size: AppConstants.iconSizeSm,
                        )
                      : (isTranslatingTx
                          ? const SizedBox(
                              width: TranslationConstants.inlineSpinnerSize,
                              height: TranslationConstants.inlineSpinnerSize,
                              child: CircularProgressIndicator(
                                strokeWidth: TranslationConstants
                                    .inlineSpinnerStrokeWidth,
                              ),
                            )
                          : Icon(
                              needsTranslationPreview
                                  ? Icons.translate
                                  : Icons.send,
                              size: AppConstants.iconSizeSm,
                            )),
                  label: Text(
                    visualState.isTransmitting
                        ? UiStrings.stopTransmitButton
                        : (isTranslatingTx
                            ? UiStrings.translatingStatus
                            : (needsTranslationPreview
                                ? UiStrings.translateButton
                                : UiStrings.sendTransmitButton)),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({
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
    final Color accentColor = isSent
        ? const Color(ChartConstants.colorAccentCyan)
        : const Color(ChartConstants.colorAccentEmerald);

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
    final bool hasRxTranslation = !isSent &&
        message.translatedText != null &&
        message.translatedText!.isNotEmpty;
    final bool hasTxOriginal = isSent &&
        message.originalInputText != null &&
        message.originalInputText!.isNotEmpty &&
        message.originalInputText != message.expandedSentence;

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
              Wrap(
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
                        borderRadius:
                            BorderRadius.circular(AppConstants.radiusSm),
                        border: Border.all(
                          color: accentColor
                              .withValues(alpha: AppConstants.opacityBorder),
                        ),
                      ),
                      child: Text(
                        engineLabel,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: accentColor,
                        ),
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
              ),
              const SizedBox(height: AppConstants.spacingXxs),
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
              ] else ...<Widget>[
                SelectableText(
                  message.expandedSentence,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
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
              if (!isSent && message.isTranslating) ...<Widget>[
                const SizedBox(height: AppConstants.spacingXxs),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    const SizedBox(
                      width: TranslationConstants.inlineSpinnerSize,
                      height: TranslationConstants.inlineSpinnerSize,
                      child: CircularProgressIndicator(
                        strokeWidth:
                            TranslationConstants.inlineSpinnerStrokeWidth,
                      ),
                    ),
                    const SizedBox(width: AppConstants.spacingXxs),
                    Text(
                      UiStrings.translatingStatus,
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ] else if (!isSent && message.translationError != null) ...<Widget>[
                const SizedBox(height: AppConstants.spacingXxs),
                Wrap(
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
                      icon: const Icon(
                        Icons.refresh,
                        size: AppConstants.iconSizeSm,
                      ),
                      label: const Text(UiStrings.retryTranslateButton),
                    ),
                  ],
                ),
              ],
              if (message.annotations.isNotEmpty) ...<Widget>[
                const SizedBox(height: AppConstants.spacingXxs),
                Wrap(
                  spacing: AppConstants.spacingXxs,
                  runSpacing: AppConstants.spacingXxs,
                  children: message.annotations.map((AbbreviationMatch m) {
                    return Chip(
                      visualDensity: VisualDensity.compact,
                      label: Text(
                        '${m.code}${UiStrings.annotationArrow}${m.expansion}',
                        style: theme.textTheme.bodySmall,
                      ),
                    );
                  }).toList(growable: false),
                ),
              ],
              const SizedBox(height: AppConstants.spacingXxs),
              Wrap(
                spacing: AppConstants.spacingXs,
                children: <Widget>[
                  if (message.wavBytes != null)
                    TextButton.icon(
                      onPressed: onReplay,
                      icon: const Icon(
                        Icons.play_arrow,
                        size: AppConstants.iconSizeSm,
                      ),
                      label: const Text(UiStrings.replayAudioTooltip),
                    ),
                  if (onInspect != null)
                    TextButton.icon(
                      onPressed: onInspect,
                      icon: const Icon(
                        Icons.graphic_eq,
                        size: AppConstants.iconSizeSm,
                      ),
                      label: const Text(UiStrings.inspectWaveformButton),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
