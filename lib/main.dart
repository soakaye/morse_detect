import 'package:material_ui/material_ui.dart';

import 'constants/transmit_constants.dart';
import 'constants/ui_strings.dart';
import 'ui/screens/home_screen.dart';
import 'ui/theme/app_theme.dart';

/// Application entry point for the standalone Morse signal detector.
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const MorseDetectApp());
}

/// Root Flutter widget managing light/dark theme mode and EN/JA UI locale.
class MorseDetectApp extends StatefulWidget {
  /// Creates a [MorseDetectApp].
  const MorseDetectApp({super.key});

  @override
  State<MorseDetectApp> createState() => _MorseDetectAppState();
}

class _MorseDetectAppState extends State<MorseDetectApp> {
  bool _isDarkMode = true;
  Locale? _locale;

  void _toggleLocale() {
    setState(() {
      final String current = _locale?.languageCode ??
          WidgetsBinding.instance.platformDispatcher.locale.languageCode;
      _locale = current == TransmitConstants.languageKeyJapanese
          ? const Locale(TransmitConstants.languageKeyEnglish)
          : const Locale(TransmitConstants.languageKeyJapanese);
    });
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: UiStrings.appTitle,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme(),
      darkTheme: AppTheme.darkTheme(),
      themeMode: _isDarkMode ? ThemeMode.dark : ThemeMode.light,
      locale: _locale,
      supportedLocales: const <Locale>[
        Locale(TransmitConstants.languageKeyEnglish),
        Locale(TransmitConstants.languageKeyJapanese),
      ],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: HomeScreen(
        isDarkMode: _isDarkMode,
        onToggleTheme: () {
          setState(() {
            _isDarkMode = !_isDarkMode;
          });
        },
        onToggleLocale: _toggleLocale,
      ),
    );
  }
}
