part of 'speed_table_screen.dart';

/// Dòng tiêu đề cố định của bảng: Máy, Mã hàng, Tốc độ.
class _SpeedTableHeader extends StatelessWidget {
  const _SpeedTableHeader();

  static const double machineWidth = 58;
  static const double speedWidth = 76;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final style = theme.textTheme.bodySmall?.copyWith(
      fontWeight: FontWeight.w600,
    );
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: AppTheme.lineOf(isDark))),
      ),
      child: Row(
        children: [
          SizedBox(width: machineWidth, child: Text('Máy', style: style)),
          Expanded(child: Text('Mã hàng', style: style)),
          SizedBox(
            width: speedWidth,
            child: Text('Tốc độ', textAlign: TextAlign.end, style: style),
          ),
        ],
      ),
    );
  }
}

class _SpeedTableRow extends StatelessWidget {
  final SpeedEntry entry;
  final bool showSheetTag;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  const _SpeedTableRow({
    required this.entry,
    required this.showSheetTag,
    required this.onTap,
    required this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    const tabular = [FontFeature.tabularFigures()];
    final fiber = [entry.fiberType, entry.yarnCount]
        .where((e) => e.isNotEmpty)
        .join(' ');
    final meta = [
      if (entry.dateLabel.isNotEmpty) entry.dateLabel,
      if (fiber.isNotEmpty) fiber,
      if (entry.tension.isNotEmpty) 'SC ${entry.tension}',
      if (entry.group.isNotEmpty) 'cọc ${entry.group}',
      if (entry.acceleration.isNotEmpty) 'TT ${entry.acceleration}',
      if (showSheetTag && entry.sheetName.isNotEmpty) entry.sheetName,
    ].join(', ');

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      onLongPress: onLongPress,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: AppTheme.lineOf(isDark))),
        ),
        child: Row(
          children: [
            SizedBox(
              width: _SpeedTableHeader.machineWidth,
              child: Padding(
                padding: const EdgeInsets.only(right: 6),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    entry.machine.isEmpty ? '—' : entry.machine.trim(),
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      fontFeatures: tabular,
                      color: AppTheme.primaryOf(isDark),
                    ),
                  ),
                ),
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    entry.productCode.isNotEmpty
                        ? entry.productCode
                        : '(Chưa có mã hàng)',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (meta.isNotEmpty)
                    Text(
                      meta,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall,
                    ),
                ],
              ),
            ),
            SizedBox(
              width: _SpeedTableHeader.speedWidth,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    entry.speed.isNotEmpty ? entry.speed : '—',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 21,
                      height: 1.2,
                      fontWeight: FontWeight.w800,
                      fontFeatures: tabular,
                      color: AppTheme.inkOf(isDark),
                    ),
                  ),
                  if (entry.minSpeed.isNotEmpty)
                    Text(
                      'Min ${entry.minSpeed}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall,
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

/// Viên thuốc trên thanh lọc: bấm để chọn hoặc bật/tắt.
class _FilterDropdownPill extends StatelessWidget {
  final String label;
  final bool active;
  final IconData icon;
  final bool showArrow;
  final VoidCallback onTap;

  const _FilterDropdownPill({
    super.key,
    required this.label,
    required this.active,
    required this.icon,
    this.showArrow = true,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final fg = active ? Colors.white : AppTheme.inkOf(isDark);
    return Semantics(
      button: true,
      selected: active,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          decoration: BoxDecoration(
            color: active ? AppTheme.spec.primary : AppTheme.fillOf(isDark),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 16, color: fg),
              const SizedBox(width: 5),
              Text(
                label,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: fg,
                ),
              ),
              if (showArrow)
                Icon(Icons.keyboard_arrow_down_rounded, size: 17, color: fg),
            ],
          ),
        ),
      ),
    );
  }
}

class _PickerPillButton extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _PickerPillButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
        decoration: BoxDecoration(
          gradient: selected ? AppTheme.speedGradient : null,
          color: selected
              ? null
              : (isDark ? const Color(0xFF171A2C) : const Color(0xFFF2F2F5)),
          borderRadius: BorderRadius.circular(14),
          border: selected
              ? null
              : Border.all(
                  color: isDark
                      ? const Color(0xFF2C3049)
                      : const Color(0xFFDFE0E8),
                ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected
                ? Colors.white
                : (isDark ? Colors.white : const Color(0xFF0E1230)),
          ),
        ),
      ),
    );
  }
}

/// Dạng thẻ gọn nhẹ dùng khi người dùng chọn chế độ Thẻ thay vì Bảng Excel.
class _SpeedEntryCard extends StatelessWidget {
  final SpeedEntry entry;
  final bool showSheetTag;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  const _SpeedEntryCard({
    required this.entry,
    required this.showSheetTag,
    required this.onTap,
    required this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final accent = AppTheme.primaryOf(isDark);

    final machineDisplay = [
      if (entry.formattedMachine.isNotEmpty) entry.formattedMachine,
      if (entry.group.isNotEmpty) entry.group,
    ].join(' • ');

    final metaLine = [
      if (entry.fiberType.isNotEmpty) entry.fiberType,
      if (entry.yarnCount.isNotEmpty) 'CS ${entry.yarnCount}',
      if (entry.tension.isNotEmpty) 'SC ${entry.tension}',
      if (entry.acceleration.isNotEmpty) 'TT ${entry.acceleration}',
      if (entry.minSpeed.isNotEmpty) 'Min ${entry.minSpeed}',
      if (entry.dateLabel.isNotEmpty) entry.dateLabel,
      if (showSheetTag && entry.sheetName.isNotEmpty) entry.sheetName,
    ].join('  •  ');

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      onLongPress: onLongPress,
      child: Container(
        padding: const EdgeInsets.all(11),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF171A2C) : Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isDark ? const Color(0xFF2C3049) : const Color(0xFFDFE0E8),
            width: 0.9,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 60,
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
              decoration: BoxDecoration(
                color: accent.withAlpha(isDark ? 36 : 20),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    entry.speed.isNotEmpty ? entry.speed : '—',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w700,
                      fontFeatures: const [FontFeature.tabularFigures()],
                      color: accent,
                    ),
                  ),
                  Text(
                    'Tốc độ',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: accent.withAlpha(200),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          entry.productCode.isNotEmpty
                              ? entry.productCode
                              : '(Chưa có mã hàng)',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                            height: 1.22,
                          ),
                        ),
                      ),
                      if (machineDisplay.isNotEmpty) ...[
                        const SizedBox(width: 6),
                        Text(
                          machineDisplay,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: isDark
                                ? const Color(0xFFF3F4FB)
                                : const Color(0xFF565B74),
                          ),
                        ),
                      ],
                    ],
                  ),
                  if (metaLine.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      metaLine,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        color: isDark
                            ? const Color(0xFF8A90AB)
                            : const Color(0xFF565B74),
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
