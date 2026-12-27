import 'dart:async';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../../constants/app_constants.dart';
import '../../constants/chart_constants.dart';
import '../../constants/math_constants.dart';
import '../../constants/morse_tables.dart';
import '../../constants/transmit_constants.dart';
import '../../constants/translation_constants.dart';
import '../../constants/ui_strings.dart';
import '../../models/abbreviation_entry.dart';
import '../../models/abbreviation_transform_result.dart';
import '../../models/encoded_morse_sequence.dart';
import '../../models/morse_language.dart';
import '../../models/translation_models.dart';
import '../../services/audio/morse_transmitter.dart';
import '../../services/morse/abbreviation_service.dart';
import '../../services/morse/morse_encoder.dart';
import '../../services/translation/romaji_to_katakana.dart';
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
    this.onConvertToKana,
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

  /// Optional converter transforming mixed Kanji-Kana Japanese text to Katakana.
  final Future<TranslationResult> Function(String text)? onConvertToKana;

  @override
  State<TransmitTab> createState() => _TransmitTabState();
}

class _TransmitTabState extends State<TransmitTab> {
  final TextEditingController _inputController = TextEditingController();
  MorseLanguage _language = MorseLanguage.english;
  bool _autoAbbreviate = true;
  bool _isConvertingKana = false;
  String? _convertedKanaText;
  String _convertedKanaSource = '';
  double _carrierHz = TransmitConstants.defaultTxFreqHz;
  double _wpm = TransmitConstants.defaultTxWpm;

  // Cached encoding prevents re-synthesizing WAV PCM on 60fps lamp ticks.
  String? _cacheSourceText;
  MorseLanguage? _cacheLanguage;
  bool? _cacheAutoAbbrev;
  double? _cacheCarrierHz;
  double? _cacheWpm;
  int? _cacheAbbrevCount;
  List<AbbreviationEntry>? _cacheAbbrevRef;
  TextCompressionResult? _cachedCompression;
  EncodedMorseSequence? _cachedEncoded;

  @override
  void dispose() {
    _inputController.dispose();
    super.dispose();
  }

