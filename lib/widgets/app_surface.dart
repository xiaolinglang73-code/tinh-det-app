import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// Khối nền phẳng dùng chung. [filled] cho ô nhập / thẻ nhấn (nền xám nhạt),
/// ngược lại là thẻ nền giấy có viền mảnh.
class AppSurface extends StatelessWidget {
  final Widget child;
  final double borderRadius;
  final bool filled;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;

  const AppSurface({
    super.key,
    required this.child,
    this.borderRadius = AppTheme.radiusCard,
    this.filled = false,
    this.padding,
    this.margin,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      margin: margin,
      padding: padding,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: filled
            ? AppTheme.fillOf(isDark)
            : (isDark ? AppTheme.night : AppTheme.paper),
        borderRadius: BorderRadius.circular(borderRadius),
        border: AppTheme.hairline(isDark),
        boxShadow: filled ? AppTheme.softShadow(isDark) : null,
      ),
      child: child,
    );
  }
}

/// Vùng bấm có phản hồi nhún nhẹ khi chạm.
class AppPressable extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final double pressedScale;
  final bool enableHaptic;

  const AppPressable({
    super.key,
    required this.child,
    required this.onTap,
    this.pressedScale = 0.97,
    this.enableHaptic = true,
  });

  @override
  State<AppPressable> createState() => _AppPressableState();
}

class _AppPressableState extends State<AppPressable> {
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

/// Khung bottom sheet nền phẳng, bo hai góc trên.
class AppSheetFrame extends StatelessWidget {
  final Widget child;
  final double borderRadius;
  final EdgeInsetsGeometry padding;

  const AppSheetFrame({
    super.key,
    required this.child,
    this.borderRadius = 28,
    this.padding = EdgeInsets.zero,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Material(
      color: AppTheme.sheetOf(isDark),
      borderRadius: BorderRadius.vertical(top: Radius.circular(borderRadius)),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: padding,
        child: SafeArea(top: false, child: child),
      ),
    );
  }
}
