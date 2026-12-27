import 'package:material_ui/material_ui.dart';

import 'constants/ui_strings.dart';
import 'ui/screens/home_screen.dart';
import 'ui/theme/app_theme.dart';

/// Application entry point for the standalone Morse signal detector.
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const MorseDetectApp());
}

/// Root Flutter widget managing light/dark theme mode.
class MorseDetectApp extends StatefulWidget {
  /// Creates a [MorseDetectApp].
  const MorseDetectApp({super.key});

  @override
  State<MorseDetectApp> createState() => _MorseDetectAppState();
}

class _MorseDetectAppState extends State<MorseDetectApp> {
  bool _isDarkMode = true;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: UiStrings.appTitle,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme(),
      darkTheme: AppTheme.darkTheme(),
      themeMode: _isDarkMode ? ThemeMode.dark : ThemeMode.light,
      home: HomeScreen(
        isDarkMode: _isDarkMode,
        onToggleTheme: () {
          setState(() {
            _isDarkMode = !_isDarkMode;
          });
        },
      ),
    );
  }
}
