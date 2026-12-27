import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../../constants/app_constants.dart';
import '../../constants/chart_constants.dart';
import '../../constants/math_constants.dart';
import '../../constants/morse_tables.dart';
import '../../constants/transmit_constants.dart';
import '../../constants/ui_strings.dart';
import '../../models/abbreviation_entry.dart';
import '../../models/abbreviation_transform_result.dart';
import '../../models/encoded_morse_sequence.dart';
import '../../models/morse_language.dart';
import '../../services/audio/morse_transmitter.dart';
import '../../services/morse/abbreviation_service.dart';
import '../../services/morse/morse_encoder.dart';
import 'signal_lamp_widget.dart';

/// Transmit tab for converting English or Japanese text (with optional CW
/// abbreviation compression) into audio CW tones, glowing lamp flashes, and WAV.
class TransmitTab extends StatefulWidget {
  /// Creates a [TransmitTab].
  const TransmitTab({
    super.key,
    required this.abbreviations,
    required this.visualState,
    required this.onTransmit,
    required this.onStopTransmit,
    required this.onExportWav,
    required this.onCopyText,
    required this.onShowMessage,
  });

  /// Active abbreviation definitions used for auto-compression.
  final List<AbbreviationEntry> abbreviations;

  /// Live transmission lamp/progress state.
  final TransmitVisualState visualState;

  /// Invoked to play and flash an encoded Morse sequence.
  final ValueChanged<EncodedMorseSequence> onTransmit;

  /// Invoked to halt active CW transmission.
  final VoidCallback onStopTransmit;

  /// Invoked to export generated CW WAV bytes.
  final ValueChanged<Uint8List> onExportWav;

  /// Invoked to copy Morse text to clipboard.
  final ValueChanged<String> onCopyText;

  /// Invoked to display transient notification messages.
  final ValueChanged<String> onShowMessage;

  @override
  State<TransmitTab> createState() => _TransmitTabState();
}

class _TransmitTabState extends State<TransmitTab> {
  final TextEditingController _inputController = TextEditingController();
  MorseLanguage _language = MorseLanguage.english;
  bool _autoAbbreviate = true;
  double _carrierHz = TransmitConstants.defaultTxFreqHz;
  double _wpm = TransmitConstants.defaultTxWpm;

