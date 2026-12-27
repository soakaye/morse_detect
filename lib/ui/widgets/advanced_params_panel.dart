import 'package:material_ui/material_ui.dart';

import '../../constants/app_constants.dart';
import '../../constants/math_constants.dart';
import '../../constants/signal_constants.dart';
import '../../constants/ui_strings.dart';
import '../../models/analysis_config.dart';
import '../theme/app_l10n.dart';

/// Collapsible configuration panel for DSP, surrounding margin, and timing
/// overrides with instant re-analysis support.
class AdvancedParamsPanel extends StatelessWidget {
  /// Creates an [AdvancedParamsPanel].
  const AdvancedParamsPanel({
    super.key,
    required this.config,
    required this.carrierController,
    required this.highPassController,
    required this.lowPassController,
    required this.windowStartController,
    required this.windowEndController,
    required this.minPulseController,
    required this.dashThresholdController,
    required this.charGapController,
    required this.wordGapController,
    required this.canReanalyze,
    required this.isBusy,
    required this.onConfigChanged,
    required this.onReanalyze,
    required this.onResetDefaults,
    this.hasPendingChanges = false,
  });

  /// Active DSP configuration.
  final AnalysisConfig config;

  /// Controller for optional carrier frequency override (Hz).
  final TextEditingController carrierController;

  /// Controller for optional high-pass pre-filter cutoff (Hz).
  final TextEditingController highPassController;

  /// Controller for optional low-pass pre-filter cutoff (Hz).
  final TextEditingController lowPassController;

  /// Controller for manual window start offset (s).
  final TextEditingController windowStartController;

  /// Controller for manual window end offset (s).
  final TextEditingController windowEndController;

  /// Controller for minimum pulse duration (ms).
  final TextEditingController minPulseController;

  /// Controller for manual dash threshold (ms).
  final TextEditingController dashThresholdController;

  /// Controller for manual character gap threshold (ms).
  final TextEditingController charGapController;

  /// Controller for manual word gap threshold (ms).
  final TextEditingController wordGapController;

  /// Whether a decoded audio buffer is cached and ready for instant re-analysis.
  final bool canReanalyze;

  /// Whether parameters changed since the last analysis run.
  final bool hasPendingChanges;

  /// Whether analysis is currently in progress.
  final bool isBusy;

  /// Notifies parent when toggles or sliders update [AnalysisConfig].
  final ValueChanged<AnalysisConfig> onConfigChanged;

  /// Triggers fast re-analysis using the cached PCM audio buffer.
  final VoidCallback onReanalyze;

