import 'package:material_ui/material_ui.dart';

import '../../constants/app_constants.dart';
import '../../constants/chart_constants.dart';
import '../../constants/morse_tables.dart';
import '../../constants/ui_strings.dart';
import '../../models/abbreviation_entry.dart';
import '../../models/morse_language.dart';
import '../theme/app_l10n.dart';

/// Filter mode for browsing the abbreviation definition table.
enum AbbreviationFilter {
  /// Show all English and Japanese entries.
  all,

  /// Show only English CW abbreviations.
  english,

  /// Show only Japanese Wabun CW abbreviations.
  japanese,
}

/// Editable abbreviation definition table supporting search, language filtering,
/// add/edit/delete CRUD dialogs, reset-to-defaults, and JSON import/export.
class AbbreviationsTab extends StatefulWidget {
  /// Creates an [AbbreviationsTab].
  const AbbreviationsTab({
    super.key,
    required this.entries,
    required this.onAdd,
    required this.onUpdate,
    required this.onDelete,
    required this.onResetDefaults,
    required this.onImportJson,
    required this.onExportJson,
  });

  /// Active abbreviation definitions.
  final List<AbbreviationEntry> entries;

  /// Adds a new abbreviation definition.
  final Future<void> Function({
    required MorseLanguage language,
    required String code,
    required String expansion,
    required List<String> aliases,
  }) onAdd;

  /// Updates an existing abbreviation definition.
  final Future<void> Function(AbbreviationEntry updated) onUpdate;

  /// Deletes an abbreviation definition by ID.
  final Future<void> Function(String id) onDelete;

  /// Restores built-in default definitions.
  final Future<void> Function() onResetDefaults;

  /// Opens file picker to import abbreviation definitions JSON.
  final Future<void> Function() onImportJson;

  /// Exports active abbreviation definitions to JSON.
  final Future<void> Function() onExportJson;

  @override
  State<AbbreviationsTab> createState() => _AbbreviationsTabState();
}

