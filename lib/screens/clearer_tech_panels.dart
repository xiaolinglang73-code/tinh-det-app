part of 'clearer_tech_screen.dart';

/// Xếp các khung thành hai cột theo đúng thứ tự trên máy, khung sau vào cột đang
/// ngắn hơn nên không để lại khoảng trống lớn.
class _PanelColumns extends StatelessWidget {
  final List<MachinePanel> panels;
  final Map<(String, String), bool> marks;
  final ValueChanged<(String, String)> onTapRow;

  const _PanelColumns({
    required this.panels,
    required this.marks,
    required this.onTapRow,
  });

  static const double _gap = 8;

  @override
  Widget build(BuildContext context) {
    final isLargeText = MediaQuery.textScalerOf(context).scale(10) > 12.5;
    Widget card(MachinePanel panel) => Padding(
          padding: const EdgeInsets.only(bottom: _gap),
          child: _MachinePanelCard(
            panel: panel,
            marks: marks,
            onTapRow: onTapRow,
          ),
        );
    if (isLargeText) {
      return Column(children: [for (final p in panels) card(p)]);
    }

    final sections = <Widget>[];
    var left = <Widget>[];
    var right = <Widget>[];
    var leftWeight = 0.0;
    var rightWeight = 0.0;
    void closeColumns() {
      if (left.isEmpty) return;
      sections.add(
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: Column(children: left)),
            const SizedBox(width: _gap),
            Expanded(child: Column(children: right)),
          ],
        ),
      );
      left = [];
      right = [];
      leftWeight = rightWeight = 0;
    }

    for (final panel in panels) {
      if (panel.isLong) {
        closeColumns();
        sections.add(card(panel));
      } else if (leftWeight <= rightWeight) {
        left.add(card(panel));
        leftWeight += panel.weight;
      } else {
        right.add(card(panel));
        rightWeight += panel.weight;
      }
    }
    closeColumns();
    return Column(children: sections);
  }
}

/// Khung thông số có thanh tiêu đề như trên máy; chạm từng dòng để đánh dấu.
class _MachinePanelCard extends StatelessWidget {
  final MachinePanel panel;
  final Map<(String, String), bool> marks;
  final ValueChanged<(String, String)> onTapRow;

  const _MachinePanelCard({
    required this.panel,
    required this.marks,
    required this.onTapRow,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final line = AppTheme.lineOf(isDark);
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppTheme.fillOf(isDark),
        borderRadius: BorderRadius.circular(AppTheme.radiusControl),
        border: Border.all(color: line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            decoration: BoxDecoration(
              color: AppTheme.bandOf(isDark),
              border: Border(bottom: BorderSide(color: line)),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
            child: Text(
              panel.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.w700,
                color: AppTheme.inkOf(isDark),
              ),
            ),
          ),
          if (panel.rows.isEmpty)
            Padding(
              padding: const EdgeInsets.all(10),
              child: Text(
                'Excel để trống',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall,
              ),
            ),
          for (final row in panel.rows)
            _MachineRowTile(
              row: row,
              mark: marks[(panel.title, row.label)],
              onTap:
                  row.isInfo ? null : () => onTapRow((panel.title, row.label)),
            ),
        ],
      ),
    );
  }
}

class _MachineRowTile extends StatelessWidget {
  final MachineRow row;

  /// `true` đã khớp với máy, `false` lệch, `null` chưa so.
  final bool? mark;
  final VoidCallback? onTap;