  /// Resets all parameters back to default constants.
  final VoidCallback onResetDefaults;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Card(
      child: ExpansionTile(
        leading: Icon(
          Icons.tune,
          size: AppConstants.iconSizeMd,
          color: theme.colorScheme.primary,
        ),
        title: Row(
          children: <Widget>[
            Expanded(
              child: Text(
                context.tr(UiStrings.advancedParametersHeader),
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            if (hasPendingChanges)
              Chip(
                visualDensity: VisualDensity.compact,
                label: Text(
                  context.tr(UiStrings.pendingChangesBadge),
                  style: theme.textTheme.labelSmall,
                ),
              ),
          ],
        ),
        childrenPadding: const EdgeInsets.fromLTRB(
          AppConstants.spacingMd,
          0.0,
          AppConstants.spacingMd,
          AppConstants.spacingMd,
        ),
        children: <Widget>[
          _SectionLabel(label: context.tr(UiStrings.sectionDetectionWindow)),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(context.tr(UiStrings.autoWindowLabel)),
            value: config.autoDetectWindow,
            onChanged: isBusy
                ? null
                : (bool val) {
                    onConfigChanged(config.copyWith(autoDetectWindow: val));
                  },
          ),
          if (config.autoDetectWindow) ...<Widget>[
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                const Expanded(
                  child: Text(
                    UiStrings.contextMarginLabel,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: AppConstants.spacingXs),
                Text(
                  '${config.contextMarginSec.toStringAsFixed(MathConstants.decimalsTwo)}${UiStrings.unitSeconds}',
                  style: const TextStyle(
                    fontFamily: AppConstants.monospaceFontFamily,
                  ),
                ),
              ],
            ),
            Slider(
              value: config.contextMarginSec.clamp(
                SignalConstants.minContextMarginSec,
                SignalConstants.maxContextMarginSec,
              ),
              min: SignalConstants.minContextMarginSec,
              max: SignalConstants.maxContextMarginSec,
              onChanged: isBusy
                  ? null
                  : (double val) {
                      onConfigChanged(config.copyWith(contextMarginSec: val));
                    },
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                const Expanded(
                  child: Text(
                    UiStrings.blockMinGapLabel,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: AppConstants.spacingXs),
                Text(
                  '${config.blockMinGapSec.toStringAsFixed(MathConstants.decimalsOne)}${UiStrings.unitSeconds}',
                  style: const TextStyle(
                    fontFamily: AppConstants.monospaceFontFamily,
                  ),
                ),
              ],
            ),
            Slider(
              value: config.blockMinGapSec.clamp(
                SignalConstants.minBlockMinGapSec,
                SignalConstants.maxBlockMinGapSec,
              ),
              min: SignalConstants.minBlockMinGapSec,
              max: SignalConstants.maxBlockMinGapSec,
              onChanged: isBusy
                  ? null
                  : (double val) {
                      onConfigChanged(config.copyWith(blockMinGapSec: val));
                    },
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                const Expanded(
                  child: Text(
                    UiStrings.blockMinPulsesLabel,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: AppConstants.spacingXs),
                Text(
                  config.blockMinPulses.toString(),
                  style: const TextStyle(
                    fontFamily: AppConstants.monospaceFontFamily,
                  ),
                ),
              ],
            ),
            Slider(
              value: config.blockMinPulses
                  .clamp(
                    SignalConstants.minBlockMinPulses,
                    SignalConstants.maxBlockMinPulses,
                  )
                  .toDouble(),
              min: SignalConstants.minBlockMinPulses.toDouble(),
              max: SignalConstants.maxBlockMinPulses.toDouble(),
              divisions: SignalConstants.maxBlockMinPulses -
                  SignalConstants.minBlockMinPulses,
              onChanged: isBusy
                  ? null
                  : (double val) {
                      onConfigChanged(
                        config.copyWith(blockMinPulses: val.round()),
                      );
                    },
            ),
          ] else ...<Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: TextField(
                    controller: windowStartController,
                    enabled: !isBusy,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                      labelText: UiStrings.windowStartLabel,
                    ),
                  ),
                ),
                const SizedBox(width: AppConstants.spacingSm),
                Expanded(
                  child: TextField(
                    controller: windowEndController,
                    enabled: !isBusy,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                      labelText: UiStrings.windowEndLabel,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppConstants.spacingSm),
          ],
          const Divider(height: AppConstants.spacingLg),
          _SectionLabel(label: context.tr(UiStrings.sectionFrequencyFilter)),
          Row(
            children: <Widget>[
              Expanded(
                child: TextField(
                  controller: carrierController,
                  enabled: !isBusy,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(
                    labelText: UiStrings.carrierFreqOverrideLabel,
                    hintText: UiStrings.autoDetectHint,
                  ),
                ),
              ),
              const SizedBox(width: AppConstants.spacingSm),
              Expanded(
                child: TextField(
                  controller: minPulseController,
                  enabled: !isBusy,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(
                    labelText: UiStrings.minPulseMsLabel,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppConstants.spacingSm),
          Row(
            children: <Widget>[
              Expanded(
                child: TextField(
                  controller: highPassController,
                  enabled: !isBusy,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(
                    labelText: UiStrings.highPassCutoffLabel,
                    hintText: UiStrings.offHint,
                  ),
                ),
              ),
              const SizedBox(width: AppConstants.spacingSm),
              Expanded(
                child: TextField(
                  controller: lowPassController,
                  enabled: !isBusy,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(
                    labelText: UiStrings.lowPassCutoffLabel,
                    hintText: UiStrings.offHint,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppConstants.spacingSm),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              const Expanded(
                child: Text(
                  UiStrings.bandpassWidthLabel,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: AppConstants.spacingXs),
              Text(
                '${config.bandpassHalfWidthHz.toStringAsFixed(MathConstants.decimalsZero)}${UiStrings.unitHz}',
                style: const TextStyle(
                  fontFamily: AppConstants.monospaceFontFamily,
                ),
              ),
            ],
          ),
          Slider(
            value: config.bandpassHalfWidthHz.clamp(
              SignalConstants.minBandpassHalfWidthHz,
              SignalConstants.maxBandpassHalfWidthHz,
            ),
            min: SignalConstants.minBandpassHalfWidthHz,
            max: SignalConstants.maxBandpassHalfWidthHz,
            onChanged: isBusy
                ? null
                : (double val) {
                    onConfigChanged(config.copyWith(bandpassHalfWidthHz: val));
                  },
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text(UiStrings.harmonicRejectionLabel),
            value: config.enableHarmonicRejection,
            onChanged: isBusy
                ? null
                : (bool val) {
                    onConfigChanged(
                      config.copyWith(enableHarmonicRejection: val),
                    );
                  },
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              const Expanded(
                child: Text(
                  UiStrings.thresholdRatioLabel,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: AppConstants.spacingXs),
              Text(
                '${(config.thresholdRatio * MathConstants.doubleOneHundred).toStringAsFixed(MathConstants.decimalsZero)}${UiStrings.unitPercent}',
                style: const TextStyle(
                  fontFamily: AppConstants.monospaceFontFamily,
                ),
              ),
            ],
          ),
          Slider(
            value: config.thresholdRatio.clamp(
              SignalConstants.minThresholdRatio,
              SignalConstants.maxThresholdRatio,
            ),
            min: SignalConstants.minThresholdRatio,
            max: SignalConstants.maxThresholdRatio,
            onChanged: isBusy
                ? null
                : (double val) {
                    onConfigChanged(config.copyWith(thresholdRatio: val));
                  },
          ),
          const Divider(height: AppConstants.spacingLg),
          _SectionLabel(label: context.tr(UiStrings.sectionPulseTiming)),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(context.tr(UiStrings.autoTimingLabel)),
            value: config.autoDetectTiming,
            onChanged: isBusy
                ? null
                : (bool val) {
                    onConfigChanged(config.copyWith(autoDetectTiming: val));
                  },
          ),
          if (!config.autoDetectTiming) ...<Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: TextField(
                    controller: dashThresholdController,
                    enabled: !isBusy,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                      labelText: UiStrings.dashThresholdMsLabel,
                    ),
                  ),
                ),
                const SizedBox(width: AppConstants.spacingXs),
                Expanded(
                  child: TextField(
                    controller: charGapController,
                    enabled: !isBusy,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                      labelText: UiStrings.charGapMsLabel,
                    ),
                  ),
                ),
                const SizedBox(width: AppConstants.spacingXs),
                Expanded(
                  child: TextField(
                    controller: wordGapController,
                    enabled: !isBusy,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                      labelText: UiStrings.wordGapMsLabel,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppConstants.spacingSm),
          ],
          const SizedBox(height: AppConstants.spacingXs),
          Row(
            children: <Widget>[
              Expanded(
                child: OutlinedButton(
                  onPressed: isBusy ? null : onResetDefaults,
                  child: const Text(UiStrings.resetDefaultsButton),
                ),
              ),
              if (canReanalyze) ...<Widget>[
                const SizedBox(width: AppConstants.spacingSm),
                Expanded(
                  child: hasPendingChanges
                      ? FilledButton(
                          onPressed: isBusy ? null : onReanalyze,
                          child: Text(context.tr(UiStrings.reanalyzeButton)),
                        )
                      : FilledButton.tonal(
                          onPressed: isBusy ? null : onReanalyze,
                          child: Text(context.tr(UiStrings.reanalyzeButton)),
                        ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Align(
      alignment: Alignment.centerLeft,
      child: Padding(
        padding: const EdgeInsets.only(bottom: AppConstants.spacingXxs),
        child: Text(
          label,
          style: theme.textTheme.labelMedium?.copyWith(
            color: theme.colorScheme.primary,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}
