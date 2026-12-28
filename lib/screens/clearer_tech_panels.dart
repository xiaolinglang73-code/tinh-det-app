part of 'clearer_tech_screen.dart';

/// Xếp các khung theo từng cặp trái - phải, đúng thứ tự trên máy. Hai khung một
/// cặp cao bằng nhau nên mắt dò ngang không bị lệch hàng.
class _PanelPairs extends StatelessWidget {
  final List<MachinePanel> panels;

  const _PanelPairs({required this.panels});

  static const double _gap = 8;

  @override
  Widget build(BuildContext context) {
    final isLargeText = MediaQuery.textScalerOf(context).scale(10) > 12.5;
    Widget card(MachinePanel panel) => _MachinePanelCard(panel: panel);

    final sections = <Widget>[];
    MachinePanel? left;
    for (final panel in panels) {
      if (isLargeText || panel.isLong) {
        if (left != null) sections.add(card(left));
        left = null;
        sections.add(card(panel));
      } else if (left == null) {
        left = panel;
      } else {
        sections.add(
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: card(left)),
                const SizedBox(width: _gap),
                Expanded(child: card(panel)),
              ],
            ),
          ),
        );
        left = null;
      }
    }
    if (left != null) sections.add(card(left));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, section) in sections.indexed) ...[
          if (i > 0) const SizedBox(height: _gap),
          section,
        ],
      ],
    );
  }
}

/// Khung thông số có thanh tiêu đề như trên máy.
class _MachinePanelCard extends StatelessWidget {
  final MachinePanel panel;

  /// Hàng thấp và chữ nhỏ hơn, dùng khi xem ngang.
  final bool isDense;

  const _MachinePanelCard({
    required this.panel,
    this.isDense = false,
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
            padding: EdgeInsets.symmetric(
              horizontal: isDense ? 7 : 9,
              vertical: isDense ? 3 : 6,
            ),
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
            _MachineRowTile(row: row, isDense: isDense),
        ],
      ),
    );
  }
}

class _MachineRowTile extends StatelessWidget {
  final MachineRow row;
  final bool isDense;

  const _MachineRowTile({required this.row, required this.isDense});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final muted = AppTheme.mutedOf(isDark);
    final isQuiet = row.isUnset || row.isInfo;
    final valueStyle = TextStyle(
      fontSize: isDense ? 13 : 14.5,
      height: isDense ? 1.2 : 1.3,
      fontWeight: isQuiet ? FontWeight.w400 : FontWeight.w700,
      letterSpacing: -0.2,
      color: isQuiet ? muted : AppTheme.inkOf(isDark),
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    // Nhãn dài như "PF Number of periods" cần nhiều chỗ hơn các cột số.
    final isTwoColumn = row.cells.length == 2 && !row.isLong;

    Widget value(String text) => FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerRight,
          child: Text(text, style: valueStyle),
        );

    return Container(
      constraints: BoxConstraints(minHeight: isDense ? 23 : 32),
      padding: EdgeInsets.symmetric(
        horizontal: isDense ? 7 : 9,
        vertical: isDense ? 2 : 4,
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                flex: isTwoColumn ? 9 : 5,
                child: Text(
                  row.label,
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontSize: isDense ? 12 : null,
                    height: isDense ? 1.15 : null,
                    color: isQuiet ? muted : AppTheme.inkOf(isDark),
                  ),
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
    );
  }
}
