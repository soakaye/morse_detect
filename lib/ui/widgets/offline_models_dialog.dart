import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../constants/app_constants.dart';
import '../../constants/chart_constants.dart';
import '../../constants/translation_constants.dart';
import '../../constants/ui_strings.dart';
import '../../models/translation_language.dart';
import '../../models/translation_models.dart';
import '../../services/translation/conversation_translation_service.dart';

/// Dialog allowing Android/iOS users to explicitly download or delete
/// on-device Google ML Kit translation models.
class OfflineModelsDialog extends StatefulWidget {
  /// Creates an [OfflineModelsDialog].
  const OfflineModelsDialog({
    super.key,
    required this.translationService,
    required this.onShowMessage,
  });

  /// Translation service used to inspect, download, and delete models.
  final ConversationTranslationService translationService;

  /// Callback used to report download/delete results via SnackBar.
  final ValueChanged<String> onShowMessage;

  @override
  State<OfflineModelsDialog> createState() => _OfflineModelsDialogState();
}

class _OfflineModelsDialogState extends State<OfflineModelsDialog> {
  List<OfflineModelStatus> _statuses = <OfflineModelStatus>[];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    unawaited(_refreshStatuses());
  }

  Future<void> _refreshStatuses() async {
    final List<OfflineModelStatus> loaded =
        await widget.translationService.loadAllModelStatuses();
    if (!mounted) {
      return;
    }
    setState(() {
      _statuses = loaded;
      _isLoading = false;
    });
  }

  Future<void> _handleDownload(TranslationLanguage lang) async {
    _updateStatus(
      lang,
      (OfflineModelStatus s) => s.copyWith(isDownloading: true),
    );
    try {
      final bool ok = await widget.translationService.downloadModel(lang);
      if (!mounted) {
        return;
      }
      _updateStatus(
        lang,
        (OfflineModelStatus s) => s.copyWith(
          isDownloaded: ok ? true : s.isDownloaded,
          isDownloading: false,
        ),
      );
      widget.onShowMessage(
        ok
            ? '${UiStrings.modelDownloadSuccessPrefix}${lang.displayLabel}'
            : '${UiStrings.modelDownloadFailedPrefix}${lang.displayLabel}',
      );
    } catch (_) {
      if (!mounted) {
        return;
      }
      _updateStatus(
        lang,
        (OfflineModelStatus s) => s.copyWith(isDownloading: false),
      );
      widget.onShowMessage(
        '${UiStrings.modelDownloadFailedPrefix}${lang.displayLabel}',
      );
    }
  }

  Future<void> _handleDelete(TranslationLanguage lang) async {
    _updateStatus(
      lang,
      (OfflineModelStatus s) => s.copyWith(isDownloading: true),
    );
    try {
      final bool ok = await widget.translationService.deleteModel(lang);
      if (!mounted) {
        return;
      }
      _updateStatus(
        lang,
        (OfflineModelStatus s) => s.copyWith(
          isDownloaded: ok ? false : s.isDownloaded,
          isDownloading: false,
        ),
      );
      if (ok) {
        widget.onShowMessage(
          '${UiStrings.modelDeleteSuccessPrefix}${lang.displayLabel}',
        );
      }
    } catch (_) {
      if (!mounted) {
        return;
      }
      _updateStatus(
        lang,
        (OfflineModelStatus s) => s.copyWith(isDownloading: false),
      );
    }
  }

  void _updateStatus(
    TranslationLanguage lang,
    OfflineModelStatus Function(OfflineModelStatus current) transform,
  ) {
    setState(() {
      _statuses = _statuses
          .map(
            (OfflineModelStatus item) =>
                item.language == lang ? transform(item) : item,
          )
          .toList(growable: false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return AlertDialog(
      title: const Text(UiStrings.offlineModelsDialogTitle),
      content: ConstrainedBox(
        constraints: const BoxConstraints(
          maxWidth: TranslationConstants.dialogMaxWidth,
          maxHeight: TranslationConstants.dialogMaxHeight,
        ),
        child: SizedBox(
          width: double.maxFinite,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(
                UiStrings.offlineModelsDialogSubtitle,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurface
                      .withValues(alpha: AppConstants.opacityMuted),
                ),
              ),
              const SizedBox(height: AppConstants.spacingSm),
              Flexible(
                child: _isLoading
                    ? const Center(child: CircularProgressIndicator())
                    : ListView.separated(
                        shrinkWrap: true,
                        itemCount: _statuses.length,
                        separatorBuilder: (_, _) => const Divider(
                          height: AppConstants.borderWidthThin,
                        ),
                        itemBuilder: (BuildContext context, int index) {
                          final OfflineModelStatus status = _statuses[index];
                          return _buildRow(theme, status);
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text(UiStrings.closeButton),
        ),
      ],
    );
  }

  Widget _buildRow(ThemeData theme, OfflineModelStatus status) {
    final String statusText = status.isDownloading
        ? UiStrings.modelStatusDownloading
        : (status.isDownloaded
            ? UiStrings.modelStatusDownloaded
            : UiStrings.modelStatusNotDownloaded);
    final Color statusColor = status.isDownloaded
        ? const Color(ChartConstants.colorAccentEmerald)
        : theme.colorScheme.onSurface
            .withValues(alpha: AppConstants.opacityMuted);

    return ListTile(
      dense: true,
      contentPadding: EdgeInsets.zero,
      title: Text(
        status.language.displayLabel,
        style: theme.textTheme.bodyMedium?.copyWith(
          fontWeight: FontWeight.w600,
        ),
      ),
      subtitle: Text(
        statusText,
        style: theme.textTheme.bodySmall?.copyWith(color: statusColor),
      ),
      trailing: status.isDownloading
          ? const SizedBox(
              width: TranslationConstants.inlineSpinnerSize,
              height: TranslationConstants.inlineSpinnerSize,
              child: CircularProgressIndicator(
                strokeWidth: TranslationConstants.inlineSpinnerStrokeWidth,
              ),
            )
          : status.isDownloaded
              ? IconButton(
                  onPressed: () => unawaited(_handleDelete(status.language)),
                  icon: const Icon(Icons.delete_outline),
                  tooltip: UiStrings.deleteModelTooltip,
                )
              : TextButton(
                  onPressed: () => unawaited(_handleDownload(status.language)),
                  child: const Text(UiStrings.downloadModelButton),
                ),
    );
  }
}
