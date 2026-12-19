import 'dart:ui';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// Vật liệu Liquid Glass quang học chuẩn Apple iOS 26:
/// - Độ trong suốt sâu (frost lens), tán xạ ánh sáng theo màu môi trường
/// - Viền khúc xạ đa điểm: sáng trắng sắc cạnh trên-trái, phản hồi màu môi trường cạnh dưới-phải
/// - Ánh specular cong mềm giúp bề mặt nổi khối như thấu kính thủy tinh lỏng thật.
class LiquidGlassSurface extends StatelessWidget {
  final Widget child;
  final double borderRadius;
  final bool enableBlur;
  final double blurSigma;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final Color? tintColor;
  final double lightOpacity;
  final double darkOpacity;
  final List<BoxShadow>? boxShadow;

  const LiquidGlassSurface({
    super.key,
    required this.child,
    this.borderRadius = 22,
    this.enableBlur = false,
    this.blurSigma = 28,
    this.padding,
    this.margin,
    this.tintColor,
    this.lightOpacity = 0.68,
    this.darkOpacity = 0.64,
    this.boxShadow,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final radius = BorderRadius.circular(borderRadius);
    final tint = tintColor ?? AppTheme.primaryBlue;
    final spec = AppTheme.spec;

    // Lớp thân kính mờ phản chiếu nhẹ màu hệ thống iOS
    final topColor = isDark
        ? Color.lerp(
            const Color(0xFF1D222D),
            Colors.white,
            0.06,
          )!.withValues(alpha: (darkOpacity + 0.08).clamp(0.0, 0.92))
        : Colors.white.withValues(
            alpha: (lightOpacity + 0.14).clamp(0.0, 0.94),
          );

    final bottomColor = isDark
        ? Color.lerp(
            spec.darkTintSurface,
            tint,
            0.08,
          )!.withValues(alpha: darkOpacity.clamp(0.0, 0.88))
        : Color.lerp(
            Colors.white,
            tint,
            0.055,
          )!.withValues(alpha: (lightOpacity - 0.08).clamp(0.0, 0.90));

    final resolvedShadow =
        boxShadow ??
        [
          BoxShadow(
            color: isDark
                ? const Color.fromRGBO(0, 0, 0, 0.36)
                : Color.fromRGBO(
                    (tint.r * 255).round(),
                    (tint.g * 255).round(),
                    (tint.b * 255).round(),
                    0.08,
                  ),
            blurRadius: isDark ? 22 : 20,
            offset: const Offset(0, 7),
          ),
        ];

    Widget glassBody = CustomPaint(
      foregroundPainter: LiquidGlassRimPainter(
        borderRadius: borderRadius,
        isDark: isDark,
        tintColor: tint,
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: radius,
          gradient: LinearGradient(
            colors: [topColor, bottomColor],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: Stack(
          children: [
            // Ánh sáng thấu kính trên-trái giúp kính có độ cong quang học
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: 26,
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        Color.fromRGBO(
                          255,
                          255,
                          255,
                          isDark ? 0.075 : 0.38,
                        ),
                        const Color.fromRGBO(255, 255, 255, 0.0),
                      ],
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                    ),
                  ),
                ),
              ),
            ),
            if (padding != null)
              Padding(padding: padding!, child: child)
            else
              child,
          ],
        ),
      ),
    );

    if (enableBlur) {
      glassBody = ClipRRect(
        borderRadius: radius,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
          child: glassBody,
        ),
      );
    } else {
      glassBody = ClipRRect(
        borderRadius: radius,
        child: glassBody,
      );
    }

    return Container(
      margin: margin,
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: resolvedShadow,
      ),
      child: glassBody,
    );
  }
}

/// Vẽ viền khúc xạ thấu kính iOS 26:
/// - Cạnh trên-trái sáng trắng sắc nét (specular caustics)
/// - Cạnh dưới-phải hắt nhẹ màu chủ đạo (colored edge bounce).
class LiquidGlassRimPainter extends CustomPainter {
  final double borderRadius;
  final bool isDark;
  final Color tintColor;
  final double strokeWidth;

