import 'dart:ui';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import 'liquid_glass.dart';

/// Thanh chuyển chế độ kiểu iOS 26 với con trượt Liquid Glass trượt ngang mượt mà.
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
    final count = options.isEmpty ? 1 : options.length;
    var selectedIdx = options.indexWhere((o) => o.value == selectedValue);
    if (selectedIdx < 0) selectedIdx = 0;

    final trackBg = isDark
        ? const Color.fromRGBO(255, 255, 255, 0.08)
        : const Color.fromRGBO(120, 120, 128, 0.12);

    return Container(
      padding: const EdgeInsets.all(3.5),
      decoration: BoxDecoration(
        color: trackBg,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(
          color: isDark
              ? const Color.fromRGBO(255, 255, 255, 0.10)
              : const Color.fromRGBO(255, 255, 255, 0.65),
          width: 0.75,
        ),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final slotWidth = constraints.maxWidth / count;
          final shadowBase =
              activeGradient?.colors.first ?? AppTheme.primaryBlue;

          return Stack(
            children: [
              // Con trượt kính trượt mượt dưới nhãn
              AnimatedPositioned(
                duration: const Duration(milliseconds: 250),
                curve: Curves.easeOutCubic,
                left: selectedIdx * slotWidth,
                top: 0,
                bottom: 0,
                width: slotWidth,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: activeGradient,
                    color: activeGradient == null
                        ? (isDark
                              ? const Color.fromRGBO(255, 255, 255, 0.18)
                              : Colors.white)
                        : null,
                    borderRadius: BorderRadius.circular(11.5),
                    border: Border.all(
                      color: activeGradient != null
                          ? const Color.fromRGBO(255, 255, 255, 0.38)
                          : (isDark
                                ? const Color.fromRGBO(255, 255, 255, 0.20)
                                : Colors.white),
                      width: 0.8,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: activeGradient != null
                            ? shadowBase.withValues(alpha: 0.24)
                            : Color.fromRGBO(0, 0, 0, isDark ? 0.30 : 0.08),
                        blurRadius: 10,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                ),
              ),
              Row(
                children: options.map((opt) {
                  final selected = opt.value == selectedValue;
                  final fg = selected
                      ? (activeGradient != null
                            ? Colors.white
                            : (isDark
                                  ? Colors.white
                                  : AppTheme.iosLabelLight))
                      : (isDark
                            ? AppTheme.iosSecondaryLabelDark
                            : AppTheme.iosSecondaryLabelLight);

                  return Expanded(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        onChanged(opt.value);
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 9,
                        ),
                        child: AnimatedDefaultTextStyle(
                          duration: const Duration(milliseconds: 180),
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: selected
                                ? FontWeight.w600
                                : FontWeight.w500,
                            letterSpacing: -0.15,
                            color: fg,
                          ),
                          child: Text(
                            opt.label,
                            textAlign: TextAlign.center,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
          );
        },
      ),
    );
  }
}

class IosSegmentOption<T> {
  final T value;
  final String label;

  const IosSegmentOption({required this.value, required this.label});
}

/// Nút bấm chuẩn Apple với ánh bóng kính trên đỉnh và hiệu ứng nhấn mượt.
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
    final shadowBase = gradient.colors.first;
    final enabled = onPressed != null;
    final radius = compact ? 14.0 : 16.0;

    return AnimatedOpacity(
      duration: const Duration(milliseconds: 160),
      opacity: enabled ? 1.0 : 0.48,
      child: LiquidGlassPressable(
        pressedScale: 0.96,
        enableHaptic: false,
        onTap: onPressed,
        child: Container(
          decoration: BoxDecoration(
            gradient: gradient,
            borderRadius: BorderRadius.circular(radius),
            border: Border.all(
              color: const Color.fromRGBO(255, 255, 255, 0.34),
              width: 0.9,
            ),
            boxShadow: enabled
                ? [
                    BoxShadow(
                      color: Color.fromRGBO(
                        (shadowBase.r * 255).round(),
                        (shadowBase.g * 255).round(),
                        (shadowBase.b * 255).round(),
                        0.28,
                      ),
                      blurRadius: 14,
                      offset: const Offset(0, 5),
                    ),
                  ]
                : null,
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: compact ? 15 : 19,
                child: const IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          Color.fromRGBO(255, 255, 255, 0.28),
                          Color.fromRGBO(255, 255, 255, 0.0),
                        ],
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                      ),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: compact ? 13 : 18,
                  vertical: compact ? 8.5 : 12.5,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(icon, color: Colors.white, size: compact ? 17 : 19),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: compact ? 13 : 14.5,
                          fontWeight: FontWeight.w600,
                          letterSpacing: -0.15,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Phím chọn nhanh chỉ số dạng viên nang kính iOS.
class QuickValuePill extends StatelessWidget {
  final String label;
  final bool selected;
  final LinearGradient activeGradient;
  final VoidCallback onTap;

  const QuickValuePill({
    super.key,
    required this.label,
    required this.selected,
    required this.activeGradient,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final shadowBase = activeGradient.colors.first;
    final inactiveBg = isDark
        ? const Color.fromRGBO(255, 255, 255, 0.07)
        : Colors.white.withValues(alpha: 0.72);
    final inactiveBorder = isDark
        ? const Color.fromRGBO(255, 255, 255, 0.14)
        : const Color.fromRGBO(255, 255, 255, 0.90);

    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 170),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          gradient: selected ? activeGradient : null,
          color: selected ? null : inactiveBg,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected
                ? const Color.fromRGBO(255, 255, 255, 0.36)
                : inactiveBorder,
            width: 0.85,
          ),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: shadowBase.withValues(alpha: 0.25),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ]
              : null,
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.1,
            color: selected
                ? Colors.white
                : (isDark ? AppTheme.iosLabelDark : AppTheme.iosLabelLight),
          ),
        ),
      ),
    );
  }
}

