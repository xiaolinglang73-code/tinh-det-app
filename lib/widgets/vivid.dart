import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import 'motion.dart';

/// Khu vực của app, mỗi khu một màu tươi riêng. Không dùng xanh lá, đỏ, cam vì
/// các màu đó dành để báo khớp / lệch / chưa rõ.
enum AppSection { main, technology, notebook, speed }

/// Màu đang dùng cho khu vực chứa widget.
class SectionStyle extends ThemeExtension<SectionStyle> {
  /// Màu nền của nút, mục đang chọn (chữ trắng đọc được trên màu này).
  final Color fill;

  /// Màu cuối của dải chuyển sắc.
  final Color fillEnd;

  /// Màu chữ và icon trên nền trang.
  final Color tint;

  const SectionStyle({
    required this.fill,
    required this.fillEnd,
    required this.tint,
  });

  LinearGradient get gradient => LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [fill, fillEnd],
      );

  static SectionStyle of(BuildContext context) {
    final theme = Theme.of(context);
    return theme.extension<SectionStyle>() ??
        forSection(AppSection.main, theme.brightness == Brightness.dark);
  }

  static SectionStyle forSection(AppSection section, bool isDark) =>
      switch (section) {
        AppSection.main => SectionStyle(
            fill: AppTheme.spec.primary,
            fillEnd: AppTheme.spec.primaryEnd,
            tint: AppTheme.primaryOf(isDark),
          ),
        AppSection.technology => SectionStyle(
            fill: const Color(0xFF7430EA),
            fillEnd: const Color(0xFFA12FE0),
            tint: isDark ? const Color(0xFFC9A8FF) : const Color(0xFF6D28D9),
          ),
        AppSection.notebook => SectionStyle(
            fill: const Color(0xFFBE1F9B),
            fillEnd: const Color(0xFFD42A7E),
            tint: isDark ? const Color(0xFFFF9BD8) : const Color(0xFFAD1A8D),
          ),
        AppSection.speed => SectionStyle(
            fill: const Color(0xFF0670B4),
            fillEnd: const Color(0xFF077E9C),
            tint: isDark ? const Color(0xFF7CD6F5) : const Color(0xFF066AA8),
          ),
      };

  @override
  SectionStyle copyWith({Color? fill, Color? fillEnd, Color? tint}) =>
      SectionStyle(
        fill: fill ?? this.fill,
        fillEnd: fillEnd ?? this.fillEnd,
        tint: tint ?? this.tint,
      );

  @override
  SectionStyle lerp(SectionStyle? other, double t) => other == null
      ? this
      : SectionStyle(
          fill: Color.lerp(fill, other.fill, t)!,
          fillEnd: Color.lerp(fillEnd, other.fillEnd, t)!,
          tint: Color.lerp(tint, other.tint, t)!,
        );
}

/// Đổi màu nhấn của cả một khu vực, kể cả bảng trượt mở từ đó.
class SectionScope extends StatelessWidget {
  final AppSection section;
  final Widget child;

  const SectionScope({super.key, required this.section, required this.child});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final style = SectionStyle.forSection(
      section,
      theme.brightness == Brightness.dark,
    );
    final input = theme.inputDecorationTheme;
    return Theme(
      data: theme.copyWith(
        extensions: [style],
        colorScheme: theme.colorScheme.copyWith(
          primary: style.tint,
          secondaryContainer: Color.alphaBlend(
            style.tint.withAlpha(36),
            theme.colorScheme.surface,
          ),
          onSecondaryContainer: style.tint,
        ),
        inputDecorationTheme: input.copyWith(
          focusedBorder: FilledFieldBorder(
            borderRadius: BorderRadius.circular(AppTheme.radiusControl),
            borderSide: BorderSide(color: style.tint, width: 2),
          ),
        ),
      ),
      child: child,
    );
  }
}

/// Đánh dấu vùng nằm trên nền màu để nút tự chuyển sang kiểu kính.
class OnVivid extends InheritedWidget {
  const OnVivid({super.key, required super.child});

  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<OnVivid>() != null;

  @override
  bool updateShouldNotify(OnVivid oldWidget) => false;
}

/// Nền chuyển sắc có các sợi đang chạy. Sợi trôi vài giây mỗi khi trang mở ra
/// rồi đứng yên, để không tốn pin và không làm rối mắt lúc đọc.
class WeaveBackdrop extends StatefulWidget {
  final SectionStyle? style;

  const WeaveBackdrop({super.key, this.style});

  @override
  State<WeaveBackdrop> createState() => _WeaveBackdropState();
}

class _WeaveBackdropState extends State<WeaveBackdrop>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 4200),
  );
  late final Animation<double> _flow =
      CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic);
  bool _wasActive = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final active = TickerMode.valuesOf(context).enabled;
    if (Motion.isReduced(context)) {
      _controller.value = 1;
    } else if (active && !_wasActive) {
      _controller.forward(from: 0);
    }
    _wasActive = active;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final style = widget.style ?? SectionStyle.of(context);
    return RepaintBoundary(
      child: CustomPaint(
        painter: _WeavePainter(_flow, style.fill, style.fillEnd),
        size: Size.infinite,
      ),
    );
  }
}

