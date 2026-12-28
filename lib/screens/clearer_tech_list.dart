part of 'clearer_tech_screen.dart';

const double _tensionWidth = 74;
const double _speedWidth = 62;

/// Dải tab gạch chân như thanh sheet của Excel.
class _SheetTabs extends StatefulWidget {
  final List<String> names;

  /// Số công nghệ mỗi tab, hoặc số kết quả khi đang tìm.
  final List<int> counts;
  final int selected;

  /// Ít chỗ thì xếp một hàng cuộn ngang thay vì lưới ba cột.
  final bool singleRow;
  final ValueChanged<int> onSelect;

  const _SheetTabs({
    required this.names,
    required this.counts,
    required this.selected,
    required this.singleRow,
    required this.onSelect,
  });

  @override
  State<_SheetTabs> createState() => _SheetTabsState();
}

class _SheetTabsState extends State<_SheetTabs> {
  static const int _columns = 3;
  static const double _gap = 6;

  final GlobalKey _selectedKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _revealSelected();
  }

  @override
  void didUpdateWidget(covariant _SheetTabs oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selected != widget.selected ||
        oldWidget.singleRow != widget.singleRow) {
      _revealSelected();
    }
  }

  void _revealSelected() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final target = _selectedKey.currentContext;
      if (!mounted || !widget.singleRow || target == null) return;
      Scrollable.ensureVisible(
        target,
        alignment: 0.5,
        duration: const Duration(milliseconds: 200),
      );
    });
  }

  Widget _tile(int i) {
    return _SheetTile(
      key: ValueKey('tech_sheet_$i'),
      name: widget.names[i],
      count: widget.counts[i],
      selected: i == widget.selected,
      onTap: () {
        HapticFeedback.selectionClick();
        widget.onSelect(i);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final total = widget.names.length;
    if (widget.singleRow) {
      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
        child: Row(
          children: [
            for (var i = 0; i < total; i++) ...[
              if (i > 0) const SizedBox(width: _gap),
              SizedBox(
                key: i == widget.selected ? _selectedKey : null,
                width: 112,
                child: _tile(i),
              ),
            ],
          ],
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
      child: Column(
        children: [
          for (var start = 0; start < total; start += _columns) ...[
            if (start > 0) const SizedBox(height: _gap),
            Row(
              children: [
                for (var i = start; i < start + _columns; i++) ...[
                  if (i > start) const SizedBox(width: _gap),
                  Expanded(child: i < total ? _tile(i) : const SizedBox()),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// Một tab của file Excel: tên riêng in đậm, hãng máy và số lượng ở dưới.
class _SheetTile extends StatelessWidget {
  final String name;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  const _SheetTile({
    super.key,
    required this.name,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = selected ? Colors.white : AppTheme.mutedOf(isDark);
    final space = name.indexOf(' ');
    final brand = space < 0 ? '' : name.substring(0, space);
    final title = space < 0 ? name : name.substring(space + 1);
    // Đang tìm mà tab này không có kết quả thì làm mờ đi.
    final dimmed = count == 0 && !selected;
    final radius = BorderRadius.circular(12);

    return Semantics(
      button: true,
      selected: selected,
      label: '$name, $count công nghệ',
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        color:
            selected ? SectionStyle.of(context).fill : AppTheme.fillOf(isDark),
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(
            color: selected
                ? SectionStyle.of(context).fill
                : AppTheme.lineOf(isDark),
          ),
        ),
        child: InkWell(
          borderRadius: radius,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    title,
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: 15,
                      height: 1.25,
                      fontWeight: FontWeight.w700,
                      color: selected
                          ? Colors.white
                          : dimmed
                              ? muted
                              : AppTheme.inkOf(isDark),
                    ),
                  ),
                ),
                const SizedBox(height: 1),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        brand,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12, color: muted),
                      ),
                    ),
                    Text(
                      '$count',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: dimmed ? FontWeight.w400 : FontWeight.w700,
                        color: muted,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TechTableHeader extends StatelessWidget {
  const _TechTableHeader();

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.bodySmall;
    return Padding(
      padding: const EdgeInsets.fromLTRB(34, 8, 34, 0),
      child: Row(
        children: [
          Expanded(child: Text('Mã hàng', style: style)),
          SizedBox(
            width: _tensionWidth,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: Text('Sức căng', style: style),
            ),
          ),
          SizedBox(
            width: _speedWidth,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: Text('Tốc độ', style: style),
            ),
          ),
        ],
      ),
    );
  }
}

class _MonthHeader extends StatelessWidget {
  final int month;

  const _MonthHeader({required this.month});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.fromLTRB(2, 10, 0, 9),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        decoration: BoxDecoration(
          color: SectionStyle.of(context).tint.withAlpha(isDark ? 40 : 24),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          'Tháng $month',
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w700,
            color: SectionStyle.of(context).tint,
          ),
        ),
      ),
    );
  }
}

class _TechRow extends StatelessWidget {
  final ClearerTech tech;
  final int sheetMonth;

  /// Trong cùng tab đã có dòng mới hơn cho mã này.
  final bool isOutdated;
  final VoidCallback onTap;

  const _TechRow({
    required this.tech,
    required this.sheetMonth,
    required this.isOutdated,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final small = theme.textTheme.bodySmall;
    final date = tech.dateNote;
    final month = tech.month;
    final meta = [
      if (tech.count.isNotEmpty) 'Chỉ số ${tech.count}',
      if (month != null && month != sheetMonth) 'ghi tháng $month',
      if (date != null) date,
      if (tech.customer.isNotEmpty) tech.customer.replaceAll('\n', ' '),
    ].join(', ');

    Widget number(
      String text,
      double width,
      FontWeight weight, [
      Color? color,
    ]) =>
        SizedBox(
          width: width,
          child: Padding(
            padding: const EdgeInsets.only(left: 6),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: Text(
                text.isEmpty ? '—' : text.split('\n').first,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: weight,
                  color: color,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ),
        );

    return InkWell(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.fromLTRB(14, 11, 14, 11),
        decoration: BoxDecoration(
          color: AppTheme.fillOf(isDark),
          borderRadius: BorderRadius.circular(18),
          border: AppTheme.hairline(isDark),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tech.code,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text.rich(
                    TextSpan(
                      children: [
                        if (isOutdated)
                          TextSpan(
                            text: 'Bản cũ  ',
                            style: TextStyle(
                              color: AppTone.warn(isDark).fg,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        TextSpan(text: meta),
                      ],
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: small,
                  ),
                  if (tech.listNote.isNotEmpty)
                    Text(
                      'Ghi chú: ${tech.listNote}',
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: small?.copyWith(color: AppTone.warn(isDark).fg),
                    ),
                ],
              ),
            ),
            number(tech.tension, _tensionWidth, FontWeight.w500),
            number(
              tech.speed,
              _speedWidth,
              FontWeight.w800,
              SectionStyle.of(context).tint,
            ),
          ],
        ),
      ),
    );
  }
}

class _OptionSheet<T extends Object> extends StatelessWidget {
  final String title;
  final List<(T value, String label, int count)> options;
  final T? selected;

  const _OptionSheet({
    required this.title,
    required this.options,
    required this.selected,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    Widget tile(String label, T? value, {int? count}) => ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 20),
          title: Text(label, style: theme.textTheme.titleSmall),
          trailing: value == selected
              ? Icon(Icons.check_rounded, color: SectionStyle.of(context).tint)
              : (count == null
                  ? null
                  : Text('$count', style: theme.textTheme.bodySmall)),
          onTap: () => Navigator.pop(context, (value,)),
        );

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.8,
      ),
      child: AppSheetFrame(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.symmetric(vertical: 16),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 6),
              child: Text(title, style: theme.textTheme.titleLarge),
            ),
            tile('Tất cả', null),
            for (final (value, label, count) in options)
              tile(label, value, count: count),
          ],
        ),
      ),
    );
  }
}