/// Nền ánh sáng Aurora đa lớp giúp các khối Liquid Glass tán xạ màu sắc iOS chuẩn mực.
class AmbientBackdrop extends StatelessWidget {
  final Widget child;

  const AmbientBackdrop({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final spec = AppTheme.spec;
    final baseBg = isDark ? spec.darkScaffoldBg : spec.lightScaffoldBg;
    final orbs = isDark ? spec.darkOrbs : spec.lightOrbs;

    return ColoredBox(
      color: baseBg,
      child: Stack(
        fit: StackFit.expand,
        children: [
          // Dải sáng chéo dịu chuẩn hình nền iOS 26 để kính khúc xạ đều
          IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    orbs[0].withValues(alpha: isDark ? 0.16 : 0.12),
                    baseBg.withValues(alpha: 0.0),
                    orbs[1].withValues(alpha: isDark ? 0.12 : 0.10),
                  ],
                  begin: Alignment.topRight,
                  end: Alignment.bottomLeft,
                ),
              ),
            ),
          ),
          Positioned(
            top: -115,
            right: -85,
            child: IgnorePointer(
              child: Container(
                width: 340,
                height: 340,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      orbs[0].withValues(alpha: isDark ? 0.28 : 0.22),
                      orbs[0].withValues(alpha: 0.0),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            top: 210,
            left: -120,
            child: IgnorePointer(
              child: Container(
                width: 310,
                height: 310,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      orbs[1].withValues(alpha: isDark ? 0.22 : 0.18),
                      orbs[1].withValues(alpha: 0.0),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            bottom: -110,
            right: -45,
            child: IgnorePointer(
              child: Container(
                width: 320,
                height: 320,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      orbs[2].withValues(alpha: isDark ? 0.20 : 0.15),
                      orbs[2].withValues(alpha: 0.0),
                    ],
                  ),
                ),
              ),
            ),
          ),
          child,
        ],
      ),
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
        if (constraints.maxWidth <= 520) {
          return child;
        }
        final isDark = Theme.of(context).brightness == Brightness.dark;
        final spec = AppTheme.spec;
        return AmbientBackdrop(
          child: Center(
            child: Container(
              constraints: const BoxConstraints(maxWidth: 450),
              decoration: BoxDecoration(
                border: Border.symmetric(
                  vertical: BorderSide(
                    color: isDark
                        ? const Color.fromRGBO(255, 255, 255, 0.12)
                        : const Color.fromRGBO(255, 255, 255, 0.85),
                    width: 0.9,
                  ),
                ),
                boxShadow: [
                  BoxShadow(
                    color: isDark
                        ? const Color.fromRGBO(0, 0, 0, 0.55)
                        : spec.primary.withValues(alpha: 0.14),
                    blurRadius: 38,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              clipBehavior: Clip.antiAlias,
              child: child,
            ),
          ),
        );
      },
    );
  }
}

/// Thanh Floating Liquid Glass Capsule Dock chuẩn WWDC25 / iOS 26.
class IosBottomDock extends StatelessWidget {
  final int selectedIndex;
  final ValueChanged<int> onSelect;

  const IosBottomDock({
    super.key,
    required this.selectedIndex,
    required this.onSelect,
  });