class _WeavePainter extends CustomPainter {
  final Animation<double> flow;
  final Color start;
  final Color end;

  _WeavePainter(this.flow, this.start, this.end) : super(repaint: flow);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final t = flow.value;
    canvas
      ..save()
      ..clipRect(rect)
      ..drawRect(
        rect,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [start, end],
          ).createShader(rect),
      );

    // Hai quầng sáng trôi chậm.
    void glow(Offset center, double radius, double alpha) {
      canvas.drawCircle(
        center,
        radius,
        Paint()
          ..shader = RadialGradient(
            colors: [
              Colors.white.withValues(alpha: alpha),
              Colors.white.withValues(alpha: 0),
            ],
          ).createShader(Rect.fromCircle(center: center, radius: radius)),
      );
    }

    glow(Offset(size.width * (0.72 + 0.16 * t), 0), 190, 0.2);
    glow(Offset(size.width * (0.24 - 0.14 * t), size.height), 150, 0.16);

    const threads = 9;
    final phase = t * math.pi * 2.4;
    for (var i = 0; i < threads; i++) {
      final isAccent = i == 5;
      final base = size.height * (0.3 + 0.075 * i);
      final path = Path();
      for (var x = -10.0; x <= size.width + 10; x += 10) {
        final p = x / 390 * math.pi * 2;
        final y = base +
            math.sin(p * 0.9 + phase + i * 0.42) * (16 + i * 1.6) +
            math.sin(p * 0.35 - phase * 0.5 + i) * 12 -
            x * 0.12;
        x <= -10 ? path.moveTo(x, y) : path.lineTo(x, y);
      }
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = isAccent ? 2.4 : 1.3
          // Sợi mờ hẳn ở nửa trái, nơi có tiêu đề và số.
          ..shader = LinearGradient(
            stops: const [0.35, 0.8],
            colors: isAccent
                ? [AppTheme.thread.withValues(alpha: 0), AppTheme.thread]
                : [
                    Colors.white.withValues(alpha: 0.05),
                    Colors.white.withValues(alpha: 0.12 + 0.025 * i),
                  ],
          ).createShader(rect),
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_WeavePainter old) => old.start != start || old.end != end;
}

const BorderRadius kVividHeaderRadius =
    BorderRadius.vertical(bottom: Radius.circular(30));

/// Chiều cao hàng ô tìm dưới tiêu đề, lớn theo cỡ chữ hệ thống.
double vividSearchHeight(BuildContext context) =>
    math.max(48, 24 + MediaQuery.textScalerOf(context).scale(23)) + 18;

/// Thanh tiêu đề nền màu của mỗi tab, có thể kèm ô tìm bên dưới.
PreferredSizeWidget vividAppBar(
  BuildContext context, {
  required Widget title,
  List<Widget> actions = const [],
  Widget? search,
  double titleSpacing = 20,
  bool automaticallyImplyLeading = false,
}) {
  final theme = Theme.of(context);
  return AppBar(
    titleSpacing: titleSpacing,
    automaticallyImplyLeading: automaticallyImplyLeading,
    backgroundColor: Colors.transparent,
    foregroundColor: Colors.white,
    scrolledUnderElevation: 0,
    systemOverlayStyle: SystemUiOverlayStyle.light,
    titleTextStyle:
        theme.appBarTheme.titleTextStyle?.copyWith(color: Colors.white),
    title: title,
    actions: [for (final a in actions) OnVivid(child: a)],
    flexibleSpace: const ClipRRect(
      borderRadius: kVividHeaderRadius,
      child: WeaveBackdrop(),
    ),
    bottom: search == null
        ? const PreferredSize(
            preferredSize: Size.fromHeight(8),
            child: SizedBox(height: 8),
          )
        : PreferredSize(
            preferredSize: Size.fromHeight(vividSearchHeight(context)),
            child: SizedBox(
              height: vividSearchHeight(context),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 2, 20, 16),
                child: search,
              ),
            ),
          ),
  );
}

/// Icon trắng trên ô chuyển sắc.
class VividIcon extends StatelessWidget {
  final IconData icon;
  final SectionStyle style;
  final double size;

