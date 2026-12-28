import 'package:material_ui/material_ui.dart';

import '../../constants/app_constants.dart';
import '../../constants/ui_strings.dart';
import '../../services/audio/demo_morse_synthesizer.dart';
import '../theme/app_l10n.dart';

/// Input source mode selector (local audio file or remote audio/media URL).
enum InputSourceMode {
  /// Local audio file picked from the device filesystem.
  file,

  /// Remote direct audio URL or supported media stream URL.
  url,
}

/// Panel allowing users to choose an audio file or enter an audio URL with
/// optional clip bounds and trigger analysis.
class InputSourcePanel extends StatelessWidget {
  /// Creates an [InputSourcePanel].
  const InputSourcePanel({
    super.key,
    required this.mode,
    required this.selectedFileLabel,
    required this.urlController,
    required this.clipStartController,
    required this.clipDurationController,
    required this.isBusy,
    required this.onModeChanged,
    required this.onPickFile,
    this.onClearFile,
    required this.onAnalyze,
    required this.onLoadDemoSample,
    this.showDemoSelector = false,
    this.demoOptions = const <DemoSampleOption>[],
    this.selectedDemoId,
    this.onDemoSelected,
  });

  /// Currently active input mode.
  final InputSourceMode mode;

  /// Selected local audio file label or path, if any.
  final String? selectedFileLabel;

  /// Controller for the remote audio/media URL field.
  final TextEditingController urlController;

  /// Controller for optional clip start offset in seconds.
  final TextEditingController clipStartController;

  /// Controller for optional clip duration in seconds.
  final TextEditingController clipDurationController;

  /// Whether audio loading or DSP analysis is currently running.
  final bool isBusy;

  /// Called when switching between file and URL modes.
  final ValueChanged<InputSourceMode> onModeChanged;

  /// Called when the user taps the file chooser button.
  final VoidCallback onPickFile;

  /// Called when the user clears the currently selected audio file.
  final VoidCallback? onClearFile;

  /// Called when the user taps the primary analyze button.
  final VoidCallback onAnalyze;

  /// Called when the user loads the selected demo sample.
  final VoidCallback onLoadDemoSample;

  /// Whether to show the debug-only demo sample selector and load button.
  final bool showDemoSelector;

  /// Available demo samples (built-in presets and discovered `assets/demo/` files).
  final List<DemoSampleOption> demoOptions;

  /// Identifier of the currently selected demo sample option.
  final String? selectedDemoId;

