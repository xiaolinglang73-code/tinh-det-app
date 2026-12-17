import 'package:material_ui/material_ui.dart';

import 'screens/home_screen.dart';
import 'screens/splash_screen.dart';
import 'theme/app_theme.dart';

class DetApp extends StatelessWidget {
  final bool showSplash;

  const DetApp({super.key, this.showSplash = true});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Tính Dệt',
      debugShowCheckedModeBanner: false,
      scrollBehavior: const IosScrollBehavior(),
      themeMode: ThemeMode.system,
      theme: AppTheme.lightTheme(),
      darkTheme: AppTheme.darkTheme(),
      home: showSplash ? const SplashScreen() : const HomeScreen(),
    );
  }
}
