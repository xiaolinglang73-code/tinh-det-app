import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../models/formula_definition.dart';
import '../services/app_preferences_storage.dart';
import '../theme/app_theme.dart';
import '../widgets/app_logo.dart';
import '../widgets/liquid_glass.dart';

class MenuScreen extends StatelessWidget {
  final int technologyCount;
  final int noteCount;
  final int speedCount;
  final ValueChanged<String> onSelectFormula;
  final VoidCallback onOpenFormulas;
  final VoidCallback onOpenTechnologies;
  final VoidCallback onQuickCaptureTech;
  final VoidCallback onOpenNotes;
  final VoidCallback? onOpenSpeedTable;
  final VoidCallback? onOpenBackup;

  const MenuScreen({
    super.key,
    required this.technologyCount,
    required this.noteCount,
    this.speedCount = 0,
    required this.onSelectFormula,
    required this.onOpenFormulas,
    required this.onOpenTechnologies,
    required this.onQuickCaptureTech,
    required this.onOpenNotes,
    this.onOpenSpeedTable,
    this.onOpenBackup,
  });

  void _openPalettePicker(BuildContext context) {
    HapticFeedback.selectionClick();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const _PalettePickerSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final formulas = FormulaDefinition.catalog;
    final spec = AppTheme.spec;
    final primaryAccent = isDark ? spec.primaryDark : spec.primary;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: CustomScrollView(
        slivers: [
          // Header kính iOS 26 & Dải Control Center tổng quan
          SliverToBoxAdapter(
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const AppLogo(size: 40, showShadow: false),
                        const SizedBox(width: 11),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'YIDOAN',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: isDark
                                      ? AppTheme.iosLabelDark
                                      : AppTheme.iosLabelLight,
                                  fontSize: 22,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.5,
                                  height: 1.06,
                                ),
                              ),
                              Text(
                                'Sổ tay KCS & Công nghệ Dệt',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        // Nút chọn bảng màu iOS
                        _HeaderGlassIconButton(
                          key: const ValueKey('palette_picker_button'),
                          tooltip: 'Đổi màu giao diện iOS',
                          icon: Icons.palette_rounded,
                          tintColor: primaryAccent,
                          onTap: () => _openPalettePicker(context),
                        ),
                        const SizedBox(width: 6),
                        // Nút đổi nhanh nền Sáng / Tối / Tự động
                        ValueListenableBuilder<ThemeMode>(
                          valueListenable:
                              AppPreferencesStorage.instance.themeModeNotifier,
                          builder: (context, mode, _) {
                            final icon = switch (mode) {
                              ThemeMode.light => Icons.light_mode_rounded,
                              ThemeMode.dark => Icons.dark_mode_rounded,
                              ThemeMode.system =>
                                Icons.brightness_auto_rounded,
                            };
                            final tip = switch (mode) {
                              ThemeMode.light => 'Nền Sáng (chạm để đổi)',
                              ThemeMode.dark => 'Nền Tối (chạm để đổi)',
                              ThemeMode.system => 'Theo hệ thống (chạm để đổi)',
                            };
                            return _HeaderGlassIconButton(
                              key: const ValueKey('theme_mode_toggle'),
                              tooltip: tip,
                              icon: icon,
                              tintColor: primaryAccent,
                              onTap: () {
                                HapticFeedback.selectionClick();
                                AppPreferencesStorage.instance.cycleThemeMode();
                              },
                            );
                          },
                        ),
                        const SizedBox(width: 6),
                        // Nút chụp nhanh CN ánh kính nổi bật chuẩn iOS
                        LiquidGlassPressable(
                          onTap: onQuickCaptureTech,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 11,
                              vertical: 8.5,
                            ),
                            decoration: BoxDecoration(
                              gradient: spec.brandGradient,
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(
                                color: const Color.fromRGBO(255, 255, 255, 0.34),
                                width: 0.85,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: spec.primary.withValues(alpha: 0.28),
                                  blurRadius: 10,
                                  offset: const Offset(0, 3),
                                ),
                              ],
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.camera_alt_rounded,
                                  color: Colors.white,
                                  size: 15.5,
                                ),
                                SizedBox(width: 4),
                                Text(
                                  'Chụp',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 15),

                    // Control Center Glass Strip: Kính mờ thực thụ + màu nhận diện Apple rõ nét
                    LiquidGlassSurface(
                      enableBlur: true,
                      borderRadius: 24,
                      tintColor: spec.primary,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 11,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: _ControlCenterStatCell(
                              label: 'Công thức',
                              value: '${formulas.length}',
                              icon: Icons.calculate_rounded,
                              accent: spec.primary,
                              onTap: onOpenFormulas,
                            ),
                          ),
                          if (onOpenSpeedTable != null) ...[
                            const SizedBox(width: 6),
                            Expanded(
                              child: _ControlCenterStatCell(
                                label: 'Tốc độ',
                                value: '$speedCount',
                                icon: Icons.speed_rounded,
                                accent: spec.accentTeal,
                                onTap: onOpenSpeedTable!,
                              ),
                            ),
                          ],
                          const SizedBox(width: 6),
                          Expanded(
                            child: _ControlCenterStatCell(
                              label: 'Công nghệ',
                              value: '$technologyCount',
                              icon: Icons.photo_camera_back_rounded,
                              accent: spec.indigoDeep,
                              onTap: onOpenTechnologies,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: _ControlCenterStatCell(
                              label: 'Ghi chú',
                              value: '$noteCount',
                              icon: Icons.sticky_note_2_rounded,
                              accent: spec.orangeAccent,
                              onTap: onOpenNotes,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          // Mục 1: Danh mục công thức (Apple Shortcuts / iOS 26 Bento Glass Grid 2 cột)
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 10),
            sliver: SliverToBoxAdapter(
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Danh mục công thức',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.3,
                      ),
                    ),
                  ),
                  GestureDetector(
                    onTap: onOpenFormulas,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4.5,
                      ),
                      decoration: BoxDecoration(
                        color: primaryAccent.withValues(
                          alpha: isDark ? 0.16 : 0.10,
                        ),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Xem tất cả',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: colorScheme.primary,
                            ),
                          ),
                          Icon(
                            Icons.chevron_right_rounded,
                            size: 15,
                            color: colorScheme.primary,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            sliver: SliverGrid(
              delegate: SliverChildBuilderDelegate(
                (context, index) {
                  final formula = formulas[index];
                  return _IosGlassBentoTile(
                    formula: formula,
                    isDark: isDark,
                    onTap: () => onSelectFormula(formula.id),
                  );
                },
                childCount: formulas.length,
              ),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
                mainAxisExtent: 114,
              ),
            ),
          ),

