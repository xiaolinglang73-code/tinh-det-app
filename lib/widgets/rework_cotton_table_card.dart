import 'package:material_ui/material_ui.dart';

/// Bảng quy định "Công nghệ chạy lại lấy bông kết" (USTER & zent,zen+).
class ReworkCottonTableCard extends StatelessWidget {
  const ReworkCottonTableCard({super.key});

  static const LinearGradient _tableGradient = LinearGradient(
    colors: [Color(0xFFF59E0B), Color(0xFFEF4444)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const List<String> _usterHeaders = [
    'NSL1',
    'NSL2',
    'NSL3',
    'NSL4',
    'NSL5',
    'T1',
    'T2',
    'T3',
    'H',
  ];

  static const List<String> _usterLengths = [
    '0.4cm',
    '1cm',
    '2cm',
    '10cm',
    '120cm',
    '3cm',
    '12cm',
    '120cm',
    '',
  ];

  static const List<String> _usterAbove20 = [
    '20%',
    '20%',
    '5%',
    '3%',
    '1%',
    '1%',
    '1%',
    '0%',
    '0.1%',
  ];

  static const List<String> _usterBelow20 = [
    '30%',
    '30%',
    '10%',
    '5%',
    '1%',
    '1%',
    '1%',
    '0%',
    '0.1%',
  ];

  static const List<String> _zentAbove20 = ['0.3', '0.03', '1%'];
  static const List<String> _zentBelow20 = ['0.5', '0.05', '1%'];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: colorScheme.outlineVariant),
      ),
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
                    gradient: _tableGradient,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(
                    Icons.table_chart_rounded,
                    color: Colors.white,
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
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '← Vuốt ngang xem đầy đủ các cột →',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: _buildFullReferenceTable(isDark),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFullReferenceTable(bool isDark) {
    final borderColor =
        isDark ? const Color(0xFF334155) : const Color(0xFF94A3B8);
    final headerBg = isDark ? const Color(0xFF1E293B) : const Color(0xFFE2E8F0);
    final subHeaderBg =
        isDark ? const Color(0xFF172133) : const Color(0xFFF1F5F9);
    final normalBg = isDark ? const Color(0xFF0F172A) : Colors.white;

    const colTypeW = 86.0;
    const colCountW = 152.0;
    const colNoteW = 136.0;
    const colValW = 62.0;
    const rowH = 44.0;

    Widget cell(
      String text, {
      required double width,
      required double height,
      Color? bg,
      bool bold = false,
      double fontSize = 12,
    }) {
      return Container(
        width: width,
        height: height,
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        decoration: BoxDecoration(
          color: bg ?? normalBg,
          border: Border.all(color: borderColor, width: 0.6),
        ),
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: fontSize,
            fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
      );
    }

    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: borderColor, width: 1.0),
        borderRadius: BorderRadius.circular(10),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Hàng tiêu đề USTER (2 dòng: tên kênh + chiều dài)
          Row(
            children: [
              cell(
                'Loại hình',
                width: colTypeW,
                height: rowH * 2,
                bg: headerBg,
                bold: true,
              ),
              cell(
                'Chỉ số',
                width: colCountW + colNoteW,
                height: rowH * 2,
                bg: headerBg,
                bold: true,
              ),
              for (var i = 0; i < _usterHeaders.length; i++)
                Column(
                  children: [
                    cell(
                      _usterHeaders[i],
                      width: colValW,
                      height: rowH,
                      bg: headerBg,
                      bold: true,
                    ),
                    cell(
                      _usterLengths[i],
                      width: colValW,
                      height: rowH,
                      bg: subHeaderBg,
                      bold: true,
                      fontSize: 11,
                    ),
                  ],
                ),
            ],
          ),

          // Phần thân bảng: 5 hàng (2 hàng USTER + 3 hàng zent,zen+)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Cột 1 & 2: Loại hình + Chỉ số
              Column(
                children: [
                  Row(
                    children: [
                      cell(
                        'USTER',
                        width: colTypeW,
                        height: rowH * 2,
                        bg: subHeaderBg,
                        bold: true,
                      ),
                      Column(
                        children: [
                          cell(
                            'chỉ số 20 trở lên',
                            width: colCountW,
                            height: rowH,
                          ),
                          cell(
                            'chỉ số dưới 20 trở xuống',
                            width: colCountW,
                            height: rowH,
                          ),
                        ],
                      ),
                    ],
                  ),
                  Row(
                    children: [
                      cell(
                        'zent,zen+',
                        width: colTypeW,
                        height: rowH * 3,
                        bg: subHeaderBg,
                        bold: true,
                      ),
                      Column(
                        children: [
                          cell(
                            'chỉ số',
                            width: colCountW,
                            height: rowH,
                            bg: headerBg,
                            bold: true,
                          ),
                          cell(
                            'chỉ số 20 trở lên',
                            width: colCountW,
                            height: rowH,
                          ),
                          cell(
                            'chỉ số dưới 20 trở xuống',
                            width: colCountW,
                            height: rowH,
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),

              // Cột 3 gộp dọc 5 hàng: ghi chú quy định giảm
              cell(
                'Theo công nghệ chạy sợi giảm xuống như qui định sau:',
                width: colNoteW,
                height: rowH * 5,
                bg: subHeaderBg,
                bold: true,
                fontSize: 12,
              ),

              // Cột 4..12: Giá trị USTER & zent,zen+
              Column(
                children: [
                  // 2 hàng USTER (cột H gộp 2 hàng)
                  Row(
                    children: [
                      Column(
                        children: [
                          Row(
                            children: [
                              for (var i = 0; i < 8; i++)
                                cell(
                                  _usterAbove20[i],
                                  width: colValW,
                                  height: rowH,
                                ),
                            ],
                          ),
                          Row(
                            children: [
                              for (var i = 0; i < 8; i++)
                                cell(
                                  _usterBelow20[i],
                                  width: colValW,
                                  height: rowH,
                                ),
                            ],
                          ),
                        ],
                      ),
                      cell(
                        '0.1%',
                        width: colValW,
                        height: rowH * 2,
                      ),
                    ],
                  ),

                  // Hàng tiêu đề con zent,zen+: N | DS | (6 ô trống) | SFI/D
                  Row(
                    children: [
                      cell(
                        'N',
                        width: colValW,
                        height: rowH,
                        bg: headerBg,
                        bold: true,
                      ),
                      cell(
                        'DS',
                        width: colValW,
                        height: rowH,
                        bg: headerBg,
                        bold: true,
                      ),
                      for (var i = 0; i < 6; i++)
                        cell(
                          '',
                          width: colValW,
                          height: rowH,
                          bg: headerBg,
                        ),
                      cell(
                        'SFI/D',
                        width: colValW,
                        height: rowH,
                        bg: headerBg,
                        bold: true,
                      ),
                    ],
                  ),

                  // 2 hàng dữ liệu zent,zen+ (cột SFI/D gộp 2 hàng)
                  Row(
                    children: [
                      Column(
                        children: [
                          Row(
                            children: [
                              cell(
                                _zentAbove20[0],
                                width: colValW,
                                height: rowH,
                              ),
                              cell(
                                _zentAbove20[1],
                                width: colValW,
                                height: rowH,
                              ),
                              for (var i = 0; i < 6; i++)
                                cell(
                                  '',
                                  width: colValW,
                                  height: rowH,
                                ),
                            ],
                          ),
                          Row(
                            children: [
                              cell(
                                _zentBelow20[0],
                                width: colValW,
                                height: rowH,
                              ),
                              cell(
                                _zentBelow20[1],
                                width: colValW,
                                height: rowH,
                              ),
                              for (var i = 0; i < 6; i++)
                                cell(
                                  '',
                                  width: colValW,
                                  height: rowH,
                                ),
                            ],
                          ),
                        ],
                      ),
                      cell(
                        '1%',
                        width: colValW,
                        height: rowH * 2,
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}
