import 'dart:ui';

import 'package:material_ui/material_ui.dart';

/// Thanh chuyển chế độ kiểu iOS Pill hiện đại, mượt mà.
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
    final trackColor =
        isDark ? const Color(0xFF1E293B) : const Color(0xFFEFF3F9);

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: trackColor,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(
          color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
          width: 0.8,
        ),
      ),
      child: Row(
        children: options.map((opt) {
          final selected = opt.value == selectedValue;
          return Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => onChanged(opt.value),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeOutCubic,
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  gradient: selected ? activeGradient : null,
                  color: selected && activeGradient == null
                      ? (isDark ? const Color(0xFF334155) : Colors.white)
                      : null,
                  borderRadius: BorderRadius.circular(11),
                  boxShadow: selected
                      ? [
                          BoxShadow(
                            color: Color.fromRGBO(
                              0,
                              0,
                              0,
                              activeGradient != null ? 0.16 : 0.08,
                            ),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ]
                      : null,
                ),
                child: Text(
                  opt.label,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                    color: selected
                        ? (activeGradient != null
                            ? Colors.white
                            : (isDark ? Colors.white : const Color(0xFF0F172A)))
                        : (isDark
                            ? const Color(0xFF94A3B8)
                            : const Color(0xFF64748B)),
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}

class IosSegmentOption<T> {
  final T value;
  final String label;

  const IosSegmentOption({required this.value, required this.label});
}

/// Nút bấm hiện đại có màu gradient linh hoạt, bo góc chuẩn iOS và đổ bóng mềm.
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

    return AnimatedOpacity(
      duration: const Duration(milliseconds: 160),
      opacity: enabled ? 1.0 : 0.5,
      child: Container(
        decoration: BoxDecoration(
          gradient: gradient,
          borderRadius: BorderRadius.circular(compact ? 14 : 18),
          boxShadow: enabled
              ? [
                  BoxShadow(
                    color: Color.fromRGBO(
                      (shadowBase.r * 255).round(),
                      (shadowBase.g * 255).round(),
                      (shadowBase.b * 255).round(),
                      0.34,
                    ),
                    blurRadius: 14,
                    offset: const Offset(0, 5),
                  ),
                ]
              : null,
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(compact ? 14 : 18),
          child: InkWell(
            borderRadius: BorderRadius.circular(compact ? 14 : 18),
            onTap: onPressed,
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: compact ? 13 : 18,
                vertical: compact ? 10 : 13,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon, color: Colors.white, size: compact ? 17 : 20),
                  const SizedBox(width: 7),
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: compact ? 13 : 14.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Phím chọn nhanh chỉ số sợi dạng pill hiện đại.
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
    final inactiveBg =
        isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9);
    final inactiveBorder =
        isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0);

    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
        decoration: BoxDecoration(
          gradient: selected ? activeGradient : null,
          color: selected ? null : inactiveBg,
          borderRadius: BorderRadius.circular(12),
          border: selected ? null : Border.all(color: inactiveBorder),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: Color.fromRGBO(
                      (activeGradient.colors.first.r * 255).round(),
                      (activeGradient.colors.first.g * 255).round(),
                      (activeGradient.colors.first.b * 255).round(),
                      0.28,
                    ),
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
            fontWeight: FontWeight.w700,
            color: selected
                ? Colors.white
                : (isDark ? const Color(0xFFE2E8F0) : const Color(0xFF334155)),
          ),
        ),
      ),
    );
  }
}

/// Nền ánh sáng Aurora Mesh tinh tế giúp giao diện có chiều sâu hiện đại.
class AmbientBackdrop extends StatelessWidget {
  final Widget child;

