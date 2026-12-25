import 'dart:ui';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import 'app_surface.dart';
import 'motion.dart';
import 'vivid.dart';

/// Vùng nội dung thấp hơn mức này (bàn phím mở, xoay ngang) thì chuyển bố cục gọn.
const double kCompactBodyHeight = 460;

/// Thanh chọn một trong vài phương án.
class IosSegmentedSwitch<T> extends StatelessWidget {
  final List<IosSegmentOption<T>> options;
  final T selectedValue;
  final ValueChanged<T> onChanged;
  final LinearGradient? activeGradient;

  const IosSegmentedSwitch({
    super.key,
    required this.options,
    required this.selectedValue,
    required this.onChanged,
    this.activeGradient,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppTheme.fillOf(isDark),
        borderRadius: BorderRadius.circular(AppTheme.radiusControl),
        border: AppTheme.hairline(isDark),
      ),
      child: Row(
        children: [
          for (final opt in options)
            Expanded(
              child: Semantics(
                button: true,
                selected: opt.value == selectedValue,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    onChanged(opt.value);
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    curve: Curves.easeOutCubic,
                    height: 42,
                    alignment: Alignment.center,
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    decoration: BoxDecoration(
                      gradient: opt.value == selectedValue
                          ? SectionStyle.of(context).gradient
                          : null,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      opt.label,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        letterSpacing: -0.15,
                        color: opt.value == selectedValue
                            ? Colors.white
                            : AppTheme.mutedOf(isDark),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class IosSegmentOption<T> {
  final T value;
  final String label;

  const IosSegmentOption({required this.value, required this.label});
}

/// Nút chính dạng viên thuốc, màu phẳng.
class GradientPillButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final LinearGradient gradient;
  final VoidCallback? onPressed;
  final bool compact;

  const GradientPillButton({
    super.key,
    required this.label,
    required this.icon,
    required this.gradient,
    required this.onPressed,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedOpacity(
      duration: const Duration(milliseconds: 160),
      opacity: onPressed != null ? 1.0 : 0.48,
      child: AppPressable(
        enableHaptic: false,
        onTap: onPressed,
        child: Container(
          constraints: BoxConstraints(minHeight: compact ? 42 : 50),
          padding: EdgeInsets.symmetric(horizontal: compact ? 15 : 20),
          decoration: BoxDecoration(
            gradient: gradient,
            borderRadius: BorderRadius.circular(AppTheme.radiusControl),
            boxShadow: [
              BoxShadow(
                color: gradient.colors.first.withAlpha(80),
                blurRadius: 16,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: Colors.white, size: compact ? 18 : 20),
              const SizedBox(width: 7),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: compact ? 14 : 16,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.15,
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

/// Nút vuông bo góc chỉ có icon trên thanh tiêu đề.
class RoundIconButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final bool primary;

  const RoundIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.primary = false,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final onVivid = OnVivid.of(context);
    final style = SectionStyle.of(context);
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      style: IconButton.styleFrom(
        fixedSize: const Size.square(44),
        backgroundColor: onVivid
            ? Colors.white.withValues(alpha: primary ? 1 : 0.2)
            : primary
                ? style.fill
                : AppTheme.fillOf(isDark),
        disabledBackgroundColor:
            onVivid ? Colors.white.withValues(alpha: 0.12) : null,
        foregroundColor: onVivid
            ? (primary ? style.fill : Colors.white)
            : primary
                ? Colors.white
                : AppTheme.inkOf(isDark),
        disabledForegroundColor: onVivid ? Colors.white70 : null,
        side: primary || onVivid
            ? null
            : BorderSide(color: AppTheme.lineOf(isDark)),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppTheme.radiusControl),
        ),
      ),
      icon: Icon(icon, size: 21),
    );
  }
}

/// Phím chọn nhanh / bộ lọc dạng viên thuốc.
class QuickValuePill extends StatelessWidget {
  final String label;
  final bool selected;
  final LinearGradient? activeGradient;

  /// Mũi tên xuống: bấm để mở danh sách chọn.
  final bool showArrow;
  final VoidCallback onTap;

  const QuickValuePill({
    super.key,
    required this.label,
    required this.selected,
    this.activeGradient,
    this.showArrow = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Semantics(
      button: true,
      selected: selected,
      child: GestureDetector(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 170),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
          decoration: BoxDecoration(
            gradient: selected
                ? activeGradient ?? SectionStyle.of(context).gradient
                : null,
            color: selected ? null : AppTheme.fillOf(isDark),
            borderRadius: BorderRadius.circular(AppTheme.radiusChip),
            border: Border.all(
              color: selected ? Colors.transparent : AppTheme.lineOf(isDark),
            ),
          ),
          child: Text.rich(
            TextSpan(
              text: label,
              children: [
                if (showArrow)
                  WidgetSpan(
                    alignment: PlaceholderAlignment.middle,
                    child: Icon(
                      Icons.keyboard_arrow_down_rounded,
                      size: 18,
                      color: selected ? Colors.white : AppTheme.inkOf(isDark),
                    ),
                  ),
              ],
            ),
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              letterSpacing: -0.1,
              color: selected ? Colors.white : AppTheme.inkOf(isDark),
            ),
          ),
        ),
      ),
    );
  }
}

/// Nền phẳng của mọi màn hình.
class AmbientBackdrop extends StatelessWidget {
  final Widget child;

  const AmbientBackdrop({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return ColoredBox(
      color: isDark ? AppTheme.night : AppTheme.paper,
      child: child,
    );
  }
}

/// Khung giới hạn tỷ lệ chuẩn iPhone khi chạy trên màn hình rộng (PC/Tablet).
class AdaptivePhoneFrame extends StatelessWidget {
  final Widget child;

  const AdaptivePhoneFrame({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth <= 520) return child;
        final isDark = Theme.of(context).brightness == Brightness.dark;
        return ColoredBox(
          color: AppTheme.fillOf(isDark),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 450),
              child: ClipRect(
                // Khung đã nằm giữa, không chừa thêm lề tai thỏ hai bên.
                child: MediaQuery.removePadding(
                  context: context,
                  removeLeft: true,
                  removeRight: true,
                  child: child,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Thanh 6 tab dưới cùng; chỉ tab đang mở có nền màu.
class IosBottomDock extends StatelessWidget {
  final int selectedIndex;
  final ValueChanged<int> onSelect;

  const IosBottomDock({
    super.key,
    required this.selectedIndex,
    required this.onSelect,
  });

  static const List<({String label, IconData icon, IconData activeIcon})>
      _items = [
    (
      label: 'Trang chủ',
      icon: Icons.home_outlined,
      activeIcon: Icons.home_rounded,
    ),
    (
      label: 'Tính',
      icon: Icons.calculate_outlined,
      activeIcon: Icons.calculate_rounded,
    ),
    (
      label: 'Kiểm máy',
      icon: Icons.fact_check_outlined,
      activeIcon: Icons.fact_check_rounded,
    ),
    (
      label: 'Công nghệ',
      icon: Icons.tune_rounded,
      activeIcon: Icons.tune_rounded,
    ),
    (
      label: 'Sổ tay',
      icon: Icons.menu_book_outlined,
      activeIcon: Icons.menu_book_rounded,
    ),
    (
      label: 'Tốc độ',
      icon: Icons.speed_outlined,
      activeIcon: Icons.speed_rounded,
    ),
  ];

  static const List<AppSection> _sections = [
    AppSection.main,
    AppSection.main,
    AppSection.main,
    AppSection.technology,
    AppSection.notebook,
    AppSection.speed,
  ];

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final active = SectionStyle.forSection(_sections[selectedIndex], isDark);
    final activeColor = active.tint;

    Widget item(int index) {
      final selected = index == selectedIndex;
      final color = selected ? activeColor : AppTheme.mutedOf(isDark);
      return Expanded(
        child: Semantics(
          button: true,
          selected: selected,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {
              HapticFeedback.selectionClick();
              onSelect(index);
            },
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: 46,
                  height: 32,
                  child: PopOnChange(
                    trigger: selected,
                    from: selected ? 0.72 : 1,
                    // Đổi màu cùng nhịp với nền trượt tới, không trắng trên trắng.
                    child: TweenAnimationBuilder<Color?>(
                      tween: ColorTween(
                        begin: AppTheme.mutedOf(isDark),
                        end: selected ? Colors.white : color,
                      ),
                      duration: Motion.of(context, Motion.quick),
                      builder: (_, tint, __) => Icon(
                        selected
                            ? _items[index].activeIcon
                            : _items[index].icon,
                        size: 22,
                        color: tint,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      _items[index].label,
                      maxLines: 1,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight:
                            selected ? FontWeight.w700 : FontWeight.w500,
                        color: color,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    // Sáu tab chật ngang nên chữ ở đây chỉ phóng to vừa phải.
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.15,
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.only(bottom: 10),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(28),
              boxShadow: [
                BoxShadow(
                  color: isDark
                      ? const Color(0x8A000000)
                      : active.fill.withAlpha(48),
                  blurRadius: 26,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(28),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: AppTheme.fillOf(isDark).withValues(alpha: 0.82),
                    borderRadius: BorderRadius.circular(28),
                    border: AppTheme.hairline(isDark),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(4, 8, 4, 8),
                    child: Stack(
                      children: [
                        // Nền của tab đang mở trượt sang tab vừa bấm.
                        Positioned.fill(
                          child: AnimatedAlign(
                            duration: Motion.of(context, Motion.quick),
                            curve: Motion.curve,
                            alignment: Alignment(
                              selectedIndex / (_items.length - 1) * 2 - 1,
                              -1,
                            ),
                            child: FractionallySizedBox(
                              widthFactor: 1 / _items.length,
                              child: Align(
                                alignment: Alignment.topCenter,
                                child: AnimatedContainer(
                                  duration: Motion.of(context, Motion.quick),
                                  width: 46,
                                  height: 32,
                                  decoration: BoxDecoration(
                                    gradient: active.gradient,
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        Row(children: List.generate(_items.length, item)),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
