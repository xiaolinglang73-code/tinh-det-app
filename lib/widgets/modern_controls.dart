import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import 'app_surface.dart';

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
        borderRadius: BorderRadius.circular(16),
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
                      color: opt.value == selectedValue
                          ? AppTheme.spec.primary
                          : AppTheme.spec.primary.withAlpha(0),
                      borderRadius: BorderRadius.circular(12),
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
            borderRadius: BorderRadius.circular(26),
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

/// Nút tròn chỉ có icon trên thanh tiêu đề.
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
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      style: IconButton.styleFrom(
        fixedSize: const Size.square(44),
        backgroundColor:
            primary ? AppTheme.spec.primary : AppTheme.fillOf(isDark),
        foregroundColor: primary ? Colors.white : AppTheme.inkOf(isDark),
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
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: selected
                ? activeGradient?.colors.first ?? AppTheme.spec.primary
                : AppTheme.fillOf(isDark),
            borderRadius: BorderRadius.circular(20),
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
              child: ClipRect(child: child),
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

  static const List<({String label, IconData icon, IconData activeIcon})> _items = [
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

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final activeColor = AppTheme.primaryOf(isDark);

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
                AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  width: 46,
                  height: 32,
                  decoration: BoxDecoration(
                    color: AppTheme.spec.primary.withAlpha(selected ? 255 : 0),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Icon(
                    selected ? _items[index].activeIcon : _items[index].icon,
                    size: 22,
                    color: selected ? Colors.white : color,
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
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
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
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: isDark ? AppTheme.night : AppTheme.paper,
          border: Border(top: BorderSide(color: AppTheme.lineOf(isDark))),
        ),
        child: SafeArea(
          top: false,
          minimum: const EdgeInsets.only(bottom: 8),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(4, 9, 4, 0),
            child: Row(children: List.generate(_items.length, item)),
          ),
        ),
      ),
    );
  }
}
