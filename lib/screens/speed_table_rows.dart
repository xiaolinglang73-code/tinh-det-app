part of 'speed_table_screen.dart';

class _ExcelColumnLinesPainter extends CustomPainter {
  final Color color;
  final double strokeWidth;

  const _ExcelColumnLinesPainter({
    required this.color,
    this.strokeWidth = 0.7,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = strokeWidth;
    const x1 = _ExcelTableHeaderRow.colDateW;
    const x2 = x1 + _ExcelTableHeaderRow.colMachineW;
    const x3 = x2 + _ExcelTableHeaderRow.colFiberW;
    final x4 = size.width - _ExcelTableHeaderRow.colSpeedW;

    canvas.drawLine(const Offset(x1, 0), Offset(x1, size.height), paint);
    canvas.drawLine(const Offset(x2, 0), Offset(x2, size.height), paint);
    canvas.drawLine(const Offset(x3, 0), Offset(x3, size.height), paint);
    if (x4 > x3) {
      canvas.drawLine(Offset(x4, 0), Offset(x4, size.height), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _ExcelColumnLinesPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.strokeWidth != strokeWidth;
}

/// Dòng tiêu đề cố định kiểu Excel (vừa khít chiều rộng điện thoại, không cần lướt ngang).
class _ExcelTableHeaderRow extends StatelessWidget {
  final Color borderColor;
  final bool isDark;

  const _ExcelTableHeaderRow({
    required this.borderColor,
    required this.isDark,
  });

  static const double colDateW = 44;
  static const double colMachineW = 46;
  static const double colFiberW = 54;
  static const double colSpeedW = 56;

  @override
  Widget build(BuildContext context) {
    final spec = AppTheme.spec;
    final headerBg = isDark
        ? spec.darkTintSurface.withValues(alpha: 0.92)
        : spec.lightTintSurface.withValues(alpha: 0.95);
    final headerFg = isDark ? AppTheme.iosLabelDark : AppTheme.iosLabelLight;
    final labelStyle = TextStyle(
      fontSize: 11.5,
      fontWeight: FontWeight.w700,
      color: headerFg,
      letterSpacing: -0.1,
    );

    return DecoratedBox(
      decoration: BoxDecoration(
        color: headerBg,
        border: Border(bottom: BorderSide(color: borderColor, width: 1)),
      ),
      child: CustomPaint(
        painter: _ExcelColumnLinesPainter(color: borderColor, strokeWidth: 0.8),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            children: [
              SizedBox(
                width: colDateW,
                child: Text(
                  'Ngày',
                  textAlign: TextAlign.center,
                  style: labelStyle,
                ),
              ),
              SizedBox(
                width: colMachineW,
                child: Text(
                  'Máy',
                  textAlign: TextAlign.center,
                  style: labelStyle,
                ),
              ),
              SizedBox(
                width: colFiberW,
                child: Text(
                  'Sợi/SC',
                  textAlign: TextAlign.center,
                  style: labelStyle,
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Text('Mã hàng', style: labelStyle),
                ),
              ),
              SizedBox(
                width: colSpeedW,
                child: Text(
                  'Tốc độ',
                  textAlign: TextAlign.center,
                  style: labelStyle,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Dòng dữ liệu bảng Excel siêu nhẹ: không dùng `Stack` + nhiều `Positioned`
/// mà vẽ 4 đường kẻ cột bằng `CustomPaint` giúp cuộn mượt hàng chục nghìn dòng.
class _ExcelTableDataRow extends StatelessWidget {
  final SpeedEntry entry;
  final bool isEven;
  final bool isDark;
  final Color borderColor;
  final bool showSheetTag;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  const _ExcelTableDataRow({
    required this.entry,
    required this.isEven,
    required this.isDark,
    required this.borderColor,
    required this.showSheetTag,
    required this.onTap,
    required this.onLongPress,
  });

  Color _speedAccent(int? speedVal) {
    if (speedVal == null) {
      return AppTheme.primaryBlue;
    }
    if (speedVal >= 1400) {
      return isDark ? const Color(0xFFFBBF24) : const Color(0xFFC47A36);
    }
    if (speedVal >= 1300) {
      return isDark ? const Color(0xFF5EEAD4) : const Color(0xFF0D9488);
    }
    if (speedVal >= 1100) {
      return isDark ? AppTheme.spec.primaryDark : AppTheme.primaryBlue;
    }
    return isDark ? const Color(0xFF7DD3FC) : AppTheme.indigoDeep;
  }

  @override
  Widget build(BuildContext context) {
    final spec = AppTheme.spec;
    final rowBg = isEven
        ? (isDark
              ? spec.darkScaffoldBg.withValues(alpha: 0.65)
              : Colors.white.withValues(alpha: 0.70))
        : (isDark
              ? spec.darkTintSurface.withValues(alpha: 0.50)
              : spec.lightTintSurface.withValues(alpha: 0.44));
    final mainText = isDark ? AppTheme.iosLabelDark : AppTheme.iosLabelLight;
    final subText = isDark
        ? AppTheme.iosSecondaryLabelDark
        : AppTheme.iosSecondaryLabelLight;
    final speedAccent = _speedAccent(entry.speedInt);

    final fiberLine = [
      if (entry.fiberType.isNotEmpty) entry.fiberType,
      if (entry.yarnCount.isNotEmpty) entry.yarnCount,
    ].join(' ');

    final subMeta = [
      if (entry.acceleration.isNotEmpty) entry.acceleration,
      if (showSheetTag && entry.sheetName.isNotEmpty) entry.sheetName,
    ].join(' • ');

    final machineShort = entry.machine.isEmpty
        ? '—'
        : (RegExp(r'^\d+$').hasMatch(entry.machine.trim())
              ? 'M${entry.machine.trim()}'
              : entry.machine.trim());

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      onLongPress: onLongPress,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: rowBg,
          border: Border(bottom: BorderSide(color: borderColor, width: 0.7)),
        ),
        child: CustomPaint(
          painter: _ExcelColumnLinesPainter(color: borderColor),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  SizedBox(
                    width: _ExcelTableHeaderRow.colDateW,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 2),
                      child: Text(
                        entry.dateLabel.isNotEmpty ? entry.dateLabel : '—',
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          fontFeatures: const [FontFeature.tabularFigures()],
                          color: subText,
                        ),
                      ),
                    ),
                  ),
                  SizedBox(
                    width: _ExcelTableHeaderRow.colMachineW,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 2),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            machineShort,
                            textAlign: TextAlign.center,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                              color: mainText,
                            ),
                          ),
                          if (entry.group.isNotEmpty)
                            Text(
                              entry.group,
                              textAlign: TextAlign.center,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w500,
                                color: subText,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  SizedBox(
                    width: _ExcelTableHeaderRow.colFiberW,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 2),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            fiberLine.isNotEmpty ? fiberLine : '—',
                            textAlign: TextAlign.center,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                              color: mainText,
                            ),
                          ),
                          if (entry.tension.isNotEmpty)
                            Text(
                              entry.tension,
                              textAlign: TextAlign.center,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w500,
                                color: subText,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            entry.productCode.isNotEmpty
                                ? entry.productCode
                                : '(Chưa có mã hàng)',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              height: 1.22,
                              color: mainText,
                            ),
                          ),
                          if (subMeta.isNotEmpty)
                            Text(
                              subMeta,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 10,
                                color: subText,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  SizedBox(
                    width: _ExcelTableHeaderRow.colSpeedW,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 5,
                              vertical: 2.5,
                            ),
                            decoration: BoxDecoration(
                              color: speedAccent.withAlpha(isDark ? 34 : 20),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              entry.speed.isNotEmpty ? entry.speed : '—',
                              textAlign: TextAlign.center,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                                color: speedAccent,
                              ),
                            ),
                          ),
                          if (entry.minSpeed.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 1),
                              child: Text(
                                'Min ${entry.minSpeed}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 9,
                                  color: subText,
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
      ),
    );
  }
}

class _FilterDropdownPill extends StatelessWidget {
  final String label;
  final bool active;
  final IconData icon;
  final VoidCallback onTap;

  const _FilterDropdownPill({
    super.key,
    required this.label,
    required this.active,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final activeColor = AppTheme.speedGradient.colors.first;

    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
        decoration: BoxDecoration(
          gradient: active ? AppTheme.speedGradient : null,
          color: active
              ? null
              : (isDark
                    ? AppTheme.spec.darkTintSurface.withValues(alpha: 0.72)
                    : Colors.white.withValues(alpha: 0.74)),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: active
                ? const Color.fromRGBO(255, 255, 255, 0.38)
                : (isDark
                      ? const Color.fromRGBO(255, 255, 255, 0.14)
                      : const Color.fromRGBO(255, 255, 255, 0.90)),
            width: 0.9,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 13.5,
              color: active
                  ? Colors.white
                  : (isDark
                        ? const Color(0xFFA0AEC0)
                        : const Color(0xFF5A6577)),
            ),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: active
                    ? Colors.white
                    : (isDark
                          ? const Color(0xFFE2E8F0)
                          : const Color(0xFF2C3340)),
              ),
            ),
            const SizedBox(width: 1),
            Icon(
              Icons.keyboard_arrow_down_rounded,
              size: 15,
              color: active
                  ? Colors.white
                  : (isDark ? const Color(0xFF94A3B8) : activeColor),
            ),
          ],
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
              : (isDark ? const Color(0xFF242C3D) : const Color(0xFFF3F5FA)),
          borderRadius: BorderRadius.circular(14),
          border: selected
              ? null
              : Border.all(
                  color: isDark
                      ? const Color(0xFF313C52)
                      : const Color(0xFFE2E6F0),
                ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected
                ? Colors.white
                : (isDark ? Colors.white : const Color(0xFF262B35)),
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

  Color _speedAccent(int? speedVal, bool isDark) {
    if (speedVal == null) {
      return isDark ? const Color(0xFF6B8BB8) : const Color(0xFF4A7FD4);
    }
    if (speedVal >= 1400) {
      return isDark ? const Color(0xFFE09E5B) : const Color(0xFFC47A36);
    }
    if (speedVal >= 1300) {
      return isDark ? const Color(0xFF5FC3B8) : const Color(0xFF3A8F87);
    }
    if (speedVal >= 1100) {
      return isDark ? const Color(0xFF7CA7E8) : const Color(0xFF4A7FD4);
    }
    return isDark ? const Color(0xFFA799E2) : const Color(0xFF7568BA);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final accent = _speedAccent(entry.speedInt, isDark);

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
          color: isDark ? const Color(0xFF1A202E) : Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isDark ? const Color(0xFF2B3447) : const Color(0xFFE7EBF3),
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
                      fontSize: 9.5,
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
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: isDark
                                ? const Color(0xFFC5D0E6)
                                : const Color(0xFF475569),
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
                        fontSize: 11.5,
                        color: isDark
                            ? const Color(0xFF94A3B8)
                            : const Color(0xFF64748B),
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