  const VividIcon({
    super.key,
    required this.icon,
    required this.style,
    this.size = 40,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: style.gradient,
        borderRadius: BorderRadius.circular(size * 0.32),
        boxShadow: [
          BoxShadow(
            color: style.fill.withAlpha(70),
            blurRadius: 12,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Icon(icon, color: Colors.white, size: size * 0.52),
    );
  }
}

/// Vòng tròn chia phần theo kết quả, vẽ dần khi số liệu đổi.
class ResultRing extends StatelessWidget {
  final List<(int count, Color color)> parts;
  final double size;

  const ResultRing({super.key, required this.parts, this.size = 112});

  @override
  Widget build(BuildContext context) {
    final total = parts.fold(0, (sum, p) => sum + p.$1);
    return SizedBox.square(
      dimension: size,
      child: TweenAnimationBuilder<double>(
        key: ValueKey(parts.map((p) => p.$1).join('-')),
        tween: Tween(begin: 0, end: 1),
        duration: Motion.of(context, const Duration(milliseconds: 1000)),
        curve: Curves.easeInOutCubic,
        builder: (_, v, child) => CustomPaint(
          painter: _RingPainter(parts, total, v),
          child: child,
        ),
        child: Center(
          child: MediaQuery.withNoTextScaling(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CountUpText(
                  total,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 34,
                    height: 1,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -1,
                  ),
                ),
                const SizedBox(height: 3),
                const Text(
                  'máy',
                  style: TextStyle(color: Colors.white, fontSize: 13),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  final List<(int, Color)> parts;
  final int total;
  final double progress;

  const _RingPainter(this.parts, this.total, this.progress);

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 12.0;
    final rect = (Offset.zero & size).deflate(stroke / 2);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..color = Colors.white.withValues(alpha: 0.2);
    canvas.drawArc(rect, 0, math.pi * 2, false, paint);
    if (total == 0) return;
    final shown = parts.where((p) => p.$1 > 0).toList();
    final gap = shown.length > 1 ? 0.3 : 0.0;
    var from = -math.pi / 2 + gap / 2;
    var left = math.pi * 2 * progress;
    for (final (count, color) in shown) {
      final slot = math.pi * 2 * count / total;
      final sweep = math.min(slot, left) - gap;
      if (sweep <= 0) break;
      canvas.drawArc(rect, from, sweep, false, paint..color = color);
      from += slot;
      left -= slot;
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.progress != progress;
}

/// Khung ngắm ảnh có vạch quét đi qua ống sợi, chạy vài lượt rồi dừng.
class ScanIllustration extends StatefulWidget {
  final double size;

  const ScanIllustration({super.key, this.size = 92});

  @override
  State<ScanIllustration> createState() => _ScanIllustrationState();
}

class _ScanIllustrationState extends State<ScanIllustration>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 4800),
  );
  bool _wasActive = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final active = TickerMode.valuesOf(context).enabled;
    if (Motion.isReduced(context)) {
      _controller.value = 1;
    } else if (active && !_wasActive) {
      _controller.forward(from: 0);
    }
    _wasActive = active;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
        child: CustomPaint(
          size: Size.square(widget.size),
          painter: _ScanPainter(_controller),
        ),
      );
}

class _ScanPainter extends CustomPainter {
  final Animation<double> run;

  _ScanPainter(this.run) : super(repaint: run);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 92;
    canvas
      ..save()
      ..scale(s);
    final ink = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = 4
      ..color = AppTheme.ink;

    // Bốn góc khung ngắm.
    for (final (x, y, dx, dy) in const [
      (6.0, 6.0, 1.0, 1.0),
      (86.0, 6.0, -1.0, 1.0),
      (6.0, 86.0, 1.0, -1.0),
      (86.0, 86.0, -1.0, -1.0),
    ]) {
      canvas.drawPath(
        Path()
          ..moveTo(x, y + 17 * dy)
          ..lineTo(x, y + 7 * dy)
          ..quadraticBezierTo(x, y, x + 7 * dx, y)
          ..lineTo(x + 17 * dx, y),
        ink,
      );
    }

    // Ống sợi.
    final cone = Path()
      ..moveTo(38, 22)
      ..lineTo(54, 22)
      ..lineTo(65, 68)
      ..quadraticBezierTo(46, 75, 27, 68)
      ..close();
    canvas
      ..drawPath(cone, Paint()..color = Colors.white)
      ..save()
      ..clipPath(cone);
    for (var i = 0; i < 8; i++) {
      canvas.drawLine(
        Offset(20, 30.0 + i * 7),
        Offset(72, 22.0 + i * 7),
        Paint()
          ..strokeWidth = 2
          ..color = AppTheme.ink.withValues(alpha: 0.22),
      );
    }
    canvas
      ..restore()
      ..drawPath(cone, ink..strokeWidth = 3);

    // Vạch quét: đi xuống, đi lên, dừng ở giữa.
    final y = 46 - 28 * math.cos(run.value * math.pi * 4.5);
    canvas
      ..drawRect(
        Rect.fromLTWH(12, y - 7, 68, 14),
        Paint()..color = const Color(0xFF2B4BF2).withValues(alpha: 0.16),
      )
      ..drawLine(
        Offset(12, y),
        Offset(80, y),
        Paint()
          ..strokeCap = StrokeCap.round
          ..strokeWidth = 3
          ..color = const Color(0xFF2B4BF2),
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_ScanPainter old) => false;
}
