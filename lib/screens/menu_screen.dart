import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../models/ai_chat_message.dart';
import '../models/calculation_history.dart';
import '../models/formula_definition.dart';
import '../services/app_preferences_storage.dart';
import '../theme/app_theme.dart';
import '../widgets/app_surface.dart';

/// Trang chủ: tình hình kiểm máy trong ngày, công thức hay dùng, phép tính gần nhất.
class MenuScreen extends StatelessWidget {
  final List<AiChatSession> sessions;
  final List<CalculationHistoryItem> history;
  final ValueChanged<String> onSelectFormula;
  final VoidCallback onOpenAllFormulas;

  /// Mở lịch sử kiểm máy hôm nay, lọc theo kết quả vừa bấm.
  final ValueChanged<AiSessionVerdict> onOpenChecks;
  final VoidCallback onSearchSpeed;
  final VoidCallback onStartCheck;
  final VoidCallback? onOpenBackup;

  const MenuScreen({
    super.key,
    this.sessions = const [],
    this.history = const [],
    required this.onSelectFormula,
    required this.onOpenAllFormulas,
    required this.onOpenChecks,
    required this.onSearchSpeed,
    required this.onStartCheck,
    this.onOpenBackup,
  });

  /// 4 công thức được lưu lịch sử nhiều nhất, thiếu thì bù bằng bộ mặc định.
  List<FormulaDefinition> get _frequent {
    const defaults = [
      FormulaDefinition.weightDeviationId,
      FormulaDefinition.yarnFactorId,
      FormulaDefinition.dryingMoistureId,
      FormulaDefinition.flatPulleyId,
    ];
    final counts = <String, int>{};
    for (final item in history) {
      final id = FormulaDefinition.idForHistoryTitle(item.formulaTitle);
      if (id != null) counts[id] = (counts[id] ?? 0) + 1;
    }
    final byUse = counts.keys.toList()
      ..sort((a, b) => counts[b]!.compareTo(counts[a]!));
    final ids = <String>{...byUse, ...defaults}.take(4);
    return [
      for (final id in ids)
        FormulaDefinition.catalog.firstWhere((f) => f.id == id),
    ];
  }

