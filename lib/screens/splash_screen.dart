import 'dart:async';
import 'dart:ui';

import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import '../widgets/app_logo.dart';
import '../widgets/modern_controls.dart';
import 'home_screen.dart';

/// Màn hình mở đầu tối giản, chuyển tiếp mượt vào Menu chính.
class SplashScreen extends StatefulWidget {
  final Duration duration;

  const SplashScreen({
    super.key,
    this.duration = const Duration(milliseconds: 1000),
  });

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _scaleAnimation;
  late final Animation<double> _fadeAnimation;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );
    _scaleAnimation = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
    );
    _fadeAnimation = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOut,
    );

    _controller.forward();

    _timer = Timer(widget.duration, () {
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        PageRouteBuilder<void>(
          transitionDuration: const Duration(milliseconds: 380),
          pageBuilder: (context, animation, secondaryAnimation) =>
              const HomeScreen(),
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            return FadeTransition(opacity: animation, child: child);
          },
        ),
      );
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final spec = AppTheme.spec;
    final labelColor = isDark ? AppTheme.iosLabelDark : AppTheme.iosLabelLight;
    final subColor =
        isDark ? AppTheme.iosSecondaryLabelDark : AppTheme.iosSecondaryLabelLight;

    return Scaffold(
      body: AmbientBackdrop(
        child: SafeArea(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Spacer(),
              ScaleTransition(
                scale: Tween<double>(begin: 0.92, end: 1.0).animate(
                  _scaleAnimation,
                ),
                child: FadeTransition(
                  opacity: _fadeAnimation,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(32),
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
                      child: Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: isDark
                              ? const Color.fromRGBO(255, 255, 255, 0.06)
                              : const Color.fromRGBO(255, 255, 255, 0.72),
                          borderRadius: BorderRadius.circular(32),
                          border: Border.all(
                            color: isDark
                                ? const Color.fromRGBO(255, 255, 255, 0.12)
                                : const Color.fromRGBO(255, 255, 255, 0.90),
                            width: 0.9,
                          ),
                        ),
                        child: const AppLogo(size: 88, showShadow: false),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 22),
              FadeTransition(
                opacity: _fadeAnimation,
                child: Column(
                  children: [
                    Text(
                      'YIDOAN',
                      style: TextStyle(
                        color: labelColor,
                        fontSize: 28,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.4,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Công thức • Công nghệ • Ghi chú Dệt May',
                      style: TextStyle(
                        color: subColor,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              const Spacer(),
              Padding(
                padding: const EdgeInsets.only(bottom: 36),
                child: SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.2,
                    color: isDark ? spec.primaryDark : spec.primary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