  @override
  void dispose() {
    _inputController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final String rawText = _inputController.text;
    final TextCompressionResult compression = _autoAbbreviate
        ? AbbreviationService.compress(
            text: rawText,
            language: _language,
            entries: widget.abbreviations,
          )
        : TextCompressionResult(
            originalText: rawText,
            compressedText: rawText,
            appliedMatches: const <AbbreviationMatch>[],
          );

    final EncodedMorseSequence encoded = MorseEncoder.encode(
      text: compression.compressedText,
      language: _language,
      carrierHz: _carrierHz,
      wpm: _wpm,
    );

    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppConstants.spacingMd),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: AppConstants.maxContentWidth,
          ),
          child: LayoutBuilder(
            builder: (BuildContext context, BoxConstraints constraints) {
              final bool isDesktop =
                  constraints.maxWidth >= AppConstants.desktopBreakpoint;
              final Widget inputCard = _buildInputCard(
                theme,
                compression,
                encoded,
              );
              final Widget previewCard = _buildPreviewAndLampCard(
                theme,
                compression,
                encoded,
              );

              if (isDesktop) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Expanded(flex: AppConstants.flexOne, child: inputCard),
                    const SizedBox(width: AppConstants.spacingMd),
                    Expanded(flex: AppConstants.flexOne, child: previewCard),
                  ],
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  inputCard,
                  const SizedBox(height: AppConstants.spacingMd),
                  previewCard,
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildInputCard(
    ThemeData theme,
    TextCompressionResult compression,
    EncodedMorseSequence encoded,
  ) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppConstants.spacingMd),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                Icon(
                  Icons.podcasts,
                  size: AppConstants.iconSizeMd,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(width: AppConstants.spacingXs),
                Expanded(
                  child: Text(
                    UiStrings.transmitHeader,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppConstants.spacingMd),
            SegmentedButton<MorseLanguage>(
              segments: const <ButtonSegment<MorseLanguage>>[
                ButtonSegment<MorseLanguage>(
                  value: MorseLanguage.english,
                  label: Text(UiStrings.languageEnglish),
                  icon: Icon(Icons.language),
                ),
                ButtonSegment<MorseLanguage>(
                  value: MorseLanguage.japanese,
                  label: Text(UiStrings.languageJapanese),
                  icon: Icon(Icons.translate),
                ),
              ],
              selected: <MorseLanguage>{_language},
              onSelectionChanged: (Set<MorseLanguage> selected) {
                if (selected.isNotEmpty) {
                  setState(() {
                    _language = selected.first;
                  });
                }
              },
            ),
            const SizedBox(height: AppConstants.spacingSm),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text(UiStrings.autoAbbreviateLabel),
              value: _autoAbbreviate,
              onChanged: (bool value) {
                setState(() {
                  _autoAbbreviate = value;
                });
              },
            ),
            const SizedBox(height: AppConstants.spacingXs),
            TextField(
              controller: _inputController,
              minLines: TransmitConstants.transmitInputMinLines,
              maxLines: TransmitConstants.transmitInputMaxLines,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: UiStrings.transmitInputLabel,
                hintText: _language == MorseLanguage.english
                    ? UiStrings.transmitInputHintEnglish
                    : UiStrings.transmitInputHintJapanese,
              ),
            ),
            const SizedBox(height: AppConstants.spacingMd),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                const Text(UiStrings.transmitFreqLabel),
                Text(
                  '${_carrierHz.toStringAsFixed(MathConstants.decimalsZero)}${UiStrings.unitHz}',
                  style: const TextStyle(
                    fontFamily: AppConstants.monospaceFontFamily,
                  ),
                ),
              ],
            ),
            Slider(
              value: _carrierHz,
              min: TransmitConstants.minTxFreqHz,
              max: TransmitConstants.maxTxFreqHz,
              onChanged: (double val) {
                setState(() {
                  _carrierHz = val;
                });
              },
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                const Text(UiStrings.transmitWpmLabel),
                Text(
                  '${_wpm.toStringAsFixed(MathConstants.decimalsZero)}${UiStrings.unitWpm}',
                  style: const TextStyle(
                    fontFamily: AppConstants.monospaceFontFamily,
                  ),
                ),
              ],
            ),
            Slider(
              value: _wpm,
              min: TransmitConstants.minTxWpm,
              max: TransmitConstants.maxTxWpm,
              onChanged: (double val) {
                setState(() {
                  _wpm = val;
                });
              },
            ),
            const SizedBox(height: AppConstants.spacingSm),
            Wrap(
              spacing: AppConstants.spacingXs,
              runSpacing: AppConstants.spacingXs,
              children: <Widget>[
                FilledButton.icon(
                  onPressed: widget.visualState.isTransmitting
                      ? widget.onStopTransmit
                      : () => _handleTransmitTap(encoded),
                  icon: Icon(
                    widget.visualState.isTransmitting
                        ? Icons.stop
                        : Icons.cell_tower,
                    size: AppConstants.iconSizeSm,
                  ),
                  label: Text(
                    widget.visualState.isTransmitting
                        ? UiStrings.stopTransmitButton
                        : UiStrings.transmitButton,
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: encoded.hasPulses
                      ? () => widget.onExportWav(encoded.wavBytes)
                      : null,
                  icon: const Icon(Icons.download, size: AppConstants.iconSizeSm),
                  label: const Text(UiStrings.exportTransmitWavButton),
                ),
                OutlinedButton.icon(
                  onPressed: encoded.formattedPattern.isNotEmpty
                      ? () => widget.onCopyText(encoded.formattedPattern)
                      : null,
                  icon: const Icon(Icons.copy, size: AppConstants.iconSizeSm),
                  label: const Text(UiStrings.copyTooltip),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPreviewAndLampCard(
    ThemeData theme,
    TextCompressionResult compression,
    EncodedMorseSequence encoded,
  ) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppConstants.spacingMd),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            SignalLampWidget(visualState: widget.visualState),
            const SizedBox(height: AppConstants.spacingMd),
            Text(
              UiStrings.convertedCwTextLabel,
              style: theme.textTheme.labelMedium?.copyWith(
                color: theme.colorScheme.primary,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: AppConstants.spacingXxs),
            Container(
              padding: const EdgeInsets.all(AppConstants.spacingSm),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(AppConstants.radiusSm),
              ),
              child: SelectableText(
                encoded.normalizedText.isEmpty
                    ? UiStrings.notAvailable
                    : encoded.normalizedText,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            if (compression.hasMatches) ...<Widget>[
              const SizedBox(height: AppConstants.spacingXs),
              Wrap(
                spacing: AppConstants.spacingXxs,
                runSpacing: AppConstants.spacingXxs,
                children:
                    compression.appliedMatches.map((AbbreviationMatch match) {
                  return Chip(
                    visualDensity: VisualDensity.compact,
                    label: Text(
                      '${match.expansion}${UiStrings.annotationArrow}${match.code}',
                      style: theme.textTheme.bodySmall,
                    ),
                  );
                }).toList(growable: false),
              ),
            ],
            const SizedBox(height: AppConstants.spacingMd),
            Wrap(
              spacing: AppConstants.spacingSm,
              runSpacing: AppConstants.spacingXxs,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: <Widget>[
                Text(
                  UiStrings.morsePreviewLabel,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: const Color(ChartConstants.colorAccentCyan),
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  '${UiStrings.transmitDurationLabel}${UiStrings.colonSpace}${encoded.totalDurationSec.toStringAsFixed(MathConstants.decimalsTwo)}${UiStrings.unitSeconds}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontFamily: AppConstants.monospaceFontFamily,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppConstants.spacingXxs),
            Container(
              padding: const EdgeInsets.all(AppConstants.spacingSm),
              decoration: BoxDecoration(
                color: const Color(ChartConstants.colorAccentCyan)
                    .withValues(alpha: AppConstants.opacitySubtle),
                borderRadius: BorderRadius.circular(AppConstants.radiusSm),
                border: Border.all(
                  color: const Color(ChartConstants.colorAccentCyan)
                      .withValues(alpha: AppConstants.opacityBorder),
                ),
              ),
              child: SelectableText(
                encoded.formattedPattern.isEmpty
                    ? UiStrings.notAvailable
                    : encoded.formattedPattern,
                style: const TextStyle(
                  fontSize: AppConstants.fontSizeXl,
                  fontWeight: FontWeight.w700,
                  fontFamily: AppConstants.monospaceFontFamily,
                  letterSpacing: AppConstants.letterSpacingMorse,
                  height: AppConstants.lineHeightRelaxed,
                ),
              ),
            ),
            if (encoded.unsupportedChars.isNotEmpty) ...<Widget>[
              const SizedBox(height: AppConstants.spacingSm),
              Text(
                '${UiStrings.unsupportedCharsPrefix}${encoded.unsupportedChars.join(MorseTables.aliasDisplaySeparator)}',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.error,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  void _handleTransmitTap(EncodedMorseSequence encoded) {
    if (_inputController.text.trim().isEmpty) {
      widget.onShowMessage(UiStrings.errorEmptyTransmitText);
      return;
    }
    if (!encoded.hasPulses) {
      widget.onShowMessage(UiStrings.errorNoEncodableSymbols);
      return;
    }
    widget.onTransmit(encoded);
  }
}
