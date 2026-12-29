import 'package:material_ui/material_ui.dart';

import '../../constants/app_constants.dart';
import '../../constants/transmit_constants.dart';
import '../../constants/ui_strings.dart';
import '../../models/analysis_result.dart';
import '../../models/conversation_message.dart';
import '../../models/morse_language.dart';
import '../../models/translation_language.dart';
import '../../models/translation_models.dart';
import '../../services/audio/demo_morse_synthesizer.dart';
import '../../services/audio/morse_transmitter.dart';
import '../theme/app_l10n.dart';
import 'conversation/conversation_composer.dart';
import 'conversation/conversation_message_bubble.dart';
import 'conversation/conversation_toolbar.dart';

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

  final List<ConversationMessage> messages;
  final MorseLanguage language;
  final TranslationLanguage userLanguage;
  final bool autoAbbreviate;
  final bool autoCommitSilence;
  final bool autoSendTranslatedTx;
  final bool supportsOfflineModels;
  final double silenceTimeoutSec;
  final bool isRecording;
  final bool isTranslatingTx;
  final bool hasTxPreview;
  final double micLevel;
  final TransmitVisualState visualState;
  final TextEditingController composerController;
  final TextEditingController txPreviewController;
  final TranslationEngine? txPreviewEngine;
  final List<String> txPreviewUnencodableChars;
  final ValueChanged<MorseLanguage> onLanguageChanged;
  final ValueChanged<TranslationLanguage> onUserLanguageChanged;
  final ValueChanged<bool> onAutoAbbreviateChanged;
  final ValueChanged<bool> onAutoCommitChanged;
  final ValueChanged<bool> onAutoSendTranslatedTxChanged;
  final VoidCallback onManageOfflineModels;
  final VoidCallback onTranslateTxPreview;
  final VoidCallback onClearTxPreview;
  final ValueChanged<String> onTxPreviewChanged;
  final ValueChanged<ConversationMessage> onRetryReceiveTranslation;
  final VoidCallback onToggleMic;
  final VoidCallback onReceiveFile;
  final VoidCallback onSendMessage;
  final VoidCallback onStopTransmit;
  final ValueChanged<ConversationMessage> onReplayMessage;
  final void Function(AnalysisResult result, int blockIndex) onInspectWaveform;
  final VoidCallback onClearHistory;
  final List<DemoSampleOption> demoOptions;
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
              ConversationToolbar(
                language: widget.language,
                userLanguage: widget.userLanguage,
                supportsOfflineModels: widget.supportsOfflineModels,
                hasMessages: widget.messages.isNotEmpty,
                onLanguageChanged: widget.onLanguageChanged,
                onUserLanguageChanged: widget.onUserLanguageChanged,
                onManageOfflineModels: widget.onManageOfflineModels,
                onOpenOptions: () => _openOptionsDialog(context),
                onClearHistory: () => _confirmClearHistory(context),
              ),
              const SizedBox(height: AppConstants.spacingXs),
              if (widget.isRecording || widget.visualState.isTransmitting)
                ConversationLiveStatusStrip(
                  isRecording: widget.isRecording,
                  silenceTimeoutSec: widget.silenceTimeoutSec,
                  micLevel: widget.micLevel,
                  visualState: widget.visualState,
                  onStopTransmit: widget.onStopTransmit,
                ),
              Expanded(child: _buildMessageTimeline()),
              const SizedBox(height: AppConstants.spacingXs),
              ConversationComposer(
                language: widget.language,
                isTranslationPairActive: _isTranslationPairActive,
                autoSendTranslatedTx: widget.autoSendTranslatedTx,
                isRecording: widget.isRecording,
                isTranslatingTx: widget.isTranslatingTx,
                hasTxPreview: widget.hasTxPreview,
                visualState: widget.visualState,
                composerController: widget.composerController,
                txPreviewController: widget.txPreviewController,
                txPreviewEngine: widget.txPreviewEngine,
                txPreviewUnencodableChars: widget.txPreviewUnencodableChars,
                demoOptions: widget.demoOptions,
                onToggleMic: widget.onToggleMic,
                onReceiveFile: widget.onReceiveFile,
                onReceiveDemoSample: widget.onReceiveDemoSample,
                onTranslateTxPreview: widget.onTranslateTxPreview,
                onClearTxPreview: widget.onClearTxPreview,
                onTxPreviewChanged: widget.onTxPreviewChanged,
                onSendMessage: widget.onSendMessage,
                onStopTransmit: widget.onStopTransmit,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMessageTimeline() {
    return Card(
      child: widget.messages.isEmpty
          ? const ConversationEmptyState()
          : ListView.builder(
              controller: _scrollController,
              padding: const EdgeInsets.all(AppConstants.spacingSm),
              itemCount: widget.messages.length,
              itemBuilder: (BuildContext context, int index) {
                final ConversationMessage msg = widget.messages[index];
                return ConversationMessageBubble(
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
}