  static const List<_DockItem> _items = [
    _DockItem(
      label: 'Menu',
      icon: Icons.grid_view_outlined,
      activeIcon: Icons.grid_view_rounded,
    ),
    _DockItem(
      label: 'Công thức',
      icon: Icons.calculate_outlined,
      activeIcon: Icons.calculate_rounded,
    ),
    _DockItem(
      label: 'Công nghệ',
      icon: Icons.photo_camera_back_outlined,
      activeIcon: Icons.photo_camera_back_rounded,
    ),
    _DockItem(
      label: 'Ghi chú',
      icon: Icons.sticky_note_2_outlined,
      activeIcon: Icons.sticky_note_2_rounded,
    ),
    _DockItem(
      label: 'Tốc độ',
      icon: Icons.speed_outlined,
      activeIcon: Icons.speed_rounded,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final spec = AppTheme.spec;
    final activeColor = isDark ? spec.primaryDark : spec.primary;
    final inactiveColor = isDark
        ? const Color(0xFFAEAEB2)
        : const Color(0xFF636366);

    final glassTop = isDark
        ? const Color.fromRGBO(28, 32, 42, 0.78)
        : const Color.fromRGBO(255, 255, 255, 0.80);
    final glassBottom = isDark
        ? const Color.fromRGBO(16, 18, 26, 0.74)
        : const Color.fromRGBO(242, 246, 252, 0.74);

    final activeIdx = selectedIndex.clamp(0, _items.length - 1);

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(32),
            boxShadow: [
              BoxShadow(
                color: isDark
                    ? const Color.fromRGBO(0, 0, 0, 0.48)
                    : spec.primary.withValues(alpha: 0.14),
                blurRadius: 28,
                offset: const Offset(0, 9),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(32),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 32, sigmaY: 32),
              child: CustomPaint(
                foregroundPainter: LiquidGlassRimPainter(
                  borderRadius: 32,
                  isDark: isDark,
                  tintColor: activeColor,
                  strokeWidth: 1.0,
                ),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 5,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [glassTop, glassBottom],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(32),
                  ),
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final slotWidth = constraints.maxWidth / _items.length;
                      return Stack(
                        children: [
                          // Viên nang kính thấu kính trượt mượt giữa các tab
                          AnimatedPositioned(
                            duration: const Duration(milliseconds: 280),
                            curve: Curves.easeOutCubic,
                            left: activeIdx * slotWidth,
                            top: 0,
                            bottom: 0,
                            width: slotWidth,
                            child: Container(
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(26),
                                gradient: LinearGradient(
                                  colors: [
                                    activeColor.withValues(
                                      alpha: isDark ? 0.28 : 0.16,
                                    ),
                                    spec.secondary.withValues(
                                      alpha: isDark ? 0.14 : 0.08,
                                    ),
                                  ],
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                ),
                                border: Border.all(
                                  color: isDark
                                      ? const Color.fromRGBO(
                                          255,
                                          255,
                                          255,
                                          0.22,
                                        )
                                      : const Color.fromRGBO(
                                          255,
                                          255,
                                          255,
                                          0.95,
                                        ),
                                  width: 0.9,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: activeColor.withValues(
                                      alpha: isDark ? 0.22 : 0.14,
                                    ),
                                    blurRadius: 12,
                                    offset: const Offset(0, 3),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          Row(
                            children: List.generate(_items.length, (index) {
                              final item = _items[index];
                              final selected = index == selectedIndex;

                              return Expanded(
                                child: GestureDetector(
                                  behavior: HitTestBehavior.opaque,
                                  onTap: () {
                                    HapticFeedback.selectionClick();
                                    onSelect(index);
                                  },
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 2,
                                      vertical: 7.5,
                                    ),
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        AnimatedScale(
                                          scale: selected ? 1.08 : 1.0,
                                          duration: const Duration(
                                            milliseconds: 220,
                                          ),
                                          curve: Curves.easeOutBack,
                                          child: Icon(
                                            selected
                                                ? item.activeIcon
                                                : item.icon,
                                            size: 21,
                                            color: selected
                                                ? activeColor
                                                : inactiveColor,
                                          ),
                                        ),
                                        const SizedBox(height: 2.5),
                                        Text(
                                          item.label,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 10.5,
                                            letterSpacing: -0.1,
                                            fontWeight: selected
                                                ? FontWeight.w700
                                                : FontWeight.w500,
                                            color: selected
                                                ? activeColor
                                                : inactiveColor,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            }),
                          ),
                        ],
                      );
                    },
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

class _DockItem {
  final String label;
  final IconData icon;
  final IconData activeIcon;

  const _DockItem({
    required this.label,
    required this.icon,
    required this.activeIcon,
  });
}
