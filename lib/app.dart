import 'package:material_ui/material_ui.dart';

import 'screens/home_screen.dart';
import 'screens/splash_screen.dart';
import 'services/app_preferences_storage.dart';
import 'theme/app_theme.dart';
import 'widgets/keyboard_done_bar.dart';

class DetApp extends StatefulWidget {
  final bool showSplash;

  const DetApp({super.key, this.showSplash = true});

  @override
  State<DetApp> createState() => _DetAppState();
}

class _DetAppState extends State<DetApp> {
  late final Listenable _prefsListenable;

  @override
  void initState() {
    super.initState();
    _prefsListenable = Listenable.merge([
      AppPreferencesStorage.instance.themeModeNotifier,
      AppPreferencesStorage.instance.paletteNotifier,
    ]);
    AppPreferencesStorage.instance.load();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _prefsListenable,
      builder: (context, _) {
        final prefs = AppPreferencesStorage.instance;
        final palette = prefs.paletteNotifier.value;
        AppTheme.currentPalette = palette;

        return MaterialApp(
          title: 'YIDOAN',
          debugShowCheckedModeBanner: false,
          scrollBehavior: const IosScrollBehavior(),
          themeAnimationDuration: const Duration(milliseconds: 280),
          themeAnimationCurve: Curves.easeOutCubic,
          themeMode: prefs.themeModeNotifier.value,
          theme: AppTheme.lightTheme(palette),
          darkTheme: AppTheme.darkTheme(palette),
          builder: (_, child) => KeyboardDoneBar(child: child!),
          home: widget.showSplash
              ? const SplashScreen()
              : const HomeScreen(),
        );
      },
    );
  }
}
