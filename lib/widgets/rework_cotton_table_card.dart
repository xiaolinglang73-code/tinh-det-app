import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import 'liquid_glass.dart';

class _ReworkRowSpec {
  final String channel;
  final String lengthLabel;
  final String above20;
  final String below20;

  const _ReworkRowSpec({
    required this.channel,
    this.lengthLabel = '',
    required this.above20,
    required this.below20,
  });
}

/// Bảng quy định "Công nghệ chạy lại lấy bông kết" (USTER & zent,zen+)
/// thiết kế vừa khít chiều ngang màn hình iPhone — xem rõ toàn bộ ngay lập tức,
/// không cần lướt ngang.
class ReworkCottonTableCard extends StatelessWidget {
  const ReworkCottonTableCard({super.key});

  static const List<_ReworkRowSpec> _usterRows = [
    _ReworkRowSpec(
      channel: 'NSL1',
      lengthLabel: '0.4cm',
      above20: '20%',
      below20: '30%',
    ),
    _ReworkRowSpec(
      channel: 'NSL2',
      lengthLabel: '1cm',
      above20: '20%',
      below20: '30%',
    ),
    _ReworkRowSpec(
      channel: 'NSL3',
      lengthLabel: '2cm',
      above20: '5%',
      below20: '10%',
    ),
    _ReworkRowSpec(
      channel: 'NSL4',
      lengthLabel: '10cm',
      above20: '3%',
      below20: '5%',
    ),
    _ReworkRowSpec(
      channel: 'NSL5',
      lengthLabel: '120cm',
      above20: '1%',
      below20: '1%',
    ),
    _ReworkRowSpec(
      channel: 'T1',
      lengthLabel: '3cm',
      above20: '1%',
      below20: '1%',
    ),
    _ReworkRowSpec(
      channel: 'T2',
      lengthLabel: '12cm',
      above20: '1%',
      below20: '1%',
    ),
    _ReworkRowSpec(
      channel: 'T3',
      lengthLabel: '120cm',
      above20: '0%',
      below20: '0%',
    ),
    _ReworkRowSpec(
      channel: 'H',
      above20: '0.1%',
      below20: '0.1%',
    ),
  ];

  static const List<_ReworkRowSpec> _zentRows = [
    _ReworkRowSpec(channel: 'N', above20: '0.3', below20: '0.5'),
    _ReworkRowSpec(channel: 'DS', above20: '0.03', below20: '0.05'),
    _ReworkRowSpec(channel: 'SFI/D', above20: '1%', below20: '1%'),
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final reworkAccent = AppTheme.reworkGradient.colors.first;
    final zentAccent = AppTheme.primaryBlue;

    return LiquidGlassSurface(
      borderRadius: 24,
      tintColor: reworkAccent,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    gradient: AppTheme.reworkGradient,
                    borderRadius: BorderRadius.circular(13),
                    border: Border.all(
                      color: const Color.fromRGBO(255, 255, 255, 0.34),
                      width: 0.85,
                    ),
                  ),
                  child: const Icon(
                    Icons.table_chart_rounded,
                    color: Colors.white,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Công nghệ chạy lại lấy bông kết',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Theo công nghệ chạy sợi giảm xuống như quy định',
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Phần 1: Bảng USTER (gồm tất cả 9 chỉ tiêu vừa khít chiều ngang)
            _SectionHeader(
              title: 'USTER',
              badgeColor: reworkAccent,
              isDark: isDark,
            ),
            const SizedBox(height: 8),
            _CompactThreeColumnTable(
              rows: _usterRows,
              isDark: isDark,
              accentColor: reworkAccent,
              mergedLastColumn: true,
            ),

            const SizedBox(height: 18),

            // Phần 2: Bảng zent,zen+ (gồm N, DS, SFI/D vừa khít chiều ngang)
            _SectionHeader(
              title: 'zent,zen+',
              badgeColor: zentAccent,
              isDark: isDark,
            ),
            const SizedBox(height: 8),
            _CompactThreeColumnTable(
              rows: _zentRows,
              isDark: isDark,
              accentColor: zentAccent,
              mergedLastColumn: true,
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  final Color badgeColor;
  final bool isDark;

  const _SectionHeader({
    required this.title,
    required this.badgeColor,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final bg = Color.fromRGBO(
      (badgeColor.r * 255).round(),
      (badgeColor.g * 255).round(),
      (badgeColor.b * 255).round(),
      isDark ? 0.20 : 0.10,
    );
    final fg = isDark ? Color.lerp(badgeColor, Colors.white, 0.35)! : badgeColor;

    return Row(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(
            title,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.1,
              color: fg,
            ),
          ),
        ),
      ],
    );
  }
}

class _CompactThreeColumnTable extends StatelessWidget {
  final List<_ReworkRowSpec> rows;
  final bool isDark;
  final Color accentColor;
  final bool mergedLastColumn;

