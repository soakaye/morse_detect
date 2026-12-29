import 'package:material_ui/material_ui.dart';

import '../../constants/app_constants.dart';
import '../../constants/ui_strings.dart';
import '../theme/app_l10n.dart';

/// Top AppBar shared across desktop and mobile HomeScreen layouts.
class HomeAppBar extends StatelessWidget implements PreferredSizeWidget {
  /// Creates a [HomeAppBar].
  const HomeAppBar({
    super.key,
    required this.showExportJson,
    required this.isDarkMode,
    required this.onToggleTheme,
    this.onExportJson,
    this.onToggleLocale,
  });

  final bool showExportJson;
  final bool isDarkMode;
  final VoidCallback onToggleTheme;
  final VoidCallback? onExportJson;
  final VoidCallback? onToggleLocale;

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return AppBar(
      title: Text(
        context.tr(UiStrings.appTitle),
        style: theme.textTheme.titleLarge?.copyWith(
          fontWeight: FontWeight.w700,
        ),
      ),
      actions: <Widget>[
        if (showExportJson && onExportJson != null)
          IconButton(
            onPressed: onExportJson,
            icon: const Icon(Icons.data_object),
            tooltip: context.tr(UiStrings.exportJsonTooltip),
          ),
        if (onToggleLocale != null)
          IconButton(
            onPressed: onToggleLocale,
            icon: const Icon(Icons.language),
            tooltip: context.tr(UiStrings.toggleLanguageTooltip),
          ),
        IconButton(
          onPressed: onToggleTheme,
          icon: Icon(isDarkMode ? Icons.light_mode : Icons.dark_mode),
          tooltip: context.tr(UiStrings.toggleThemeTooltip),
        ),
        const SizedBox(width: AppConstants.spacingXs),
      ],
    );
  }
}

/// Desktop side navigation rail for the 4-tab workbench.
class HomeNavigationRail extends StatelessWidget {
  /// Creates a [HomeNavigationRail].
  const HomeNavigationRail({
    super.key,
    required this.selectedIndex,
    required this.onDestinationSelected,
  });

  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;

  @override
  Widget build(BuildContext context) {
    return NavigationRail(
      selectedIndex: selectedIndex,
      labelType: NavigationRailLabelType.all,
      onDestinationSelected: onDestinationSelected,
      destinations: <NavigationRailDestination>[
        NavigationRailDestination(
          icon: const Icon(Icons.graphic_eq_outlined),
          selectedIcon: const Icon(Icons.graphic_eq),
          label: Text(context.tr(UiStrings.tabAnalyze)),
        ),
        NavigationRailDestination(
          icon: const Icon(Icons.podcasts_outlined),
          selectedIcon: const Icon(Icons.podcasts),
          label: Text(context.tr(UiStrings.tabTransmit)),
        ),
        NavigationRailDestination(
          icon: const Icon(Icons.forum_outlined),
          selectedIcon: const Icon(Icons.forum),
          label: Text(context.tr(UiStrings.tabConversation)),
        ),
        NavigationRailDestination(
          icon: const Icon(Icons.menu_book_outlined),
          selectedIcon: const Icon(Icons.menu_book),
          label: Text(context.tr(UiStrings.tabAbbreviations)),
        ),
      ],
    );
  }
}

/// Mobile bottom navigation bar for the 4-tab workbench.
class HomeNavigationBar extends StatelessWidget {
  /// Creates a [HomeNavigationBar].
  const HomeNavigationBar({
    super.key,
    required this.selectedIndex,
    required this.onDestinationSelected,
  });

  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;

  @override
  Widget build(BuildContext context) {
    return NavigationBar(
      selectedIndex: selectedIndex,
      onDestinationSelected: onDestinationSelected,
      destinations: <NavigationDestination>[
        NavigationDestination(
          icon: const Icon(Icons.graphic_eq_outlined),
          selectedIcon: const Icon(Icons.graphic_eq),
          label: context.tr(UiStrings.tabAnalyze),
        ),
        NavigationDestination(
          icon: const Icon(Icons.podcasts_outlined),
          selectedIcon: const Icon(Icons.podcasts),
          label: context.tr(UiStrings.tabTransmit),
        ),
        NavigationDestination(
          icon: const Icon(Icons.forum_outlined),
          selectedIcon: const Icon(Icons.forum),
          label: context.tr(UiStrings.tabConversation),
        ),
        NavigationDestination(
          icon: const Icon(Icons.menu_book_outlined),
          selectedIcon: const Icon(Icons.menu_book),
          label: context.tr(UiStrings.tabAbbreviations),
        ),
      ],
    );
  }
}