  /// Called when the user selects a different demo sample option.
  final ValueChanged<String>? onDemoSelected;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppConstants.spacingMd),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                Icon(
                  Icons.audiotrack,
                  size: AppConstants.iconSizeMd,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(width: AppConstants.spacingXs),
                Text(
                  context.tr(UiStrings.inputSourceHeader),
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppConstants.spacingSm),
            SegmentedButton<InputSourceMode>(
              segments: <ButtonSegment<InputSourceMode>>[
                ButtonSegment<InputSourceMode>(
                  value: InputSourceMode.file,
                  label: Text(context.tr(UiStrings.tabAudioFile)),
                  icon: const Icon(Icons.folder_open),
                ),
                ButtonSegment<InputSourceMode>(
                  value: InputSourceMode.url,
                  label: Text(context.tr(UiStrings.tabAudioUrl)),
                  icon: const Icon(Icons.link),
                ),
              ],
              selected: <InputSourceMode>{mode},
              onSelectionChanged: isBusy
                  ? null
                  : (Set<InputSourceMode> selection) {
                      if (selection.isNotEmpty) {
                        onModeChanged(selection.first);
                      }
                    },
            ),
            const SizedBox(height: AppConstants.spacingMd),
            if (mode == InputSourceMode.file)
              _buildFileSelector(context, theme)
            else
              _buildClearableTextField(
                context: context,
                controller: urlController,
                keyboardType: TextInputType.url,
                labelText: context.tr(UiStrings.urlFieldLabel),
                hintText: context.tr(UiStrings.urlFieldHint),
                prefixIcon: const Icon(Icons.public),
              ),
            const SizedBox(height: AppConstants.spacingXs),
            Theme(
              data: theme.copyWith(dividerColor: Colors.transparent),
              child: ExpansionTile(
                tilePadding: EdgeInsets.zero,
                childrenPadding: const EdgeInsets.only(
                  top: AppConstants.spacingXs,
                  bottom: AppConstants.spacingXs,
                ),
                title: Text(
                  context.tr(UiStrings.clipRangeOptionalLabel),
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: theme.colorScheme.onSurface
                        .withValues(alpha: AppConstants.opacityMuted),
                  ),
                ),
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: _buildClearableTextField(
                          context: context,
                          controller: clipStartController,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          labelText: context.tr(UiStrings.clipStartLabel),
                          hintText: context.tr(UiStrings.optionalHint),
                        ),
                      ),
                      const SizedBox(width: AppConstants.spacingSm),
                      Expanded(
                        child: _buildClearableTextField(
                          context: context,
                          controller: clipDurationController,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          labelText: context.tr(UiStrings.clipDurationLabel),
                          hintText: context.tr(UiStrings.optionalHint),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppConstants.spacingXs),
            SizedBox(
              height: AppConstants.buttonMinHeight,
              child: FilledButton.icon(
                onPressed: isBusy ? null : onAnalyze,
                icon: isBusy
                    ? const SizedBox(
                        width: AppConstants.progressIndicatorSize,
                        height: AppConstants.progressIndicatorSize,
                        child: CircularProgressIndicator(
                          strokeWidth: AppConstants.progressStrokeWidth,
                        ),
                      )
                    : const Icon(Icons.analytics_outlined),
                label: Text(
                  isBusy
                      ? context.tr(UiStrings.analyzingStatus)
                      : context.tr(UiStrings.analyzeButton),
                ),
              ),
            ),
            if (showDemoSelector && demoOptions.isNotEmpty) ...<Widget>[
              const SizedBox(height: AppConstants.spacingSm),
              InputDecorator(
                decoration: InputDecoration(
                  labelText: context.tr(UiStrings.demoSampleSelectorLabel),
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: AppConstants.spacingXs,
                    vertical: AppConstants.spacingXxs,
                  ),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    isExpanded: true,
                    isDense: true,
                    value: demoOptions.any(
                      (DemoSampleOption opt) => opt.id == selectedDemoId,
                    )
                        ? selectedDemoId
                        : demoOptions.first.id,
                    items: demoOptions
                        .map(
                          (DemoSampleOption option) =>
                              DropdownMenuItem<String>(
                            value: option.id,
                            child: Text(
                              option.label,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        )
                        .toList(growable: false),
                    onChanged: isBusy || onDemoSelected == null
                        ? null
                        : (String? nextId) {
                            if (nextId != null) {
                              onDemoSelected!(nextId);
                            }
                          },
                  ),
                ),
              ),
              const SizedBox(height: AppConstants.spacingXs),
              OutlinedButton.icon(
                onPressed: isBusy ? null : onLoadDemoSample,
                icon: const Icon(
                  Icons.science_outlined,
                  size: AppConstants.iconSizeSm,
                ),
                label: Text(context.tr(UiStrings.loadDemoSampleButton)),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildClearableTextField({
    required BuildContext context,
    required TextEditingController controller,
    required TextInputType keyboardType,
    required String labelText,
    required String hintText,
    Widget? prefixIcon,
  }) {
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: controller,
      builder: (
        BuildContext context,
        TextEditingValue value,
        Widget? _,
      ) {
        return TextField(
          controller: controller,
          enabled: !isBusy,
          keyboardType: keyboardType,
          decoration: InputDecoration(
            labelText: labelText,
            hintText: hintText,
            prefixIcon: prefixIcon,
            suffixIcon: value.text.isEmpty
                ? null
                : IconButton(
                    onPressed: isBusy ? null : controller.clear,
                    icon: const Icon(
                      Icons.clear,
                      size: AppConstants.iconSizeSm,
                    ),
                    tooltip: context.tr(UiStrings.clearFieldTooltip),
                  ),
          ),
        );
      },
    );
  }

  Widget _buildFileSelector(BuildContext context, ThemeData theme) {
    final bool hasFile =
        selectedFileLabel != null && selectedFileLabel!.isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        OutlinedButton.icon(
          onPressed: isBusy ? null : onPickFile,
          icon: const Icon(Icons.upload_file),
          label: Text(context.tr(UiStrings.selectAudioFileButton)),
        ),
        const SizedBox(height: AppConstants.spacingXs),
        Container(
          padding: EdgeInsets.fromLTRB(
            AppConstants.spacingSm,
            hasFile ? AppConstants.spacingXxs : AppConstants.spacingSm,
            hasFile ? AppConstants.spacingXxs : AppConstants.spacingSm,
            hasFile ? AppConstants.spacingXxs : AppConstants.spacingSm,
          ),
          decoration: BoxDecoration(
            color: theme.colorScheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(AppConstants.radiusSm),
          ),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  hasFile
                      ? selectedFileLabel!
                      : context.tr(UiStrings.noFileSelectedHint),
                  maxLines: AppConstants.maxLinesTwo,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontFamily:
                        hasFile ? AppConstants.monospaceFontFamily : null,
                  ),
                ),
              ),
              if (hasFile && onClearFile != null)
                IconButton(
                  onPressed: isBusy ? null : onClearFile,
                  icon: const Icon(
                    Icons.close,
                    size: AppConstants.iconSizeSm,
                  ),
                  tooltip: context.tr(UiStrings.clearFileTooltip),
                  visualDensity: VisualDensity.compact,
                ),
            ],
          ),
        ),
      ],
    );
  }
}
