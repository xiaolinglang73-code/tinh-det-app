import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// Biểu tượng thương hiệu YIDOAN chuẩn Apple App Icon với ánh kính sáng.
class AppLogo extends StatelessWidget {
  final double size;
  final bool showShadow;

  const AppLogo({
    super.key,
    this.size = 72,
    this.showShadow = true,
  });

  @override
  Widget build(BuildContext context) {
    final radius = size * 0.27;
    final spec = AppTheme.spec;
    final isLarge = size >= 76;

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: spec.brandGradient,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(
          color: const Color.fromRGBO(255, 255, 255, 0.36),
          width: 1.0,
        ),
        boxShadow: showShadow
            ? [
                BoxShadow(
                  color: spec.primary.withValues(alpha: 0.32),
                  blurRadius: size * 0.26,
                  offset: Offset(0, size * 0.10),
                ),
              ]
            : null,
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        alignment: Alignment.center,
        children: [
          const Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      Color.fromRGBO(255, 255, 255, 0.30),
                      Color.fromRGBO(255, 255, 255, 0.04),
                      Color.fromRGBO(255, 255, 255, 0.0),
                    ],
                    stops: [0.0, 0.45, 1.0],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
              ),
            ),
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'YD',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: size * (isLarge ? 0.37 : 0.40),
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.9,
                  height: 1.0,
                ),
              ),
              SizedBox(height: size * 0.055),
              Container(
                width: size * 0.28,
                height: (size * 0.045).clamp(2.0, 4.5),
                decoration: BoxDecoration(
                  color: const Color.fromRGBO(255, 255, 255, 0.85),
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
