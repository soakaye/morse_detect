import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../constants/app_constants.dart';
import '../../constants/ui_strings.dart';
import '../../services/platform_io.dart';
import '../theme/app_l10n.dart';

/// Compact footer shown across all tabs clarifying that this app is a casual
/// hobby project, plus a GitHub repository link on web builds.
class AppDisclaimerFooter extends StatelessWidget {
  /// Creates an [AppDisclaimerFooter].
  const AppDisclaimerFooter({
    super.key,
    this.showGithubLink = kIsWeb,
    this.onOpenGithub,
  });

  /// Whether to render the GitHub repository link (defaults to [kIsWeb]).
  final bool showGithubLink;

  /// Optional override invoked when tapping the GitHub link.
  final VoidCallback? onOpenGithub;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final Color mutedColor = theme.colorScheme.onSurface
        .withValues(alpha: AppConstants.opacityMuted);

    return Material(
      color: theme.colorScheme.surfaceContainerLow,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(
              color: theme.colorScheme.outlineVariant
                  .withValues(alpha: AppConstants.opacityBorder),
            ),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppConstants.spacingSm,
            vertical: AppConstants.spacingXxs,
          ),
          child: Row(
            children: <Widget>[
              Icon(
                Icons.info_outline,
                size: AppConstants.iconSizeSm,
                color: mutedColor,
              ),
              const SizedBox(width: AppConstants.spacingXxs),
              Expanded(
                child: Text(
                  context.tr(UiStrings.hobbyDisclaimerText),
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: mutedColor,
                  ),
                ),
              ),
              if (showGithubLink) ...<Widget>[
                const SizedBox(width: AppConstants.spacingXs),
                TextButton.icon(
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppConstants.spacingXs,
                    ),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  onPressed: onOpenGithub ??
                      () => PlatformIo.openExternalUrl(
                            AppConstants.githubRepoUrl,
                          ),
                  icon: const Icon(
                    Icons.open_in_new,
                    size: AppConstants.iconSizeSm,
                  ),
                  label: Text(
                    context.tr(UiStrings.githubLinkLabel),
                    style: theme.textTheme.labelSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: theme.colorScheme.primary,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