class _AbbreviationsTabState extends State<AbbreviationsTab> {
  final TextEditingController _searchController = TextEditingController();
  AbbreviationFilter _filter = AbbreviationFilter.all;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final List<AbbreviationEntry> filtered = _filterEntries();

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
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(AppConstants.spacingSm),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Wrap(
                        spacing: AppConstants.spacingSm,
                        runSpacing: AppConstants.spacingXs,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        alignment: WrapAlignment.spaceBetween,
                        children: <Widget>[
                          Text(
                            '${UiStrings.abbreviationsHeader}${UiStrings.openParen}${filtered.length}${UiStrings.closeParen}',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Wrap(
                            spacing: AppConstants.spacingXs,
                            runSpacing: AppConstants.spacingXs,
                            children: <Widget>[
                              FilledButton.icon(
                                onPressed: () => _openEditorDialog(null),
                                icon: const Icon(
                                  Icons.add,
                                  size: AppConstants.iconSizeSm,
                                ),
                                label: const Text(
                                  UiStrings.addAbbreviationButton,
                                ),
                              ),
                              OutlinedButton.icon(
                                onPressed: widget.onImportJson,
                                icon: const Icon(
                                  Icons.file_upload_outlined,
                                  size: AppConstants.iconSizeSm,
                                ),
                                label: const Text(UiStrings.importJsonButton),
                              ),
                              OutlinedButton.icon(
                                onPressed: widget.onExportJson,
                                icon: const Icon(
                                  Icons.file_download_outlined,
                                  size: AppConstants.iconSizeSm,
                                ),
                                label:
                                    const Text(UiStrings.exportAbbrevJsonButton),
                              ),
                              OutlinedButton.icon(
                                onPressed: _confirmReset,
                                icon: const Icon(
                                  Icons.restore,
                                  size: AppConstants.iconSizeSm,
                                ),
                                label: const Text(UiStrings.resetAbbrevButton),
                              ),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: AppConstants.spacingSm),
                      Wrap(
                        spacing: AppConstants.spacingSm,
                        runSpacing: AppConstants.spacingXs,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: <Widget>[
                          SegmentedButton<AbbreviationFilter>(
                            segments: const <ButtonSegment<AbbreviationFilter>>[
                              ButtonSegment<AbbreviationFilter>(
                                value: AbbreviationFilter.all,
                                label: Text(UiStrings.filterAll),
                              ),
                              ButtonSegment<AbbreviationFilter>(
                                value: AbbreviationFilter.english,
                                label: Text(UiStrings.languageEnglish),
                              ),
                              ButtonSegment<AbbreviationFilter>(
                                value: AbbreviationFilter.japanese,
                                label: Text(UiStrings.languageJapanese),
                              ),
                            ],
                            selected: <AbbreviationFilter>{_filter},
                            onSelectionChanged: (Set<AbbreviationFilter> sel) {
                              if (sel.isNotEmpty) {
                                setState(() {
                                  _filter = sel.first;
                                });
                              }
                            },
                          ),
                          ConstrainedBox(
                            constraints: const BoxConstraints(
                              maxWidth: AppConstants.sidebarWidth,
                            ),
                            child: TextField(
                              controller: _searchController,
                              onChanged: (_) => setState(() {}),
                              decoration: const InputDecoration(
                                hintText: UiStrings.searchAbbreviationsHint,
                                prefixIcon: Icon(Icons.search),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: AppConstants.spacingXs),
              Expanded(
                child: Card(
                  child: filtered.isEmpty
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(AppConstants.spacingLg),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                Icon(
                                  Icons.search_off,
                                  size: AppConstants.iconSizeLg,
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                                const SizedBox(height: AppConstants.spacingXs),
                                Text(
                                  context.tr(UiStrings.emptySearchTitle),
                                  style: theme.textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                if (_searchController.text.isNotEmpty) ...<Widget>[
                                  const SizedBox(height: AppConstants.spacingXs),
                                  TextButton(
                                    onPressed: () {
                                      setState(() {
                                        _searchController.clear();
                                      });
                                    },
                                    child: Text(
                                      context.tr(UiStrings.clearSearchButton),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        )
                      : ListView.separated(
                    padding: const EdgeInsets.all(AppConstants.spacingSm),
                    itemCount: filtered.length,
                    separatorBuilder: (_, _) => const Divider(
                      height: AppConstants.borderWidthThin,
                    ),
                    itemBuilder: (BuildContext context, int index) {
                      final AbbreviationEntry entry = filtered[index];
                      final Color badgeColor =
                          entry.language == MorseLanguage.english
                              ? const Color(ChartConstants.colorAccentEmerald)
                              : const Color(ChartConstants.colorAccentAmber);
                      return ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: AppConstants.spacingXs,
                        ),
                        leading: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppConstants.spacingSm,
                            vertical: AppConstants.spacingXxs,
                          ),
                          decoration: BoxDecoration(
                            color: badgeColor.withValues(
                              alpha: AppConstants.opacitySubtle,
                            ),
                            borderRadius: BorderRadius.circular(
                              AppConstants.radiusSm,
                            ),
                            border: Border.all(
                              color: badgeColor.withValues(
                                alpha: AppConstants.opacityBorder,
                              ),
                            ),
                          ),
                          child: Text(
                            entry.code,
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontFamily: AppConstants.monospaceFontFamily,
                              color: badgeColor,
                            ),
                          ),
                        ),
                        title: Text(
                          entry.expansion,
                          style: theme.textTheme.bodyLarge?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        subtitle: Text(
                          '${entry.language.displayLabel} ${entry.isDefault ? UiStrings.badgeDefault : UiStrings.badgeCustom}${entry.aliases.isNotEmpty ? ' ${UiStrings.aliasesPrefix}${entry.aliases.join(MorseTables.aliasDisplaySeparator)}' : ''}',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            IconButton(
                              onPressed: () => _openEditorDialog(entry),
                              icon: const Icon(
                                Icons.edit_outlined,
                                size: AppConstants.iconSizeSm,
                              ),
                              tooltip: context.tr(UiStrings.editTooltip),
                            ),
                            IconButton(
                              onPressed: () => _confirmDelete(entry),
                              icon: const Icon(
                                Icons.delete_outline,
                                size: AppConstants.iconSizeSm,
                              ),
                              tooltip: context.tr(UiStrings.deleteTooltip),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<AbbreviationEntry> _filterEntries() {
    final String query = _searchController.text.trim().toLowerCase();
    return widget.entries.where((AbbreviationEntry entry) {
      if (_filter == AbbreviationFilter.english &&
          entry.language != MorseLanguage.english) {
        return false;
      }
      if (_filter == AbbreviationFilter.japanese &&
          entry.language != MorseLanguage.japanese) {
        return false;
      }
      if (query.isEmpty) {
        return true;
      }
      final bool codeHit = entry.code.toLowerCase().contains(query);
      final bool expHit = entry.expansion.toLowerCase().contains(query);
      final bool aliasHit = entry.aliases.any(
        (String alias) => alias.toLowerCase().contains(query),
      );
      return codeHit || expHit || aliasHit;
    }).toList(growable: false);
  }

  Future<void> _openEditorDialog(AbbreviationEntry? existing) async {
    MorseLanguage selectedLang = existing?.language ?? MorseLanguage.english;
    final TextEditingController codeCtrl =
        TextEditingController(text: existing?.code ?? '');
    final TextEditingController expansionCtrl =
        TextEditingController(text: existing?.expansion ?? '');
    final TextEditingController aliasesCtrl = TextEditingController(
      text: existing?.aliases.join(MorseTables.aliasDisplaySeparator) ?? '',
    );
    String? dialogError;

    await showDialog<void>(
      context: context,
      builder: (BuildContext dialogContext) {
        return StatefulBuilder(
          builder: (BuildContext ctx, StateSetter setDialogState) {
            return AlertDialog(
              title: Text(
                existing == null
                    ? UiStrings.addAbbreviationTitle
                    : UiStrings.editAbbreviationTitle,
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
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
                      selected: <MorseLanguage>{selectedLang},
                      onSelectionChanged: (Set<MorseLanguage> sel) {
                        if (sel.isNotEmpty) {
                          setDialogState(() {
                            selectedLang = sel.first;
                          });
                        }
                      },
                    ),
                    const SizedBox(height: AppConstants.spacingSm),
                    TextField(
                      controller: codeCtrl,
                      decoration: const InputDecoration(
                        labelText: UiStrings.abbrevCodeLabel,
                      ),
                    ),
                    const SizedBox(height: AppConstants.spacingSm),
                    TextField(
                      controller: expansionCtrl,
                      decoration: const InputDecoration(
                        labelText: UiStrings.abbrevExpansionLabel,
                      ),
                    ),
                    const SizedBox(height: AppConstants.spacingSm),
                    TextField(
                      controller: aliasesCtrl,
                      decoration: const InputDecoration(
                        labelText: UiStrings.abbrevAliasesLabel,
                      ),
                    ),
                    if (dialogError != null) ...<Widget>[
                      const SizedBox(height: AppConstants.spacingXs),
                      Text(
                        dialogError!,
                        style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
                              color: Theme.of(ctx).colorScheme.error,
                            ),
                      ),
                    ],
                  ],
                ),
              ),
              actions: <Widget>[
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: const Text(UiStrings.cancelButton),
                ),
                FilledButton(
                  onPressed: () async {
                    final String code = codeCtrl.text.trim();
                    final String exp = expansionCtrl.text.trim();
                    if (code.isEmpty || exp.isEmpty) {
                      setDialogState(() {
                        dialogError = UiStrings.errorAbbrevRequiredFields;
                      });
                      return;
                    }
                    final List<String> aliases = aliasesCtrl.text
                        .split(MorseTables.aliasSeparator)
                        .map((String s) => s.trim())
                        .where((String s) => s.isNotEmpty)
                        .toList();

                    if (existing == null) {
                      await widget.onAdd(
                        language: selectedLang,
                        code: code,
                        expansion: exp,
                        aliases: aliases,
                      );
                    } else {
                      await widget.onUpdate(
                        existing.copyWith(
                          language: selectedLang,
                          code: code,
                          expansion: exp,
                          aliases: aliases,
                          isDefault: false,
                        ),
                      );
                    }
                    if (dialogContext.mounted) {
                      Navigator.of(dialogContext).pop();
                    }
                  },
                  child: const Text(UiStrings.saveButton),
                ),
              ],
            );
          },
        );
      },
    );

    codeCtrl.dispose();
    expansionCtrl.dispose();
    aliasesCtrl.dispose();
  }

  Future<void> _confirmDelete(AbbreviationEntry entry) async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          title: Text(dialogContext.tr(UiStrings.confirmDeleteAbbrevTitle)),
          content: Text(
            '${dialogContext.tr(UiStrings.confirmDeleteAbbrevBody)}\n${entry.code}${UiStrings.annotationArrow}${entry.expansion}',
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(dialogContext.tr(UiStrings.cancelButton)),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(dialogContext.tr(UiStrings.deleteTooltip)),
            ),
          ],
        );
      },
    );
    if (confirmed == true) {
      await widget.onDelete(entry.id);
    }
  }

  Future<void> _confirmReset() async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          title: const Text(UiStrings.confirmResetTitle),
          content: const Text(UiStrings.confirmResetBody),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text(UiStrings.cancelButton),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text(UiStrings.resetConfirmButton),
            ),
          ],
        );
      },
    );
    if (confirmed == true) {
      await widget.onResetDefaults();
    }
  }
}
