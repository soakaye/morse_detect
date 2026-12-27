import 'package:material_ui/material_ui.dart';

import '../../constants/app_constants.dart';
import '../../constants/chart_constants.dart';
import '../../constants/math_constants.dart';
import '../../constants/transmit_constants.dart';
import '../../constants/ui_strings.dart';
import '../../models/abbreviation_transform_result.dart';
import '../../models/analysis_result.dart';
import '../../models/conversation_message.dart';
import '../../models/morse_language.dart';
import '../../services/audio/morse_transmitter.dart';
import 'signal_lamp_widget.dart';

/// Two-way QSO Morse conversation tab supporting hybrid microphone RX, audio
/// file RX, English/Japanese switching, abbreviation expansion, and CW TX.
class ConversationTab extends StatelessWidget {
  /// Creates a [ConversationTab].
  const ConversationTab({
    super.key,
    required this.messages,
    required this.language,
    required this.autoAbbreviate,
    required this.autoCommitSilence,
    required this.silenceTimeoutSec,
    required this.isRecording,
    required this.micLevel,
    required this.visualState,
    required this.composerController,
    required this.onLanguageChanged,
    required this.onAutoAbbreviateChanged,
    required this.onAutoCommitChanged,
    required this.onToggleMic,
    required this.onReceiveFile,
    required this.onSendMessage,
    required this.onStopTransmit,
    required this.onReplayMessage,
    required this.onInspectWaveform,
    required this.onClearHistory,
  });

  /// Ordered QSO message history.
  final List<ConversationMessage> messages;

  /// Active language mode for both RX expansion and TX encoding.
  final MorseLanguage language;

  /// Whether TX phrases auto-compress into CW abbreviations.
  final bool autoAbbreviate;

  /// Whether hybrid microphone RX auto-commits after trailing silence.
  final bool autoCommitSilence;

  /// Configured trailing silence duration before auto-commit in seconds.
  final double silenceTimeoutSec;

  /// Whether microphone recording is currently active.
  final bool isRecording;

  /// Normalized live microphone RMS level (0.0 to 1.0).
  final double micLevel;

  /// Live transmission lamp/progress state.
  final TransmitVisualState visualState;

  /// Text controller for outgoing conversation messages.
  final TextEditingController composerController;

  /// Called when switching between English and Japanese modes.
  final ValueChanged<MorseLanguage> onLanguageChanged;

  /// Called when toggling auto-abbreviation.
  final ValueChanged<bool> onAutoAbbreviateChanged;

  /// Called when toggling silence auto-commit.
  final ValueChanged<bool> onAutoCommitChanged;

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
                            return _MessageBubble(
                              message: messages[index],
                              onReplay: () => onReplayMessage(messages[index]),
                              onInspect: messages[index].analysisResult != null
                                  ? () => onInspectWaveform(
                                        messages[index].analysisResult!,
                                        messages[index].analysisBlockIndex,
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
                  child: LinearProgressIndicator(
                    value: visualState.progress,
                    minHeight: TransmitConstants.lampProgressHeight,
                  ),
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

  Widget _buildComposer(ThemeData theme) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppConstants.spacingSm),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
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
                    onSubmitted: (_) => onSendMessage(),
                    decoration: const InputDecoration(
                      hintText: UiStrings.conversationComposerHint,
                    ),
                  ),
                ),
                const SizedBox(width: AppConstants.spacingXs),
                FilledButton.icon(
                  onPressed: visualState.isTransmitting
                      ? onStopTransmit
                      : onSendMessage,
                  icon: Icon(
                    visualState.isTransmitting ? Icons.stop : Icons.send,
                    size: AppConstants.iconSizeSm,
                  ),
                  label: Text(
                    visualState.isTransmitting
                        ? UiStrings.stopTransmitButton
                        : UiStrings.sendTransmitButton,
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
    this.onInspect,
  });

  final ConversationMessage message;
  final VoidCallback onReplay;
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
        : (message.source == ReceiveSource.microphone
            ? UiStrings.sourceBadgeMic
            : UiStrings.sourceBadgeFile);
    final String timeStr =
        '${message.timestamp.hour.toString().padLeft(TransmitConstants.hourMinutePadWidth, TransmitConstants.padZeroChar)}${TransmitConstants.timeColon}${message.timestamp.minute.toString().padLeft(TransmitConstants.hourMinutePadWidth, TransmitConstants.padZeroChar)}';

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
              SelectableText(
                message.expandedSentence,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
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