          // Mục 2: Lưu trữ & Tra cứu nhanh (Apple Liquid Glass Modules)
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 10),
            sliver: SliverToBoxAdapter(
              child: Text(
                'Lưu trữ & Tra cứu nhanh',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.3,
                ),
              ),
            ),
          ),

          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 110),
            sliver: SliverToBoxAdapter(
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: _GlassUtilityTile(
                          title: 'Công nghệ ảnh',
                          subtitle: 'Chụp & tìm theo tên CN',
                          badgeText: '$technologyCount mục',
                          icon: Icons.photo_camera_back_rounded,
                          gradient: spec.techGradient,
                          onTap: onOpenTechnologies,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _GlassUtilityTile(
                          title: 'Ghi chú',
                          subtitle: 'Thông số máy & ca làm',
                          badgeText: '$noteCount mục',
                          icon: Icons.edit_note_rounded,
                          gradient: spec.noteGradient,
                          onTap: onOpenNotes,
                        ),
                      ),
                    ],
                  ),
                  if (onOpenSpeedTable != null || onOpenBackup != null) ...[
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        if (onOpenSpeedTable != null)
                          Expanded(
                            child: _GlassUtilityTile(
                              title: 'Bảng tốc độ',
                              subtitle: 'Nhập Excel • Lọc & tìm',
                              badgeText: speedCount > 0
                                  ? '$speedCount mã'
                                  : 'Mở bảng',
                              icon: Icons.speed_rounded,
                              gradient: spec.speedGradient,
                              onTap: onOpenSpeedTable!,
                            ),
                          ),
                        if (onOpenSpeedTable != null && onOpenBackup != null)
                          const SizedBox(width: 10),
                        if (onOpenBackup != null)
                          Expanded(
                            child: _GlassUtilityTile(
                              title: 'Sao lưu',
                              subtitle: 'Xuất & khôi phục .zip',
                              badgeText: 'An toàn',
                              icon: Icons.cloud_sync_rounded,
                              gradient: spec.dryWeightGradient,
                              onTap: onOpenBackup!,
                            ),
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HeaderGlassIconButton extends StatelessWidget {
  final String tooltip;
  final IconData icon;
  final Color tintColor;
  final VoidCallback onTap;

  const _HeaderGlassIconButton({
    super.key,
    required this.tooltip,
    required this.icon,
    required this.tintColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Tooltip(
      message: tooltip,
      child: LiquidGlassPressable(
        pressedScale: 0.92,
        enableHaptic: false,
        onTap: onTap,
        child: LiquidGlassSurface(
          enableBlur: false,
          borderRadius: 18,
          tintColor: tintColor,
          boxShadow: const [],
          padding: const EdgeInsets.all(8.5),
          child: Icon(
            icon,
            size: 18,
            color: isDark ? Colors.white : tintColor,
          ),
        ),
      ),
    );
  }
}

class _ControlCenterStatCell extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color accent;
  final VoidCallback onTap;

  const _ControlCenterStatCell({
    required this.label,
    required this.value,
    required this.icon,
    required this.accent,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final displayAccent = isDark
        ? Color.lerp(accent, Colors.white, 0.25)!
        : accent;

    return LiquidGlassPressable(
      pressedScale: 0.95,
      enableHaptic: false,
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 7),
        decoration: BoxDecoration(
          color: displayAccent.withValues(alpha: isDark ? 0.14 : 0.08),
          borderRadius: BorderRadius.circular(15),
          border: Border.all(
            color: displayAccent.withValues(alpha: isDark ? 0.22 : 0.16),
            width: 0.7,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 13.5, color: displayAccent),
                const SizedBox(width: 3),
                Flexible(
                  child: Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: isDark ? Colors.white : AppTheme.iosLabelLight,
                      letterSpacing: -0.3,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 2),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelSmall?.copyWith(
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
                color: displayAccent,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _IosGlassBentoTile extends StatelessWidget {
  final FormulaDefinition formula;
  final bool isDark;
  final VoidCallback onTap;

  const _IosGlassBentoTile({
    required this.formula,
    required this.isDark,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final gradient = formula.activeGradient;
    final accent = gradient.colors.first;

    return LiquidGlassPressable(
      onTap: onTap,
      child: LiquidGlassSurface(
        borderRadius: 22,
        tintColor: accent,
        lightOpacity: 0.70,
        darkOpacity: 0.66,
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Biểu tượng Apple iOS chuẩn squircle với ánh sáng đỉnh
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                gradient: gradient,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: const Color.fromRGBO(255, 255, 255, 0.34),
                  width: 0.8,
                ),
                boxShadow: [
                  BoxShadow(
                    color: accent.withValues(alpha: isDark ? 0.32 : 0.24),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Icon(formula.icon, color: Colors.white, size: 18),
            ),
            const Spacer(),
            Text(
              formula.name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.25,
                height: 1.2,
              ),
            ),
            const SizedBox(height: 2.5),
            Text(
              formula.shortFormula,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                fontSize: 11,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GlassUtilityTile extends StatelessWidget {
  final String title;
  final String subtitle;
  final String badgeText;
  final IconData icon;
  final LinearGradient gradient;
  final VoidCallback onTap;

  const _GlassUtilityTile({
    required this.title,
    required this.subtitle,
    required this.badgeText,
    required this.icon,
    required this.gradient,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final rawAccent = gradient.colors.first;
    final displayAccent = isDark
        ? Color.lerp(rawAccent, Colors.white, 0.25)!
        : rawAccent;

    return LiquidGlassPressable(
      onTap: onTap,
      child: LiquidGlassSurface(
        enableBlur: false,
        borderRadius: 22,
        tintColor: rawAccent,
        lightOpacity: 0.72,
        darkOpacity: 0.66,
        child: Stack(
          children: [
            // Dải hắt màu nhẹ ở góc đáy tạo chiều sâu kính màu iOS
            Positioned(
              right: -18,
              bottom: -18,
              child: IgnorePointer(
                child: Container(
                  width: 82,
                  height: 82,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        rawAccent.withValues(alpha: isDark ? 0.22 : 0.14),
                        rawAccent.withValues(alpha: 0.0),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          gradient: gradient,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: const Color.fromRGBO(255, 255, 255, 0.34),
                            width: 0.8,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: rawAccent.withValues(alpha: 0.25),
                              blurRadius: 8,
                              offset: const Offset(0, 3),
                            ),
                          ],
                        ),
                        child: Icon(icon, color: Colors.white, size: 18),
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: displayAccent.withValues(
                              alpha: isDark ? 0.20 : 0.11,
                            ),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            badgeText,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: displayAccent,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontSize: 11.5,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PalettePickerSheet extends StatelessWidget {
  const _PalettePickerSheet();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return ValueListenableBuilder<AppColorPalette>(
      valueListenable: AppPreferencesStorage.instance.paletteNotifier,
      builder: (context, activePalette, _) {
        return ValueListenableBuilder<ThemeMode>(
          valueListenable: AppPreferencesStorage.instance.themeModeNotifier,
          builder: (context, activeMode, _) {
            return ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(context).size.height * 0.85,
              ),
              child: LiquidGlassSheetFrame(
                borderRadius: 28,
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 22),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Center(
                        child: Container(
                          width: 38,
                          height: 4,
                          decoration: BoxDecoration(
                            color: Colors.grey.withAlpha(100),
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(9),
                            decoration: BoxDecoration(
                              gradient: AppTheme.brandGradient,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Icon(
                              Icons.palette_rounded,
                              color: Colors.white,
                              size: 20,
                            ),
                          ),
                          const SizedBox(width: 11),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Giao diện Liquid Glass',
                                  style: theme.textTheme.titleLarge?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  'Bảng màu chuẩn Apple iOS & chế độ Sáng/Tối',
                                  style: theme.textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          _ModeChoiceChip(
                            label: 'Tự động',
                            icon: Icons.brightness_auto_rounded,
                            selected: activeMode == ThemeMode.system,
                            onTap: () => AppPreferencesStorage.instance
                                .setThemeMode(ThemeMode.system),
                          ),
                          const SizedBox(width: 8),
                          _ModeChoiceChip(
                            label: 'Nền Sáng',
                            icon: Icons.light_mode_rounded,
                            selected: activeMode == ThemeMode.light,
                            onTap: () => AppPreferencesStorage.instance
                                .setThemeMode(ThemeMode.light),
                          ),
                          const SizedBox(width: 8),
                          _ModeChoiceChip(
                            label: 'Nền Tối',
                            icon: Icons.dark_mode_rounded,
                            selected: activeMode == ThemeMode.dark,
                            onTap: () => AppPreferencesStorage.instance
                                .setThemeMode(ThemeMode.dark),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Màu hệ thống iOS',
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 9),
                      ...AppColorPalette.values.map((palette) {
                        final spec = AppTheme.specFor(palette);
                        final selected = palette == activePalette;
                        final accent = isDark ? spec.primaryDark : spec.primary;
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: LiquidGlassPressable(
                            onTap: () {
                              AppPreferencesStorage.instance.setPalette(
                                palette,
                              );
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 11,
                              ),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(17),
                                color: selected
                                    ? accent.withValues(
                                        alpha: isDark ? 0.20 : 0.10,
                                      )
                                    : (isDark
                                          ? const Color.fromRGBO(
                                              255,
                                              255,
                                              255,
                                              0.05,
                                            )
                                          : const Color.fromRGBO(
                                              255,
                                              255,
                                              255,
                                              0.65,
                                            )),
                                border: Border.all(
                                  color: selected
                                      ? accent
                                      : (isDark
                                            ? const Color.fromRGBO(
                                                255,
                                                255,
                                                255,
                                                0.10,
                                              )
                                            : const Color.fromRGBO(
                                                255,
                                                255,
                                                255,
                                                0.90,
                                              )),
                                  width: selected ? 1.5 : 0.85,
                                ),
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    width: 36,
                                    height: 36,
                                    decoration: BoxDecoration(
                                      gradient: spec.heroGradient,
                                      borderRadius: BorderRadius.circular(11),
                                      border: Border.all(
                                        color: const Color.fromRGBO(
                                          255,
                                          255,
                                          255,
                                          0.40,
                                        ),
                                      ),
                                    ),
                                    child: Icon(
                                      palette.icon,
                                      color: Colors.white,
                                      size: 18,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          palette.displayName,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w700,
                                            fontSize: 14,
                                          ),
                                        ),
                                        const SizedBox(height: 1),
                                        Text(
                                          palette.subtitle,
                                          style: theme.textTheme.bodySmall,
                                        ),
                                      ],
                                    ),
                                  ),
                                  Icon(
                                    selected
                                        ? Icons.check_circle_rounded
                                        : Icons.radio_button_unchecked_rounded,
                                    color: selected
                                        ? accent
                                        : theme.colorScheme.onSurfaceVariant,
                                    size: 21,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      }),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class _ModeChoiceChip extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  const _ModeChoiceChip({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Expanded(
      child: GestureDetector(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 9),
          decoration: BoxDecoration(
            gradient: selected ? AppTheme.brandGradient : null,
            color: selected
                ? null
                : (isDark
                      ? const Color.fromRGBO(255, 255, 255, 0.08)
                      : const Color.fromRGBO(255, 255, 255, 0.72)),
            borderRadius: BorderRadius.circular(13),
            border: Border.all(
              color: selected
                  ? const Color.fromRGBO(255, 255, 255, 0.36)
                  : (isDark
                        ? const Color.fromRGBO(255, 255, 255, 0.12)
                        : const Color.fromRGBO(255, 255, 255, 0.90)),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 17,
                color: selected
                    ? Colors.white
                    : (isDark
                          ? AppTheme.iosLabelDark
                          : AppTheme.iosLabelLight),
              ),
              const SizedBox(height: 3),
              Text(
                label,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: selected
                      ? Colors.white
                      : (isDark
                            ? AppTheme.iosLabelDark
                            : AppTheme.iosLabelLight),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
