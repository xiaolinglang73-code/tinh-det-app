part of '../formula_screen.dart';

/// Nội dung khối kết quả cố định trên đầu tab Tính.
class _FormulaHeroData {
  /// Kết quả chính, `null` khi chưa đủ số liệu.
  final String? value;

  /// Dòng nhỏ dưới kết quả, hoặc gợi ý cần nhập gì khi chưa có kết quả.
  final String note;

  /// Kết quả thứ hai (chỉ công thức sợi lõi có).
  final (String label, String value)? second;

  /// % chênh lệch để vẽ thang nhẹ / nặng.
  final double? gaugePercent;
  final bool showGauge;

  const _FormulaHeroData({
    this.value,
    this.note = '',
    this.second,
    this.gaugePercent,
    this.showGauge = false,
  });
}

class _FormulaHero extends StatelessWidget {
  final FormulaDefinition formula;

  /// `null` với các bảng tra: chỉ hiện tên và nút đổi công thức.
  final _FormulaHeroData? data;
  final VoidCallback onChangeFormula;

  const _FormulaHero({
    required this.formula,
    required this.data,
    required this.onChangeFormula,
  });

  static const _small = TextStyle(
    color: Colors.white,
    fontSize: 13.5,
    height: 1.35,
    fontFeatures: [FontFeature.tabularFigures()],
  );

  @override
  Widget build(BuildContext context) {
    final data = this.data;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: ColoredBox(
        color: AppTheme.spec.primary,
        child: SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        formula.shortTitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 19,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.3,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    TextButton(
                      key: const ValueKey('change_formula_button'),
                      onPressed: onChangeFormula,
                      style: TextButton.styleFrom(
                        minimumSize: const Size(0, 44),
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        backgroundColor: AppTheme.ink.withValues(alpha: 0.38),
                        foregroundColor: Colors.white,
                        shape: const StadiumBorder(),
                      ),
                      child: const Text(
                        'Đổi công thức',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
                if (data != null) ...[
                  const SizedBox(height: 4),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            data.value ?? '--',
                            key: const ValueKey('formula_result'),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 58,
                              height: 1.1,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -2,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        ),
                      ),
                      if (data.second case (final label, final value)?)
                        Padding(
                          padding: const EdgeInsets.only(left: 12, bottom: 7),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(label, style: _small),
                              Text(
                                value,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 27,
                                  height: 1.15,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.8,
                                  fontFeatures: [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                  if (data.showGauge) _DeviationGauge(data.gaugePercent),
                  if (data.note.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(data.note, style: _small),
                  ],
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Thang -5% .. +5%: vạch trắng là chuẩn, chấm vàng là mẫu đang tính.
class _DeviationGauge extends StatelessWidget {
  final double? percent;

  const _DeviationGauge(this.percent);

  @override
  Widget build(BuildContext context) {
    final position = ((percent ?? 0) / 5).clamp(-1.0, 1.0);
    return Column(
      children: [
        SizedBox(
          height: 30,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Container(
                height: 6,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.3),
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
              Container(width: 2, height: 20, color: Colors.white),
              if (percent != null)
                AnimatedAlign(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutCubic,
                  alignment: Alignment(position, 0),
                  child: Container(
                    width: 20,
                    height: 20,
                    decoration: const BoxDecoration(
                      color: AppTheme.thread,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
            ],
          ),
        ),
        const Row(
          children: [
            Expanded(child: Text('Nhẹ hơn 5%', style: _FormulaHero._small)),
            Text('Chuẩn', style: _FormulaHero._small),
            Expanded(
              child: Text(
                'Nặng hơn 5%',
                textAlign: TextAlign.end,
                style: _FormulaHero._small,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// Phần chi tiết dưới ô nhập: nút lưu, sao chép, số phụ và phép tính đầy đủ.
class _FormulaDetails extends StatelessWidget {
  final List<(String label, String value)> stats;
  final List<String> lines;
  final VoidCallback onCopy;
  final VoidCallback onSave;

  const _FormulaDetails({
    this.stats = const [],
    this.lines = const [],
    required this.onCopy,
    required this.onSave,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: FilledButton(
                onPressed: onSave,
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 52),
                  backgroundColor: AppTheme.inkOf(isDark),
                  foregroundColor: isDark ? AppTheme.night : AppTheme.paper,
                  shape: const StadiumBorder(),
                  textStyle: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                child: const Text('Lưu vào lịch sử'),
              ),
            ),
            const SizedBox(width: 8),
            IconButton(
              tooltip: 'Sao chép kết quả',
              onPressed: onCopy,
              style: IconButton.styleFrom(
                fixedSize: const Size.square(52),
                backgroundColor: AppTheme.fillOf(isDark),
                foregroundColor: AppTheme.inkOf(isDark),
              ),
              icon: const Icon(Icons.copy_rounded, size: 21),
            ),
          ],
        ),
        if (stats.isNotEmpty) const SizedBox(height: 10),
        for (final (label, value) in stats)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 9),
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(color: AppTheme.lineOf(isDark)),
              ),
            ),
            child: Row(
              children: [
                Expanded(child: Text(label, style: theme.textTheme.bodySmall)),
                const SizedBox(width: 10),
                Text(
                  value,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
        for (final line in lines) ...[
          const SizedBox(height: 10),
          Text(line, style: theme.textTheme.bodySmall),
        ],
      ],
    );
  }
}

class _FormulaPickerSheet extends StatelessWidget {
  final String selectedId;

  const _FormulaPickerSheet({required this.selectedId});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.88,
      ),
      child: AppSheetFrame(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.symmetric(vertical: 14),
          children: [
            for (final f in FormulaDefinition.catalog)
              ListTile(
                key: ValueKey('formula_option_${f.id}'),
                contentPadding: const EdgeInsets.symmetric(horizontal: 20),
                leading: Icon(f.icon, color: AppTheme.primaryOf(isDark)),
                title: Text(f.name, style: theme.textTheme.titleSmall),
                subtitle: Text(
                  f.shortFormula,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall,
                ),
                trailing: f.id == selectedId
                    ? Icon(
                        Icons.check_rounded,
                        color: AppTheme.primaryOf(isDark),
                      )
                    : null,
                onTap: () => Navigator.pop(context, f.id),
              ),
          ],
        ),
      ),
    );
  }
}
