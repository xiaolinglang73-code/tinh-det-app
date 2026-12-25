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

  static TextStyle _small(Color color) => TextStyle(
        color: color,
        fontSize: 13.5,
        height: 1.35,
        fontFeatures: const [FontFeature.tabularFigures()],
      );

  @override
  Widget build(BuildContext context) {
    final data = this.data;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: OnVivid(
        child: Stack(
          children: [
            const Positioned.fill(
              child: ClipRRect(
                borderRadius: kVividHeaderRadius,
                child: WeaveBackdrop(),
              ),
            ),
            SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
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
                            style: Theme.of(context)
                                .textTheme
                                .headlineSmall
                                ?.copyWith(color: Colors.white),
                          ),
                        ),
                        const SizedBox(width: 10),
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 170),
                          child: FilledButton(
                            key: const ValueKey('change_formula_button'),
                            onPressed: onChangeFormula,
                            style: FilledButton.styleFrom(
                              minimumSize: const Size(0, 44),
                              backgroundColor:
                                  Colors.white.withValues(alpha: 0.2),
                              foregroundColor: Colors.white,
                            ),
                            child: const Text(
                              'Đổi công thức',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (data != null) ...[
                      const SizedBox(height: 10),
                      _buildResult(data),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildResult(_FormulaHeroData data) {
    const white = Colors.white;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: PopOnChange(
                  trigger: data.value,
                  from: 0.9,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    data.value ?? '--',
                    key: const ValueKey('formula_result'),
                    style: const TextStyle(
                      color: white,
                      fontSize: 64,
                      height: 1.1,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -2.6,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ),
            ),
            if (data.second case (final label, final value)?)
              Padding(
                padding: const EdgeInsets.only(left: 12, bottom: 9),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(label, style: _small(white)),
                    Text(
                      value,
                      style: const TextStyle(
                        color: white,
                        fontSize: 27,
                        height: 1.15,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.8,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
        if (data.showGauge) _DeviationGauge(data.gaugePercent, white),
        if (data.note.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(data.note, style: _small(white)),
        ],
      ],
    );
  }
}

/// Thang -5% .. +5%: vạch giữa là chuẩn, chấm vàng là mẫu đang tính.
class _DeviationGauge extends StatelessWidget {
  final double? percent;
  final Color color;

  const _DeviationGauge(this.percent, this.color);

  @override
  Widget build(BuildContext context) {
    final position = ((percent ?? 0) / 5).clamp(-1.0, 1.0);
    final label = _FormulaHero._small(color);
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
                  color: color.withValues(alpha: 0.3),
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
              Container(width: 2, height: 20, color: color),
              if (percent != null)
                AnimatedAlign(
                  duration:
                      Motion.of(context, const Duration(milliseconds: 420)),
                  curve: Curves.easeOutBack,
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
        Row(
          children: [
            Expanded(child: Text('Nhẹ hơn 5%', style: label)),
            Text('Chuẩn', style: label),
            Expanded(
              child:
                  Text('Nặng hơn 5%', textAlign: TextAlign.end, style: label),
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
                side: BorderSide(color: AppTheme.lineOf(isDark)),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppTheme.radiusControl),
                ),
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
                leading: Icon(f.icon, color: SectionStyle.of(context).tint),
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
                        color: SectionStyle.of(context).tint,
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
