import 'package:material_ui/material_ui.dart';

import '../../constants/transmit_constants.dart';
import '../../constants/ui_strings_ja.dart';

/// Convenience localization helper returning Japanese copy when the active
/// [Locale] is `ja`, and falling back to the original English string.
extension AppL10nContext on BuildContext {
  /// Translates an English [UiStrings] literal into the active UI locale.
  String tr(String englishText) {
    final Locale? locale = Localizations.maybeLocaleOf(this);
    if (locale?.languageCode == TransmitConstants.languageKeyJapanese) {
      return UiStringsJa.map[englishText] ?? englishText;
    }
    return englishText;
  }

  /// True when the active UI locale is Japanese.
  bool get isJapaneseLocale =>
      Localizations.maybeLocaleOf(this)?.languageCode ==
      TransmitConstants.languageKeyJapanese;
}
