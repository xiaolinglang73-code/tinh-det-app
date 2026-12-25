import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// Biểu tượng thương hiệu YIDOAN: chữ YD và một đoạn chỉ vàng.
class AppLogo extends StatelessWidget {
  final double size;

  const AppLogo({super.key, this.size = 72});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(size * 0.27),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            'YD',
            textScaler: TextScaler.noScaling,
            style: TextStyle(
              color: AppTheme.spec.primary,
              fontSize: size * 0.4,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.9,
              height: 1.0,
            ),
          ),
          SizedBox(height: size * 0.06),
          Container(
            width: size * 0.34,
            height: size * 0.065,
            decoration: BoxDecoration(
              color: AppTheme.thread,
              borderRadius: BorderRadius.circular(size),
            ),
          ),
        ],
      ),
    );
  }
}
