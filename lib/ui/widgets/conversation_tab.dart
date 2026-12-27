import 'package:material_ui/material_ui.dart';

import '../../constants/app_constants.dart';
import '../../constants/chart_constants.dart';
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
import '../theme/app_l10n.dart';
import 'signal_lamp_widget.dart';

/// Two-way QSO Morse conversation tab supporting hybrid microphone RX, audio
/// file RX, English/Japanese switching, abbreviation expansion, bidirectional
/// multilingual translation, and CW TX.
class ConversationTab extends StatefulWidget {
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

  @override
  State<ConversationTab> createState() => _ConversationTabState();
}

class _ConversationTabState extends State<ConversationTab> {
  final ScrollController _scrollController = ScrollController();

  bool get _isTranslationPairActive =>
      widget.userLanguage.isEnabled &&
      widget.userLanguage !=
          TranslationLanguageX.fromMorseLanguage(widget.language);

  @override
  void didUpdateWidget(covariant ConversationTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.messages.length > oldWidget.messages.length) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _scrollController.hasClients) {
          _scrollController.animateTo(
            _scrollController.position.maxScrollExtent,
            duration: const Duration(
              milliseconds: TransmitConstants.chatScrollAnimationMs,
            ),
            curve: Curves.easeOut,
          );
        }
      });
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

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
              _buildToolbar(context, theme),
              const SizedBox(height: AppConstants.spacingXs),
              if (widget.isRecording || widget.visualState.isTransmitting)
                _buildLiveStatusStrip(theme),
              Expanded(
                child: Card(
                  child: widget.messages.isEmpty
                      ? _buildEmptyState(context, theme)
                      : ListView.builder(
                          controller: _scrollController,
                          padding: const EdgeInsets.all(AppConstants.spacingSm),
                          itemCount: widget.messages.length,
                          itemBuilder: (BuildContext context, int index) {
                            final ConversationMessage msg =
                                widget.messages[index];
                            return _MessageBubble(
                              message: msg,
                              onReplay: () => widget.onReplayMessage(msg),
                              onRetryTranslate: () =>
                                  widget.onRetryReceiveTranslation(msg),
                              onInspect: msg.analysisResult != null
                                  ? () => widget.onInspectWaveform(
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
              _buildComposer(context, theme),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openOptionsDialog(BuildContext context) async {
    await showDialog<void>(
      context: context,
      builder: (BuildContext dialogContext) {
        bool autoAbbrev = widget.autoAbbreviate;
        bool autoCommit = widget.autoCommitSilence;
        bool autoSend = widget.autoSendTranslatedTx;
        return StatefulBuilder(
          builder: (BuildContext ctx, StateSetter setDialogState) {
            return AlertDialog(
              title: Text(ctx.tr(UiStrings.conversationOptionsTitle)),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(ctx.tr(UiStrings.autoAbbreviateLabel)),
                    value: autoAbbrev,
                    onChanged: (bool val) {
                      setDialogState(() => autoAbbrev = val);
                      widget.onAutoAbbreviateChanged(val);
                    },
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      '${ctx.tr(UiStrings.silenceAutoCommitLabel)} (${widget.silenceTimeoutSec.toStringAsFixed(1)}${UiStrings.unitSecondsCompact})',
                    ),
                    value: autoCommit,
                    onChanged: (bool val) {
                      setDialogState(() => autoCommit = val);
                      widget.onAutoCommitChanged(val);
                    },
                  ),
                  if (widget.userLanguage.isEnabled)
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(ctx.tr(UiStrings.autoSendTranslationLabel)),
                      value: autoSend,
                      onChanged: (bool val) {
                        setDialogState(() => autoSend = val);
                        widget.onAutoSendTranslatedTxChanged(val);
                      },
                    ),
                  const SizedBox(height: AppConstants.spacingXs),
                  Text(
                    ctx.tr(UiStrings.onlinePrivacyNotice),
                    style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
                          color: Theme.of(ctx)
                              .colorScheme
                              .onSurface
                              .withValues(alpha: AppConstants.opacityMuted),
                        ),
                  ),
                ],
              ),
              actions: <Widget>[
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: Text(ctx.tr(UiStrings.closeButton)),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _confirmClearHistory(BuildContext context) async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          title: Text(dialogContext.tr(UiStrings.confirmClearHistoryTitle)),
          content: Text(dialogContext.tr(UiStrings.confirmClearHistoryBody)),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(dialogContext.tr(UiStrings.cancelButton)),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(dialogContext.tr(UiStrings.clearConfirmButton)),
            ),
          ],
        );
      },
    );
    if (confirmed == true) {
      widget.onClearHistory();
    }
  }

  Widget _buildToolbar(BuildContext context, ThemeData theme) {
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
                  selected: <MorseLanguage>{widget.language},
                  onSelectionChanged: (Set<MorseLanguage> selected) {
                    if (selected.isNotEmpty) {
                      widget.onLanguageChanged(selected.first);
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
                        value: widget.userLanguage,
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
                            widget.onUserLanguageChanged(next);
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
                if (widget.supportsOfflineModels)
                  OutlinedButton.icon(
                    onPressed: widget.onManageOfflineModels,
                    icon: const Icon(
                      Icons.download_for_offline_outlined,
                      size: AppConstants.iconSizeSm,
                    ),
                    label: Text(context.tr(UiStrings.offlineModelsButton)),
                  ),
                IconButton(
                  onPressed: () => _openOptionsDialog(context),
                  icon: const Icon(Icons.tune),
                  tooltip: context.tr(UiStrings.conversationOptionsTooltip),
                ),
                IconButton(
                  onPressed: widget.messages.isEmpty
                      ? null
                      : () => _confirmClearHistory(context),
                  icon: const Icon(Icons.delete_outline),
                  tooltip: context.tr(UiStrings.clearConversationTooltip),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLiveStatusStrip(ThemeData theme) {
    final bool isRecording = widget.isRecording;
    final TransmitVisualState visualState = widget.visualState;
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
                        '${UiStrings.recordingStatusPrefix}${widget.silenceTimeoutSec.toStringAsFixed(1)}${UiStrings.unitSecondsCompact}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: AppConstants.spacingXxs),
                      LinearProgressIndicator(
                        value: widget.micLevel,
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
                  onPressed: widget.onStopTransmit,
                  child: Text(context.tr(UiStrings.stopTransmitButton)),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context, ThemeData theme) {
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

  Widget _buildTxPreviewPanel(ThemeData theme) {
    final String engineLabel = widget.txPreviewEngine?.displayLabel ?? '';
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
                      context.tr(UiStrings.txPreviewLabel),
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
                onPressed: widget.onClearTxPreview,
                icon: const Icon(Icons.close, size: AppConstants.iconSizeSm),
                tooltip: context.tr(UiStrings.clearPreviewTooltip),
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
          if (widget.isTranslatingTx)
            Padding(
              padding: const EdgeInsets.symmetric(
                vertical: AppConstants.spacingXs,
              ),
              child: Row(
                children: <Widget>[
                  const SizedBox(
                    width: TranslationConstants.inlineSpinnerSize,
                    height: TranslationConstants.inlineSpinnerSize,
                    child: CircularProgressIndicator(
                      strokeWidth:
                          TranslationConstants.inlineSpinnerStrokeWidth,
                    ),
                  ),
                  const SizedBox(width: AppConstants.spacingXs),
                  Text(context.tr(UiStrings.translatingStatus)),
                ],
              ),
            )
          else ...<Widget>[
            TextField(
              controller: widget.txPreviewController,
              minLines: TranslationConstants.txPreviewMinLines,
              maxLines: TranslationConstants.txPreviewMaxLines,
              onChanged: widget.onTxPreviewChanged,
              decoration: const InputDecoration(
                isDense: true,
              ),
            ),
            if (widget.txPreviewUnencodableChars.isNotEmpty) ...<Widget>[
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
                      '${UiStrings.wabunKanjiWarningPrefix}${widget.txPreviewUnencodableChars.join(', ')}',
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

  Widget _buildComposer(BuildContext context, ThemeData theme) {
    final bool needsTranslationPreview = _isTranslationPairActive &&
        !widget.autoSendTranslatedTx &&
        !widget.hasTxPreview;
    final bool showConvertKanaButton =
        widget.language == MorseLanguage.japanese &&
            !_isTranslationPairActive &&
            !widget.hasTxPreview;
    final bool isRecording = widget.isRecording;
    final bool isTranslatingTx = widget.isTranslatingTx;
    final TransmitVisualState visualState = widget.visualState;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppConstants.spacingSm),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            if (widget.hasTxPreview || isTranslatingTx)
              _buildTxPreviewPanel(theme),
            Wrap(
              spacing: AppConstants.spacingXs,
              runSpacing: AppConstants.spacingXs,
              children: <Widget>[
                FilledButton.tonalIcon(
                  onPressed: widget.onToggleMic,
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
                  onPressed: isRecording ? null : widget.onReceiveFile,
                  icon: const Icon(
                    Icons.audio_file_outlined,
                    size: AppConstants.iconSizeSm,
                  ),
                  label: Text(context.tr(UiStrings.fileRxButton)),
                ),
                if (widget.demoOptions.isNotEmpty &&
                    widget.onReceiveDemoSample != null)
                  PopupMenuButton<DemoSampleOption>(
                    enabled: !isRecording,
                    tooltip: context.tr(UiStrings.sampleRxTooltip),
                    onSelected: widget.onReceiveDemoSample,
                    itemBuilder: (BuildContext context) => widget.demoOptions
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
                        label: Text(context.tr(UiStrings.sampleRxButton)),
                      ),
                    ),
                  ),
                if (showConvertKanaButton)
                  FilledButton.tonalIcon(
                    onPressed:
                        isTranslatingTx ? null : widget.onTranslateTxPreview,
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
                          ? context.tr(UiStrings.convertingToKanaStatus)
                          : context.tr(UiStrings.convertToKanaButton),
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
                    controller: widget.composerController,
                    maxLines: TransmitConstants.chatComposerMaxLinesInt,
                    minLines: 1,
                    onSubmitted: (_) {
                      if (widget.composerController.value
                              .isComposingRangeValid ||
                          visualState.isTransmitting ||
                          isTranslatingTx) {
                        return;
                      }
                      if (needsTranslationPreview) {
                        widget.onTranslateTxPreview();
                      } else {
                        widget.onSendMessage();
                      }
                    },
                    decoration: InputDecoration(
                      hintText: context.tr(UiStrings.conversationComposerHint),
                    ),
                  ),
                ),
                const SizedBox(width: AppConstants.spacingXs),
                FilledButton.icon(
                  onPressed: visualState.isTransmitting
                      ? widget.onStopTransmit
                      : (isTranslatingTx
                          ? null
                          : (needsTranslationPreview
                              ? widget.onTranslateTxPreview
                              : widget.onSendMessage)),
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
                        ? context.tr(UiStrings.stopTransmitButton)
                        : (isTranslatingTx
                            ? context.tr(UiStrings.translatingStatus)
                            : (needsTranslationPreview
                                ? context.tr(UiStrings.translateButton)
                                : context.tr(UiStrings.sendTransmitButton))),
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