  const AmbientBackdrop({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final baseBg = isDark ? const Color(0xFF070B14) : const Color(0xFFF0F4FA);

    return ColoredBox(
      color: baseBg,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Positioned(
            top: -90,
            right: -70,
            child: IgnorePointer(
              child: Container(
                width: 260,
                height: 260,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      Color.fromRGBO(14, 165, 233, isDark ? 0.20 : 0.14),
                      const Color.fromRGBO(14, 165, 233, 0.0),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            top: 140,
            left: -90,
            child: IgnorePointer(
              child: Container(
                width: 250,
                height: 250,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      Color.fromRGBO(139, 92, 246, isDark ? 0.16 : 0.10),
                      const Color.fromRGBO(139, 92, 246, 0.0),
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

/// Khung giới hạn tỷ lệ chuẩn iPhone khi chạy trên màn hình rộng (PC/Tablet)
/// để giao diện luôn gọn sắc nét như trên iPhone thật.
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
        return AmbientBackdrop(
          child: Center(
            child: Container(
              constraints: const BoxConstraints(maxWidth: 450),
              decoration: BoxDecoration(
                boxShadow: [
                  BoxShadow(
                    color: Color.fromRGBO(0, 0, 0, isDark ? 0.45 : 0.10),
                    blurRadius: 32,
                    offset: const Offset(0, 8),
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

/// Thanh Floating Glass Island Dock chuẩn iOS 18 hiện đại.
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
      gradient: LinearGradient(
        colors: [Color(0xFF0284C7), Color(0xFF2563EB)],
      ),
    ),
    _DockItem(
      label: 'Công thức',
      icon: Icons.calculate_outlined,
      activeIcon: Icons.calculate_rounded,
      gradient: LinearGradient(
        colors: [Color(0xFF007AFF), Color(0xFF06B6D4)],
      ),
    ),
    _DockItem(
      label: 'Công nghệ',
      icon: Icons.photo_camera_back_outlined,
      activeIcon: Icons.photo_camera_back_rounded,
      gradient: LinearGradient(
        colors: [Color(0xFF7C3AED), Color(0xFFEC4899)],
      ),
    ),
    _DockItem(
      label: 'Ghi chú',
      icon: Icons.sticky_note_2_outlined,
      activeIcon: Icons.sticky_note_2_rounded,
      gradient: LinearGradient(
        colors: [Color(0xFFF97316), Color(0xFFF59E0B)],
      ),
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final glassBg = isDark
        ? const Color.fromRGBO(17, 24, 39, 0.86)
        : const Color.fromRGBO(255, 255, 255, 0.88);
    final borderColor = isDark
        ? const Color.fromRGBO(255, 255, 255, 0.10)
        : const Color.fromRGBO(15, 23, 42, 0.08);
    final inactiveColor =
        isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 4, 14, 10),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(26),
            boxShadow: [
              BoxShadow(
                color: Color.fromRGBO(15, 23, 42, isDark ? 0.45 : 0.10),
                blurRadius: 24,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(26),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
                decoration: BoxDecoration(
                  color: glassBg,
                  borderRadius: BorderRadius.circular(26),
                  border: Border.all(color: borderColor, width: 1),
                ),
                child: Row(
                  children: List.generate(_items.length, (index) {
                    final item = _items[index];
                    final selected = index == selectedIndex;
                    final accent = item.gradient.colors.first;

                    return Expanded(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => onSelect(index),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 220),
                          curve: Curves.easeOutCubic,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 7,
                          ),
                          decoration: BoxDecoration(
                            gradient: selected ? item.gradient : null,
                            borderRadius: BorderRadius.circular(20),
                            boxShadow: selected
                                ? [
                                    BoxShadow(
                                      color: Color.fromRGBO(
                                        (accent.r * 255).round(),
                                        (accent.g * 255).round(),
                                        (accent.b * 255).round(),
                                        0.32,
                                      ),
                                      blurRadius: 10,
                                      offset: const Offset(0, 3),
                                    ),
                                  ]
                                : null,
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                selected ? item.activeIcon : item.icon,
                                size: 21,
                                color: selected ? Colors.white : inactiveColor,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                item.label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: selected
                                      ? FontWeight.w800
                                      : FontWeight.w600,
                                  color:
                                      selected ? Colors.white : inactiveColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  }),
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
  final LinearGradient gradient;

  const _DockItem({
    required this.label,
    required this.icon,
    required this.activeIcon,
    required this.gradient,
  });
}