  const _CompactThreeColumnTable({
    required this.rows,
    required this.isDark,
    required this.accentColor,
    this.mergedLastColumn = false,
  });

  @override
  Widget build(BuildContext context) {
    final borderColor = isDark
        ? const Color.fromRGBO(255, 255, 255, 0.14)
        : Theme.of(context).colorScheme.outlineVariant;
    final headerBg = isDark
        ? AppTheme.spec.darkTintSurface.withValues(alpha: 0.90)
        : Color.fromRGBO(
            (accentColor.r * 255).round(),
            (accentColor.g * 255).round(),
            (accentColor.b * 255).round(),
            0.09,
          );
    final headerTextColor = isDark
        ? Color.lerp(accentColor, Colors.white, 0.42)!
        : accentColor;
    final oddBg = isDark
        ? AppTheme.spec.darkScaffoldBg.withValues(alpha: 0.72)
        : Colors.white.withValues(alpha: 0.72);
    final evenBg = isDark
        ? AppTheme.spec.darkTintSurface.withValues(alpha: 0.56)
        : AppTheme.spec.lightTintSurface.withValues(alpha: 0.42);
    final secondaryColor =
        isDark ? AppTheme.iosSecondaryLabelDark : AppTheme.iosSecondaryLabelLight;

    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: borderColor, width: 0.9),
        borderRadius: BorderRadius.circular(14),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          // Hàng tiêu đề gọn 3 cột
          Container(
            color: headerBg,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: [
                Expanded(
                  flex: 4,
                  child: Text(
                    'Chỉ tiêu',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: headerTextColor,
                    ),
                  ),
                ),
                Expanded(
                  flex: 3,
                  child: Column(
                    children: [
                      Text(
                        '≥ 20',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: headerTextColor,
                        ),
                      ),
                      Text(
                        '20 trở lên',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 10.5,
                          color: secondaryColor,
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  flex: 3,
                  child: Column(
                    children: [
                      Text(
                        '< 20',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: headerTextColor,
                        ),
                      ),
                      Text(
                        'dưới 20',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 10.5,
                          color: secondaryColor,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          for (var i = 0; i < rows.length; i++) ...[
            Container(
              color: i.isEven ? oddBg : evenBg,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: null,
              child: Row(
                children: [
                  Expanded(
                    flex: 4,
                    child: Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 6,
                      children: [
                        Text(
                          rows[i].channel,
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        if (rows[i].lengthLabel.isNotEmpty)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: isDark
                                  ? const Color(0xFF253046)
                                  : const Color(0xFFEEF2F7),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              rows[i].lengthLabel,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w500,
                                color: secondaryColor,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (mergedLastColumn &&
                      i == rows.length - 1 &&
                      rows[i].above20 == rows[i].below20)
                    Expanded(
                      flex: 6,
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 2),
                        alignment: Alignment.center,
                        child: Text(
                          '${rows[i].above20}  (chung mọi chỉ số)',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: isDark
                                ? const Color(0xFFE2E8F0)
                                : const Color(0xFF3A3A3C),
                          ),
                        ),
                      ),
                    )
                  else ...[
                    Expanded(
                      flex: 3,
                      child: Text(
                        rows[i].above20,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Expanded(
                      flex: 3,
                      child: Text(
                        rows[i].below20,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (i < rows.length - 1)
              Divider(height: 0.7, thickness: 0.7, color: borderColor),
          ],
        ],
      ),
    );
  }
}