  const _MachineRowTile({
    required this.row,
    required this.mark,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final tone = switch (mark) {
      true => AppTone.ok(isDark),
      false => AppTone.bad(isDark),
      null => null,
    };
    final muted = AppTheme.mutedOf(isDark);
    final isQuiet = row.isUnset || row.isInfo;
    final valueStyle = TextStyle(
      fontSize: 14.5,
      height: 1.3,
      fontWeight: isQuiet ? FontWeight.w400 : FontWeight.w700,
      letterSpacing: -0.2,
      color: tone?.fg ?? (isQuiet ? muted : AppTheme.inkOf(isDark)),
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    // Nhãn dài như "PF Number of periods" cần nhiều chỗ hơn các cột số.
    final isTwoColumn = row.cells.length == 2 && !row.isLong;

    Widget value(String text) => FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerRight,
          child: Text(text, style: valueStyle),
        );

    return Semantics(
      button: onTap != null,
      value: switch (mark) {
        true => 'đã khớp',
        false => 'lệch',
        null => onTap == null ? '' : 'chưa so',
      },
      child: InkWell(
        onTap: onTap,
        child: AnimatedContainer(
          duration: Motion.of(context, Motion.quick),
          constraints: const BoxConstraints(minHeight: 32),
          color: tone?.bg ?? AppTheme.fillOf(isDark),
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    flex: isTwoColumn ? 9 : 5,
                    child: Row(
                      children: [
                        Flexible(
                          child: Text(
                            row.label,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: tone?.fg ??
                                  (isQuiet ? muted : AppTheme.inkOf(isDark)),
                            ),
                          ),
                        ),
                        if (mark != null)
                          PopOnChange(
                            trigger: mark,
                            from: 0.2,
                            child: Icon(
                              mark! ? Icons.check_rounded : Icons.close_rounded,
                              size: 15,
                              color: tone!.fg,
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (isTwoColumn) ...[
                    Expanded(flex: 9, child: value(row.cells[0])),
                    const SizedBox(width: 5),
                    Expanded(flex: 10, child: value(row.cells[1])),
                  ] else if (!row.isLong) ...[
                    const SizedBox(width: 6),
                    Flexible(
                      flex: 4,
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: value(row.text),
                      ),
                    ),
                  ],
                ],
              ),
              if (row.isLong) Text(row.cells.join('\n'), style: valueStyle),
            ],
          ),
        ),
      ),
    );
  }
}

/// Thanh dưới cùng: đã so được bao nhiêu dòng, dòng nào lệch.
class _CompareBar extends StatelessWidget {
  final int total;
  final Map<(String, String), bool> marks;
  final VoidCallback onReset;

  const _CompareBar({
    required this.total,
    required this.marks,
    required this.onReset,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final wrong = [
      for (final e in marks.entries)
        if (!e.value) e.key.$2,
    ];
    final done = marks.length;
    final (Color fg, String title, String detail) = switch (done) {
      0 => (
          AppTheme.inkOf(isDark),
          'So với máy',
          'Chạm dòng: 1 lần là khớp, 2 lần là lệch',
        ),
      _ when wrong.isNotEmpty => (
          AppTone.bad(isDark).fg,
          '${wrong.length} dòng lệch, đã so $done/$total',
          wrong.join(', '),
        ),
      _ when done == total => (
          AppTone.ok(isDark).fg,
          'Khớp hết $total dòng',
          'Máy cài đúng công nghệ này',
        ),
      _ => (
          AppTone.ok(isDark).fg,
          'Đã khớp $done/$total dòng',
          'Còn ${total - done} dòng chưa so',
        ),
    };
    return DecoratedBox(
      decoration: BoxDecoration(
        color: isDark ? AppTheme.night : AppTheme.paper,
        border: Border(top: BorderSide(color: AppTheme.lineOf(isDark))),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: total == 0 ? 0 : done / total),
              duration: Motion.of(context, Motion.enter),
              curve: Motion.curve,
              builder: (_, v, __) => LinearProgressIndicator(
                value: v,
                minHeight: 4,
                color: fg,
                backgroundColor: AppTheme.fillOf(isDark),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 9, 10, 9),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        PopOnChange(
                          // Chỉ bật khi đổi trạng thái, không phải mỗi dòng.
                          trigger: (done == total, wrong.length),
                          alignment: Alignment.centerLeft,
                          child: Text(
                            title,
                            style: theme.textTheme.titleSmall?.copyWith(
                              color: fg,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        Text(
                          detail,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  if (done > 0)
                    TextButton(
                      onPressed: onReset,
                      child: const Text('So lại'),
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