  ({TextCompressionResult compression, EncodedMorseSequence encoded})
      _getOrComputeEncoded(String effectiveSourceText) {
    final bool valid = _cachedCompression != null &&
        _cachedEncoded != null &&
        _cacheSourceText == effectiveSourceText &&
        _cacheLanguage == _language &&
        _cacheAutoAbbrev == _autoAbbreviate &&
        _cacheCarrierHz == _carrierHz &&
        _cacheWpm == _wpm &&
        _cacheAbbrevCount == widget.abbreviations.length &&
        identical(_cacheAbbrevRef, widget.abbreviations);
    if (valid) {
      return (compression: _cachedCompression!, encoded: _cachedEncoded!);
    }

    final TextCompressionResult compression = _autoAbbreviate
        ? AbbreviationService.compress(
            text: effectiveSourceText,
            language: _language,
            entries: widget.abbreviations,
          )
        : TextCompressionResult(
            originalText: effectiveSourceText,
            compressedText: effectiveSourceText,
            appliedMatches: const <AbbreviationMatch>[],
          );

    final EncodedMorseSequence encoded = MorseEncoder.encode(
      text: compression.compressedText,
      language: _language,
      carrierHz: _carrierHz,
      wpm: _wpm,
    );

    _cacheSourceText = effectiveSourceText;
    _cacheLanguage = _language;
    _cacheAutoAbbrev = _autoAbbreviate;
    _cacheCarrierHz = _carrierHz;
    _cacheWpm = _wpm;
    _cacheAbbrevCount = widget.abbreviations.length;
    _cacheAbbrevRef = widget.abbreviations;
    _cachedCompression = compression;
    _cachedEncoded = encoded;
    return (compression: compression, encoded: encoded);
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final String rawText = _inputController.text;
    final String effectiveSourceText = (_language == MorseLanguage.japanese &&
            _convertedKanaText != null &&
            _convertedKanaSource == rawText.trim())
        ? _convertedKanaText!
        : rawText;
    final (:TextCompressionResult compression, :EncodedMorseSequence encoded) =
        _getOrComputeEncoded(effectiveSourceText);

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
              onChanged: (String value) {
                setState(() {
                  if (value.trim() != _convertedKanaSource) {
                    _convertedKanaText = null;
                    _convertedKanaSource = '';
                  }
                });
              },
              decoration: InputDecoration(
                labelText: UiStrings.transmitInputLabel,
                hintText: _language == MorseLanguage.english
                    ? UiStrings.transmitInputHintEnglish
                    : UiStrings.transmitInputHintJapanese,
              ),
            ),
            if (_language == MorseLanguage.japanese &&
                widget.onConvertToKana != null &&
                RomajiToKatakana.containsKanji(_inputController.text)) ...<Widget>[
              const SizedBox(height: AppConstants.spacingXs),
              Align(
                alignment: Alignment.centerLeft,
                child: FilledButton.tonalIcon(
                  onPressed: _isConvertingKana
                      ? null
                      : () => unawaited(_convertKanjiToKana()),
                  icon: _isConvertingKana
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
                    _isConvertingKana
                        ? UiStrings.convertingToKanaStatus
                        : UiStrings.convertToKanaButton,
                  ),
                ),
              ),
            ],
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
            Wrap(
              spacing: AppConstants.spacingXs,
              runSpacing: AppConstants.spacingXxs,
              children: <Widget>[
                ChoiceChip(
                  label: const Text(UiStrings.wpmPresetSlow),
                  selected: _wpm.round() ==
                      TransmitConstants.txWpmPresetSlow.round(),
                  onSelected: (_) {
                    setState(() {
                      _wpm = TransmitConstants.txWpmPresetSlow;
                    });
                  },
                ),
                ChoiceChip(
                  label: const Text(UiStrings.wpmPresetStandard),
                  selected: _wpm.round() ==
                      TransmitConstants.txWpmPresetStandard.round(),
                  onSelected: (_) {
                    setState(() {
                      _wpm = TransmitConstants.txWpmPresetStandard;
                    });
                  },
                ),
                ChoiceChip(
                  label: const Text(UiStrings.wpmPresetFast),
                  selected: _wpm.round() ==
                      TransmitConstants.txWpmPresetFast.round(),
                  onSelected: (_) {
                    setState(() {
                      _wpm = TransmitConstants.txWpmPresetFast;
                    });
                  },
                ),
              ],
            ),
            const SizedBox(height: AppConstants.spacingSm),
            Wrap(
              spacing: AppConstants.spacingXs,
              runSpacing: AppConstants.spacingXs,
              children: <Widget>[
                FilledButton.icon(
                  onPressed: widget.visualState.isTransmitting
                      ? widget.onStopTransmit
                      : (_isConvertingKana
                          ? null
                          : () => unawaited(_handleTransmitTap(encoded))),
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
            if (_language == MorseLanguage.japanese &&
                (encoded.normalizedText.contains(MorseTables.dakutenMark) ||
                    encoded.normalizedText
                        .contains(MorseTables.handakutenMark))) ...<Widget>[
              const SizedBox(height: AppConstants.spacingXxs),
              Text(
                UiStrings.dakutenNoteLabel,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurface
                      .withValues(alpha: AppConstants.opacityMuted),
                ),
              ),
            ],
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

  Future<String?> _convertKanjiToKana() async {
    final Future<TranslationResult> Function(String text)? converter =
        widget.onConvertToKana;
    final String trimmed = _inputController.text.trim();
    if (converter == null || trimmed.isEmpty) {
      return null;
    }
    setState(() {
      _isConvertingKana = true;
    });
    try {
      final TranslationResult result = await converter(trimmed);
      final String candidate = (result.morseReadyText ?? result.translatedText).trim();
      if (!mounted) {
        return null;
      }
      setState(() {
        _isConvertingKana = false;
        _convertedKanaText = candidate;
        _convertedKanaSource = trimmed;
      });
      if (result.hasUnencodableWabunChars) {
        widget.onShowMessage(
          '${UiStrings.wabunKanjiWarningPrefix}${result.unencodableWabunChars.join(TranslationConstants.listSeparatorCommaSpace)}',
        );
        return null;
      }
      return candidate;
    } catch (error) {
      if (mounted) {
        setState(() {
          _isConvertingKana = false;
        });
        widget.onShowMessage('${UiStrings.translationFailedPrefix}$error');
      }
      return null;
    }
  }

  Future<void> _handleTransmitTap(EncodedMorseSequence encoded) async {
    final String trimmed = _inputController.text.trim();
    if (trimmed.isEmpty) {
      widget.onShowMessage(UiStrings.errorEmptyTransmitText);
      return;
    }

    if (_language == MorseLanguage.japanese &&
        widget.onConvertToKana != null &&
        RomajiToKatakana.containsKanji(trimmed) &&
        (_convertedKanaText == null || _convertedKanaSource != trimmed)) {
      final String? converted = await _convertKanjiToKana();
      if (converted == null || !mounted) {
        return;
      }
      final TextCompressionResult compression = _autoAbbreviate
          ? AbbreviationService.compress(
              text: converted,
              language: _language,
              entries: widget.abbreviations,
            )
          : TextCompressionResult(
              originalText: converted,
              compressedText: converted,
              appliedMatches: const <AbbreviationMatch>[],
            );
      final EncodedMorseSequence convertedEncoded = MorseEncoder.encode(
        text: compression.compressedText,
        language: _language,
        carrierHz: _carrierHz,
        wpm: _wpm,
      );
      if (!convertedEncoded.hasPulses) {
        widget.onShowMessage(UiStrings.errorNoEncodableSymbols);
        return;
      }
      widget.onTransmit(convertedEncoded);
      return;
    }

    if (!encoded.hasPulses) {
      widget.onShowMessage(UiStrings.errorNoEncodableSymbols);
      return;
    }
    widget.onTransmit(encoded);
  }
}
