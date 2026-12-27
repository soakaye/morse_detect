import 'package:material_ui/material_ui.dart';

import '../../constants/app_constants.dart';
import '../../constants/ui_strings.dart';
import '../../services/audio/demo_morse_synthesizer.dart';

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
                  UiStrings.inputSourceHeader,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppConstants.spacingSm),
            SegmentedButton<InputSourceMode>(
              segments: const <ButtonSegment<InputSourceMode>>[
                ButtonSegment<InputSourceMode>(
                  value: InputSourceMode.file,
                  label: Text(UiStrings.tabAudioFile),
                  icon: Icon(Icons.folder_open),
                ),
                ButtonSegment<InputSourceMode>(
                  value: InputSourceMode.url,
                  label: Text(UiStrings.tabAudioUrl),
                  icon: Icon(Icons.link),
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
              _buildFileSelector(theme)
            else
              TextField(
                controller: urlController,
                enabled: !isBusy,
                keyboardType: TextInputType.url,
                decoration: const InputDecoration(
                  labelText: UiStrings.urlFieldLabel,
                  hintText: UiStrings.urlFieldHint,
                  prefixIcon: Icon(Icons.public),
                ),
              ),
            const SizedBox(height: AppConstants.spacingSm),
            Row(
              children: <Widget>[
                Expanded(
                  child: TextField(
                    controller: clipStartController,
                    enabled: !isBusy,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                      labelText: UiStrings.clipStartLabel,
                      hintText: UiStrings.optionalHint,
                    ),
                  ),
                ),
                const SizedBox(width: AppConstants.spacingSm),
                Expanded(
                  child: TextField(
                    controller: clipDurationController,
                    enabled: !isBusy,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                      labelText: UiStrings.clipDurationLabel,
                      hintText: UiStrings.optionalHint,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppConstants.spacingMd),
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
                  isBusy ? UiStrings.analyzingStatus : UiStrings.analyzeButton,
                ),
              ),
            ),
            if (showDemoSelector && demoOptions.isNotEmpty) ...<Widget>[
              const SizedBox(height: AppConstants.spacingSm),
              InputDecorator(
                decoration: const InputDecoration(
                  labelText: UiStrings.demoSampleSelectorLabel,
                  isDense: true,
                  contentPadding: EdgeInsets.symmetric(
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
                label: const Text(UiStrings.loadDemoSampleButton),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildFileSelector(ThemeData theme) {
    final bool hasFile =
        selectedFileLabel != null && selectedFileLabel!.isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        OutlinedButton.icon(
          onPressed: isBusy ? null : onPickFile,
          icon: const Icon(Icons.upload_file),
          label: const Text(UiStrings.selectAudioFileButton),
        ),
        const SizedBox(height: AppConstants.spacingXs),
        Container(
          padding: const EdgeInsets.all(AppConstants.spacingSm),
          decoration: BoxDecoration(
            color: theme.colorScheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(AppConstants.radiusSm),
          ),
          child: Text(
            hasFile ? selectedFileLabel! : UiStrings.noFileSelectedHint,
            maxLines: AppConstants.maxLinesTwo,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall?.copyWith(
              fontFamily: hasFile ? AppConstants.monospaceFontFamily : null,
            ),
          ),
        ),
      ],
    );
  }
}