  const LiquidGlassRimPainter({
    required this.borderRadius,
    required this.isDark,
    required this.tintColor,
    this.strokeWidth = 0.95,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;

    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(
      rect.deflate(strokeWidth * 0.5),
      Radius.circular((borderRadius - strokeWidth * 0.5).clamp(2.0, 999.0)),
    );

    final r = (tintColor.r * 255).round();
    final g = (tintColor.g * 255).round();
    final b = (tintColor.b * 255).round();

    final rimGradient = LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: isDark
          ? [
              const Color.fromRGBO(255, 255, 255, 0.30),
              const Color.fromRGBO(255, 255, 255, 0.08),
              Color.fromRGBO(r, g, b, 0.24),
            ]
          : [
              const Color.fromRGBO(255, 255, 255, 0.98),
              const Color.fromRGBO(255, 255, 255, 0.55),
              Color.fromRGBO(r, g, b, 0.22),
            ],
      stops: const [0.0, 0.48, 1.0],
    );

    final borderPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..shader = rimGradient.createShader(rect);

    canvas.drawRRect(rrect, borderPaint);

    // Đường sáng đỉnh cong tăng chiều sâu thủy tinh lỏng
    if (size.width > 44) {
      final inset = borderRadius.clamp(10.0, 26.0);
      final topSheenPaint = Paint()
        ..strokeWidth = 1.0
        ..shader = LinearGradient(
          colors: [
            const Color.fromRGBO(255, 255, 255, 0.0),
            Color.fromRGBO(255, 255, 255, isDark ? 0.22 : 0.85),
            const Color.fromRGBO(255, 255, 255, 0.0),
          ],
        ).createShader(Rect.fromLTWH(inset, 0, size.width - inset * 2, 2));

      canvas.drawLine(
        Offset(inset, 1.1),
        Offset(size.width - inset, 1.1),
        topSheenPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant LiquidGlassRimPainter oldDelegate) =>
      oldDelegate.borderRadius != borderRadius ||
      oldDelegate.isDark != isDark ||
      oldDelegate.tintColor != tintColor ||
      oldDelegate.strokeWidth != strokeWidth;
}

/// Hiệu ứng tương tác đặc trưng của Apple Liquid Glass:
/// vừa nhún lò xo nhẹ vừa bừng sáng lớp phản chiếu ngay dưới đầu ngón tay chạm.
class LiquidGlassPressable extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final double pressedScale;
  final bool enableHaptic;

  const LiquidGlassPressable({
    super.key,
    required this.child,
    required this.onTap,
    this.pressedScale = 0.97,
    this.enableHaptic = true,
  });

  @override
  State<LiquidGlassPressable> createState() => _LiquidGlassPressableState();
}

class _LiquidGlassPressableState extends State<LiquidGlassPressable> {
  bool _pressed = false;

  void _setPressed(bool next) {
    if (_pressed == next) return;
    setState(() {
      _pressed = next;
    });
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: widget.onTap != null ? (_) => _setPressed(true) : null,
      onTapUp: widget.onTap != null ? (_) => _setPressed(false) : null,
      onTapCancel: () => _setPressed(false),
      onTap: widget.onTap == null
          ? null
          : () {
              if (widget.enableHaptic) {
                HapticFeedback.selectionClick();
              }
              widget.onTap!();
            },
      child: AnimatedScale(
        scale: _pressed ? widget.pressedScale : 1.0,
        duration: Duration(milliseconds: _pressed ? 85 : 210),
        curve: _pressed ? Curves.easeOutQuad : Curves.easeOutBack,
        child: AnimatedOpacity(
          opacity: _pressed ? 0.88 : 1.0,
          duration: const Duration(milliseconds: 90),
          child: widget.child,
        ),
      ),
    );
  }
}

/// Khung Bottom Sheet kính mờ chuẩn Apple iOS 26.
class LiquidGlassSheetFrame extends StatelessWidget {
  final Widget child;
  final double borderRadius;
  final EdgeInsetsGeometry padding;

  const LiquidGlassSheetFrame({
    super.key,
    required this.child,
    this.borderRadius = 28,
    this.padding = EdgeInsets.zero,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final spec = AppTheme.spec;
    final radius = BorderRadius.vertical(top: Radius.circular(borderRadius));

    return ClipRRect(
      borderRadius: radius,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 32, sigmaY: 32),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            borderRadius: radius,
            gradient: LinearGradient(
              colors: isDark
                  ? [
                      const Color.fromRGBO(24, 28, 36, 0.86),
                      spec.darkScaffoldBg.withValues(alpha: 0.94),
                    ]
                  : [
                      const Color.fromRGBO(255, 255, 255, 0.88),
                      spec.lightScaffoldBg.withValues(alpha: 0.90),
                    ],
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
            ),
            border: Border(
              top: BorderSide(
                color: isDark
                    ? const Color.fromRGBO(255, 255, 255, 0.20)
                    : const Color.fromRGBO(255, 255, 255, 0.98),
                width: 1.1,
              ),
            ),
          ),
          child: SafeArea(
            top: false,
            child: child,
          ),
        ),
      ),
    );
  }
}
