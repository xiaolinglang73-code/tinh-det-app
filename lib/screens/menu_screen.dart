import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../models/ai_chat_message.dart';
import '../models/calculation_history.dart';
import '../models/formula_definition.dart';
import '../services/app_preferences_storage.dart';
import '../theme/app_theme.dart';
import '../widgets/app_logo.dart';
import '../widgets/app_surface.dart';
import '../widgets/modern_controls.dart';
import '../widgets/motion.dart';
import '../widgets/vivid.dart';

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
  final VoidCallback onOpenTechnologies;
  final int speedCount;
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
    required this.onOpenTechnologies,
    this.speedCount = 0,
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
    final summary = ShiftSummary.of(sessions, DateTime.now());
    final last = history.isEmpty ? null : history.first;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        child: ListView(
          padding: EdgeInsets.only(
            bottom: MediaQuery.paddingOf(context).bottom,
          ),
          children: [
            _HomeHero(
              summary: summary,
              onSettings: () => _openSettings(context),
              onSearch: onSearchSpeed,
              onOpenChecks: onOpenChecks,
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  FadeSlideIn(
                    order: 2,
                    child: _StartCheckButton(onTap: onStartCheck),
                  ),
                  const SizedBox(height: 12),
                  FadeSlideIn(
                    order: 3,
                    child: IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _LookupTile(
                            section: AppSection.technology,
                            icon: Icons.tune_rounded,
                            label: 'Tra công nghệ',
                            detail: 'USTER, LOEPFE',
                            onTap: onOpenTechnologies,
                          ),
                          const SizedBox(width: 12),
                          _LookupTile(
                            section: AppSection.speed,
                            icon: Icons.speed_rounded,
                            label: 'Tra tốc độ',
                            detail: speedCount > 0
                                ? '$speedCount dòng'
                                : 'Theo mã, theo máy',
                            onTap: onSearchSpeed,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  FadeSlideIn(
                    order: 3,
                    child: _SectionTitle(
                      title: 'Hay dùng',
                      trailing: TextButton(
                        onPressed: onOpenAllFormulas,
                        child: Text(
                          '${FormulaDefinition.catalog.length} công thức',
                        ),
                      ),
                    ),
                  ),
                  for (var i = 0; i < 4; i += 2) ...[
                    if (i > 0) const SizedBox(height: 10),
                    FadeSlideIn(
                      order: 3 + i ~/ 2,
                      child: Row(
                        children: [
                          _FormulaTile(
                            formula: _frequent[i],
                            onTap: onSelectFormula,
                          ),
                          const SizedBox(width: 10),
                          _FormulaTile(
                            formula: _frequent[i + 1],
                            onTap: onSelectFormula,
                          ),
                        ],
                      ),
                    ),
                  ],
                  if (last != null) ...[
                    const SizedBox(height: 10),
                    AppSurface(
                      filled: true,
                      padding: const EdgeInsets.fromLTRB(16, 13, 16, 14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            'Phép tính vừa lưu',
                            style: theme.textTheme.bodySmall,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            last.resultSummary,
                            style: theme.textTheme.titleLarge,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            last.inputSummary,
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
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

/// Đầu trang chủ: nền sợi chạy, câu tóm tắt, vòng kết quả và thẻ số liệu.
class _HomeHero extends StatelessWidget {
  final ShiftSummary summary;
  final VoidCallback onSettings;
  final VoidCallback onSearch;
  final ValueChanged<AiSessionVerdict> onOpenChecks;

  const _HomeHero({
    required this.summary,
    required this.onSettings,
    required this.onSearch,
    required this.onOpenChecks,
  });

  static String _today() {
    const days = [
      'Thứ Hai',
      'Thứ Ba',
      'Thứ Tư',
      'Thứ Năm',
      'Thứ Sáu',
      'Thứ Bảy',
      'Chủ Nhật',
    ];
    final now = DateTime.now();
    return '${days[now.weekday - 1]}, ${now.day} tháng ${now.month}';
  }

  @override
  Widget build(BuildContext context) {
    const white = Colors.white;
    return Stack(
      children: [
        // Thẻ số liệu nằm vắt qua mép dưới của nền màu.
        const Positioned.fill(
          bottom: 58,
          child: ClipRRect(
            borderRadius: BorderRadius.vertical(bottom: Radius.circular(36)),
            child: WeaveBackdrop(),
          ),
        ),
        SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const AppLogo(size: 42),
                    const SizedBox(width: 11),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'YIDOAN',
                            style: TextStyle(
                              color: white,
                              fontSize: 15.5,
                              height: 1.25,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            _today(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: white, fontSize: 13),
                          ),
                        ],
                      ),
                    ),
                    OnVivid(
                      child: RoundIconButton(
                        key: const ValueKey('settings_button'),
                        tooltip: 'Cài đặt và sao lưu',
                        icon: Icons.settings_outlined,
                        onPressed: onSettings,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 22),
                FadeSlideIn(
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          summary.headline,
                          style: const TextStyle(
                            color: white,
                            fontSize: 26,
                            height: 1.16,
                            letterSpacing: -0.7,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      ResultRing(
                        size: 94,
                        parts: [
                          (summary.matched, const Color(0xFF4BE8A8)),
                          (summary.mismatch, const Color(0xFFFF8272)),
                          (summary.unclear, const Color(0xFFFFD257)),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                AppPressable(
                  onTap: onSearch,
                  child: Container(
                    key: const ValueKey('home_search'),
                    constraints: const BoxConstraints(minHeight: 50),
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    decoration: BoxDecoration(
                      color: white.withValues(alpha: 0.2),
                      borderRadius:
                          BorderRadius.circular(AppTheme.radiusControl),
                      border: Border.all(color: white.withValues(alpha: 0.28)),
                    ),
                    child: const Row(
                      children: [
                        Icon(Icons.search_rounded, size: 22, color: white),
                        SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Tìm mã hàng, số máy',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: white, fontSize: 15.5),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                FadeSlideIn(
                  order: 1,
                  child: _TodayCard(
                    summary: summary,
                    onOpenChecks: onOpenChecks,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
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

/// Số máy khớp, lệch, chưa rõ trong ngày. Bấm để mở đúng danh sách.
class _TodayCard extends StatelessWidget {
  final ShiftSummary summary;
  final ValueChanged<AiSessionVerdict> onOpenChecks;

  const _TodayCard({required this.summary, required this.onOpenChecks});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final parts = [
      (
        AiSessionVerdict.matched,
        summary.matched,
        'Khớp',
        Icons.check_rounded,
        AppTone.ok(isDark),
      ),
      (
        AiSessionVerdict.mismatch,
        summary.mismatch,
        'Có lệch',
        Icons.close_rounded,
        AppTone.bad(isDark),
      ),
      (
        AiSessionVerdict.unclear,
        summary.unclear,
        'Chưa rõ',
        Icons.priority_high_rounded,
        AppTone.warn(isDark),
      ),
    ];

    return AppSurface(
      filled: true,
      borderRadius: 26,
      padding: const EdgeInsets.fromLTRB(16, 13, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Đã kiểm hôm nay', style: theme.textTheme.titleSmall),
          const SizedBox(height: 10),
          Row(
            children: [
              for (final (i, (verdict, count, label, icon, tone))
                  in parts.indexed) ...[
                if (i > 0) const SizedBox(width: 8),
                Expanded(
                  child: Semantics(
                    button: true,
                    child: AppPressable(
                      onTap: () => onOpenChecks(verdict),
                      child: Container(
                        padding: const EdgeInsets.fromLTRB(11, 10, 9, 9),
                        decoration: BoxDecoration(
                          color: tone.bg,
                          borderRadius: BorderRadius.circular(17),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    alignment: Alignment.centerLeft,
                                    child: CountUpText(
                                      count,
                                      style: TextStyle(
                                        color: tone.fg,
                                        fontSize: 28,
                                        height: 1.1,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: -0.8,
                                      ),
                                    ),
                                  ),
                                ),
                                Container(
                                  width: 26,
                                  height: 26,
                                  decoration: BoxDecoration(
                                    color: tone.fg,
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(icon, size: 17, color: tone.bg),
                                ),
                              ],
                            ),
                            const SizedBox(height: 3),
                            Text(
                              label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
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
                  ),
                ),
              ],
            ],
          ),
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
          padding: const EdgeInsets.fromLTRB(20, 16, 16, 16),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFFFFE53D), Color(0xFFFFC400)],
            ),
            borderRadius: BorderRadius.circular(26),
            boxShadow: const [
              BoxShadow(
                color: Color(0x47FFC400),
                blurRadius: 24,
                offset: Offset(0, 10),
              ),
            ],
          ),
          child: const Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Kiểm máy\nbằng ảnh',
                      style: TextStyle(
                        fontSize: 24,
                        height: 1.12,
                        letterSpacing: -0.7,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.ink,
                      ),
                    ),
                    SizedBox(height: 7),
                    Text(
                      'Chụp Đơn và màn hình, AI tự so',
                      style: TextStyle(
                        fontSize: 13.5,
                        height: 1.3,
                        color: AppTheme.ink,
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(width: 12),
              ScanIllustration(size: 96),
            ],
          ),
        ),
      ),
    );
  }
}

class _LookupTile extends StatelessWidget {
  final AppSection section;
  final IconData icon;
  final String label;
  final String detail;
  final VoidCallback onTap;

  const _LookupTile({
    required this.section,
    required this.icon,
    required this.label,
    required this.detail,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final style = SectionStyle.forSection(section, false);
    return Expanded(
      child: Semantics(
        button: true,
        child: AppPressable(
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(
              gradient: style.gradient,
              borderRadius: BorderRadius.circular(AppTheme.radiusCard),
              boxShadow: [
                BoxShadow(
                  color: style.fill.withAlpha(66),
                  blurRadius: 20,
                  offset: const Offset(0, 9),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Icon(icon, size: 26, color: Colors.white),
                    const Icon(
                      Icons.arrow_outward_rounded,
                      size: 19,
                      color: Colors.white,
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                Text(
                  label,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16.5,
                    height: 1.2,
                    letterSpacing: -0.3,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  detail,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white, fontSize: 13),
                ),
              ],
            ),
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
          padding: const EdgeInsets.fromLTRB(14, 13, 14, 13),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              VividIcon(
                icon: formula.icon,
                style: SectionStyle.of(context),
                size: 38,
              ),
              const SizedBox(height: 12),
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
            color: selected
                ? SectionStyle.of(context).fill
                : AppTheme.fillOf(isDark),
            borderRadius: BorderRadius.circular(AppTheme.radiusControl),
            border: Border.all(
              color: selected
                  ? SectionStyle.of(context).fill
                  : AppTheme.lineOf(isDark),
            ),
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
                color: SectionStyle.of(context).tint,
              ),
          ],
        ),
      ),
    );
  }
}