  void _openSettings(BuildContext context) {
    HapticFeedback.selectionClick();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _SettingsSheet(onOpenBackup: onOpenBackup),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final summary = ShiftSummary.of(sessions, DateTime.now());
    final last = history.isEmpty ? null : history.first;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            _HomeHeader(
              headline: summary.headline,
              onSettings: () => _openSettings(context),
              onSearch: onSearchSpeed,
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _StartCheckButton(onTap: onStartCheck),
                  const SizedBox(height: 18),
                  _SectionTitle(
                    title: 'Đã kiểm hôm nay',
                    trailing: Text(
                      '${summary.total} máy',
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                  Row(
                    children: [
                      _VerdictStat(
                        count: summary.matched,
                        label: 'Khớp',
                        icon: Icons.check_rounded,
                        tone: AppTone.ok(isDark),
                        onTap: () =>
                            onOpenChecks(AiSessionVerdict.matched),
                      ),
                      const SizedBox(width: 8),
                      _VerdictStat(
                        count: summary.mismatch,
                        label: 'Có lệch',
                        icon: Icons.close_rounded,
                        tone: AppTone.bad(isDark),
                        onTap: () =>
                            onOpenChecks(AiSessionVerdict.mismatch),
                      ),
                      const SizedBox(width: 8),
                      _VerdictStat(
                        count: summary.unclear,
                        label: 'Chưa rõ',
                        icon: Icons.priority_high_rounded,
                        tone: AppTone.warn(isDark),
                        onTap: () =>
                            onOpenChecks(AiSessionVerdict.unclear),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  _SectionTitle(
                    title: 'Hay dùng',
                    trailing: TextButton(
                      onPressed: onOpenAllFormulas,
                      child: Text(
                        '${FormulaDefinition.catalog.length} công thức',
                      ),
                    ),
                  ),
                  for (var i = 0; i < 4; i += 2) ...[
                    if (i > 0) const SizedBox(height: 8),
                    Row(
                      children: [
                        _FormulaTile(
                          formula: _frequent[i],
                          onTap: onSelectFormula,
                        ),
                        const SizedBox(width: 8),
                        _FormulaTile(
                          formula: _frequent[i + 1],
                          onTap: onSelectFormula,
                        ),
                      ],
                    ),
                  ],
                  if (last != null) ...[
                    const SizedBox(height: 20),
                    const Divider(height: 1),
                    const SizedBox(height: 14),
                    Text(
                      'Phép tính vừa lưu',
                      style: theme.textTheme.bodySmall,
                    ),
                    const SizedBox(height: 2),
                    Text(last.inputSummary, style: theme.textTheme.titleSmall),
                    const SizedBox(height: 4),
                    Text(
                      last.resultSummary,
                      style: theme.textTheme.headlineSmall?.copyWith(
                        color: AppTheme.primaryOf(isDark),
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HomeHeader extends StatelessWidget {
  final String headline;
  final VoidCallback onSettings;
  final VoidCallback onSearch;

  const _HomeHeader({
    required this.headline,
    required this.onSettings,
    required this.onSearch,
  });

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: AppTheme.spec.primary,
      child: CustomPaint(
        painter: const YarnPainter(),
        child: SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'YIDOAN',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    IconButton(
                      key: const ValueKey('settings_button'),
                      tooltip: 'Cài đặt và sao lưu',
                      onPressed: onSettings,
                      style: IconButton.styleFrom(
                        fixedSize: const Size.square(44),
                        backgroundColor: AppTheme.ink.withValues(alpha: 0.38),
                        foregroundColor: Colors.white,
                      ),
                      icon: const Icon(Icons.settings_outlined, size: 21),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  headline,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 30,
                    height: 1.14,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.6,
                  ),
                ),
                const SizedBox(height: 16),
                AppPressable(
                  onTap: onSearch,
                  child: Container(
                    key: const ValueKey('home_search'),
                    height: 50,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(25),
                    ),
                    child: const Row(
                      children: [
                        Icon(
                          Icons.search_rounded,
                          size: 21,
                          color: AppTheme.iosSecondaryLabelLight,
                        ),
                        SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Tìm mã hàng, số máy',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: AppTheme.iosSecondaryLabelLight,
                              fontSize: 15,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Các vòng sợi quấn trên ống, một sợi vàng vắt chéo.
class YarnPainter extends CustomPainter {
  const YarnPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    final sx = size.width / 390;
    final sy = size.height / 250;
    final strand = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7
      ..color = const Color(0x21FFFFFF);
    for (var i = 0; i < 20; i++) {
      final x = i * 22.0;
      canvas.drawPath(
        Path()
          ..moveTo((x - 40) * sx, 250 * sy)
          ..cubicTo(
            (x + 20) * sx,
            170 * sy,
            (x + 60) * sx,
            90 * sy,
            (x + 150) * sx,
            -10 * sy,
          ),
        strand,
      );
    }
    canvas.drawPath(
      Path()
        ..moveTo(262 * sx, -10 * sy)
        ..cubicTo(285 * sx, 60 * sy, 318 * sx, 130 * sy, 400 * sx, 186 * sy),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6
        ..color = AppTheme.thread,
    );
  }

  @override
  bool shouldRepaint(covariant YarnPainter oldDelegate) => false;
}

class _SectionTitle extends StatelessWidget {
  final String title;
  final Widget trailing;

  const _SectionTitle({required this.title, required this.trailing});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 44,
      child: Row(
        children: [
          Expanded(
            child: Text(title, style: Theme.of(context).textTheme.titleLarge),
          ),
          trailing,
        ],
      ),
    );
  }
}

/// Việc chính của app. Màu vàng chỉ dành cho nút chụp ảnh kiểm máy.
class _StartCheckButton extends StatelessWidget {
  final VoidCallback onTap;

  const _StartCheckButton({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      child: AppPressable(
        key: const ValueKey('start_check_button'),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 13, 14, 13),
          decoration: BoxDecoration(
            color: AppTheme.thread,
            borderRadius: BorderRadius.circular(18),
          ),
          child: const Row(
            children: [
              Icon(
                Icons.photo_camera_outlined,
                color: AppTheme.ink,
                size: 26,
              ),
              SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Kiểm máy bằng ảnh',
                      style: TextStyle(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.ink,
                      ),
                    ),
                    Text(
                      'Chụp Đơn và màn hình máy, AI tự so',
                      style: TextStyle(fontSize: 13, color: AppTheme.ink),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: AppTheme.ink),
            ],
          ),
        ),
      ),
    );
  }
}

class _VerdictStat extends StatelessWidget {
  final int count;
  final String label;
  final IconData icon;
  final AppTone tone;
  final VoidCallback onTap;

  const _VerdictStat({
    required this.count,
    required this.label,
    required this.icon,
    required this.tone,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: AppPressable(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: tone.bg,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '$count',
                      style: TextStyle(
                        color: tone.fg,
                        fontSize: 28,
                        height: 1.1,
                        fontWeight: FontWeight.w800,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                  Icon(icon, size: 21, color: tone.fg),
                ],
              ),
              const SizedBox(height: 3),
              Text(
                label,
                style: TextStyle(
                  color: tone.fg,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FormulaTile extends StatelessWidget {
  final FormulaDefinition formula;
  final ValueChanged<String> onTap;

  const _FormulaTile({required this.formula, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Expanded(
      child: AppPressable(
        onTap: () => onTap(formula.id),
        child: AppSurface(
          filled: true,
          borderRadius: 16,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                formula.shortTitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                formula.tagline,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SettingsSheet extends StatelessWidget {
  final VoidCallback? onOpenBackup;

  const _SettingsSheet({this.onOpenBackup});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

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
              child: AppSheetFrame(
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
                      Text('Cài đặt', style: theme.textTheme.headlineSmall),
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
                      Text('Màu chủ đạo', style: theme.textTheme.titleSmall),
                      const SizedBox(height: 9),
                      for (final palette in AppColorPalette.values)
                        _PaletteRow(
                          palette: palette,
                          selected: palette == activePalette,
                        ),
                      if (onOpenBackup != null) ...[
                        const SizedBox(height: 8),
                        Text('Dữ liệu', style: theme.textTheme.titleSmall),
                        const SizedBox(height: 9),
                        AppPressable(
                          onTap: () {
                            Navigator.pop(context);
                            onOpenBackup!();
                          },
                          child: AppSurface(
                            filled: true,
                            borderRadius: 16,
                            padding: const EdgeInsets.all(14),
                            child: Row(
                              children: [
                                const Icon(Icons.save_alt_rounded, size: 22),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    'Sao lưu & khôi phục',
                                    style: theme.textTheme.titleSmall,
                                  ),
                                ),
                                const Icon(Icons.chevron_right_rounded),
                              ],
                            ),
                          ),
                        ),
                      ],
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
          padding: const EdgeInsets.symmetric(vertical: 11),
          decoration: BoxDecoration(
            color: selected ? AppTheme.spec.primary : AppTheme.fillOf(isDark),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 19,
                color: selected ? Colors.white : AppTheme.inkOf(isDark),
              ),
              const SizedBox(height: 4),
              Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: selected ? Colors.white : AppTheme.inkOf(isDark),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PaletteRow extends StatelessWidget {
  final AppColorPalette palette;
  final bool selected;

  const _PaletteRow({required this.palette, required this.selected});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return AppPressable(
      onTap: () => AppPreferencesStorage.instance.setPalette(palette),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: AppTheme.specFor(palette).primary,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                palette.displayName,
                style: theme.textTheme.titleSmall,
              ),
            ),
            if (selected)
              Icon(
                Icons.check_rounded,
                size: 22,
                color: AppTheme.primaryOf(isDark),
              ),
          ],
        ),
      ),
    );
  }
}
