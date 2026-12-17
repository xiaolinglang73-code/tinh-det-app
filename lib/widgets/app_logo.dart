import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// Logo vector biểu tượng sợi dệt đan chéo hiện đại cho app Tính Dệt.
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
    final radius = size * 0.28;

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: AppTheme.brandGradient,
        borderRadius: BorderRadius.circular(radius),
        boxShadow: showShadow
            ? [
                BoxShadow(
                  color: const Color.fromRGBO(37, 99, 235, 0.32),
                  blurRadius: size * 0.28,
                  offset: Offset(0, size * 0.12),
                ),
              ]
            : null,
      ),
      child: CustomPaint(
        painter: _WeaveLogoPainter(),
      ),
    );
  }
}

class _WeaveLogoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final strokeWidth = w * 0.11;
    final pad = w * 0.24;

    final warpPaint = Paint()
      ..color = Colors.white
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    final weftPaint = Paint()
      ..color = const Color(0xFFBAE6FD)
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    final accentDotPaint = Paint()
      ..color = const Color(0xFFFDE047)
      ..style = PaintingStyle.fill;

    final x1 = w * 0.35;
    final x2 = w * 0.65;
    final y1 = h * 0.35;
    final y2 = h * 0.65;

    // 2 sợi ngang (weft)
    canvas.drawLine(Offset(pad, y1), Offset(w - pad, y1), weftPaint);
    canvas.drawLine(Offset(pad, y2), Offset(w - pad, y2), weftPaint);

    // 2 sợi dọc (warp)
    canvas.drawLine(Offset(x1, pad), Offset(x1, h - pad), warpPaint);
    canvas.drawLine(Offset(x2, pad), Offset(x2, h - pad), warpPaint);

    // Hiệu ứng đan xen (trên/dưới) tại 2 điểm chéo để tạo hình dệt thoi 2/2
    canvas.drawLine(
      Offset(x1 - strokeWidth * 0.65, y2),
      Offset(x1 + strokeWidth * 0.65, y2),
      weftPaint,
    );
    canvas.drawLine(
      Offset(x2 - strokeWidth * 0.65, y1),
      Offset(x2 + strokeWidth * 0.65, y1),
      weftPaint,
    );

    // Điểm nhấn sáng ở góc trên phải tượng trưng cho độ chính xác công thức
    canvas.drawCircle(
      Offset(w * 0.78, h * 0.22),
      w * 0.065,
      accentDotPaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
