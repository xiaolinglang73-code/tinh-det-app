import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// Nhịp chuyển động dùng chung. Người dùng bật "Giảm chuyển động" trong iPhone
/// thì mọi hiệu ứng ở đây hiện ngay kết quả cuối.
class Motion {
  Motion._();

  static const Duration quick = Duration(milliseconds: 220);
  static const Duration enter = Duration(milliseconds: 360);
  static const Duration draw = Duration(milliseconds: 650);
  static const Curve curve = Curves.easeOutCubic;

  static bool isReduced(BuildContext context) =>
      MediaQuery.disableAnimationsOf(context);

  static Duration of(BuildContext context, Duration duration) =>
      isReduced(context) ? Duration.zero : duration;
}

/// Hiện dần và trượt nhẹ lên một lần khi xuất hiện. [order] để các khối nối
/// tiếp nhau.
class FadeSlideIn extends StatefulWidget {
  final int order;
  final bool enabled;
  final Widget child;

  const FadeSlideIn({
    super.key,
    this.order = 0,
    this.enabled = true,
    required this.child,
  });

  @override
  State<FadeSlideIn> createState() => _FadeSlideInState();
}

class _FadeSlideInState extends State<FadeSlideIn>
    with SingleTickerProviderStateMixin {
  static const int _stepMs = 55;

  late final AnimationController _controller;
  late final Animation<double> _progress;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    final delay = _stepMs * widget.order;
    final total = delay + Motion.enter.inMilliseconds;
    _controller = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: total),
    );
    _progress = CurvedAnimation(
      parent: _controller,
      curve: Interval(delay / total, 1, curve: Motion.curve),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (!widget.enabled || Motion.isReduced(context)) {
      _controller.value = 1;
    } else {
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _progress,
      child: AnimatedBuilder(
        animation: _progress,
        builder: (_, child) => Transform.translate(
          offset: Offset(0, 14 * (1 - _progress.value)),
          child: child,
        ),
        child: widget.child,
      ),
    );
  }
}

/// Bật nhẹ mỗi khi [trigger] đổi: kết quả vừa tính, dấu vừa đánh.
class PopOnChange extends StatelessWidget {
  final Object? trigger;
  final double from;
  final Alignment alignment;
  final Widget child;

  const PopOnChange({
    super.key,
    required this.trigger,
    this.from = 0.9,
    this.alignment = Alignment.center,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      key: ValueKey(trigger),
      tween: Tween(begin: from, end: 1),
      duration: Motion.of(context, const Duration(milliseconds: 280)),
      curve: Curves.easeOutBack,
      builder: (_, scale, child) => Transform.scale(
        scale: scale,
        alignment: alignment,
        child: child,
      ),
      child: child,
    );
  }
}

/// Số chạy từ giá trị đang hiện tới [value].
class CountUpText extends StatelessWidget {
  final int value;
  final TextStyle? style;

  const CountUpText(this.value, {super.key, this.style});

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: value.toDouble()),
      duration: Motion.of(context, Motion.draw),
      curve: Motion.curve,
      builder: (_, v, __) => Text(
        '${v.round()}',
        semanticsLabel: '$value',
        style: style,
      ),
    );
  }
}

/// Trang mới trượt nhẹ vào theo hướng vừa bấm trên thanh dưới. Các tab vẫn được
/// giữ nguyên trạng thái.
class TabSwitchMotion extends StatefulWidget {
  final int index;
  final Widget child;

  const TabSwitchMotion({super.key, required this.index, required this.child});

  @override
  State<TabSwitchMotion> createState() => _TabSwitchMotionState();
}

class _TabSwitchMotionState extends State<TabSwitchMotion>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: Motion.quick,
    value: 1,
  );
  late final Animation<double> _progress =
      CurvedAnimation(parent: _controller, curve: Motion.curve);
  int _direction = 1;

  @override
  void didUpdateWidget(covariant TabSwitchMotion oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.index == widget.index || Motion.isReduced(context)) return;
    _direction = widget.index > oldWidget.index ? 1 : -1;
    _controller.forward(from: 0);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _progress,
      child: AnimatedBuilder(
        animation: _progress,
        builder: (_, child) => Transform.translate(
          offset: Offset(22 * _direction * (1 - _progress.value), 0),
          child: child,
        ),
        child: widget.child,
      ),
    );
  }
}

/// Con thoi vàng chạy qua lại trên sợi chỉ trong lúc chờ AI.
class ShuttleLoader extends StatefulWidget {
  const ShuttleLoader({super.key});

  @override
  State<ShuttleLoader> createState() => _ShuttleLoaderState();
}

class _ShuttleLoaderState extends State<ShuttleLoader>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 950),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (Motion.isReduced(context)) {
      _controller
        ..stop()
        ..value = 0.5;
    } else if (!_controller.isAnimating) {
      _controller.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return RepaintBoundary(
      child: SizedBox(
        height: 10,
        child: CustomPaint(
          painter: _ShuttlePainter(
            progress: _controller,
            line: AppTheme.lineOf(isDark),
            trail: AppTheme.primaryOf(isDark),
          ),
          size: Size.infinite,
        ),
      ),
    );
  }
}

class _ShuttlePainter extends CustomPainter {
  final Animation<double> progress;
  final Color line;
  final Color trail;

  _ShuttlePainter({
    required this.progress,
    required this.line,
    required this.trail,
  }) : super(repaint: progress);

  @override
  void paint(Canvas canvas, Size size) {
    const shuttle = 26.0;
    final y = size.height / 2;
    final x = Curves.easeInOut.transform(progress.value) *
        (size.width - shuttle).clamp(0, double.infinity);
    final paint = Paint()
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 3
      ..color = line;
    canvas.drawLine(Offset(2, y), Offset(size.width - 2, y), paint);
    canvas.drawLine(Offset(2, y), Offset(x + 6, y), paint..color = trail);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(x, y - 4, shuttle, 8),
        const Radius.circular(4),
      ),
      Paint()..color = AppTheme.thread,
    );
  }

  @override
  bool shouldRepaint(_ShuttlePainter old) =>
      old.line != line || old.trail != trail;
}
