import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../services/formula_calculator.dart';
import '../theme/app_theme.dart';
import 'liquid_glass.dart';

class StandardYarnRowData {
  final String countLabel;
  final String yarnFactor;
  final String standardDryWeight;

  const StandardYarnRowData({
    required this.countLabel,
    required this.yarnFactor,
    required this.standardDryWeight,
  });
}

/// Bảng tra sẵn Hiệu số sợi (583.1 / Chỉ số, làm tròn 1 số lẻ)
/// và Trọng lượng khô tiêu chuẩn (Hiệu số sợi / 10.85, làm tròn 3 số lẻ)
/// cho 27 chỉ số thông dụng.
class StandardYarnTableCard extends StatefulWidget {
  const StandardYarnTableCard({super.key});

  static const List<String> presetCounts = [
    '5',
    '5.5',
    '6',
    '6.5',
    '6.8',
    '7',
    '7.5',
    '7.8',
    '9',
    '9.5',
    '10',
    '10.1',
    '11',
    '12',
    '13',
    '16',
    '20',
    '29',
    '30',
    '31.5',
    '32',
    '39.2',
    '40',
    '49.5',
    '50',
    '52',
    '60',
  ];

  static List<StandardYarnRowData> buildRows() {
    return presetCounts.map((countStr) {
      final result = FormulaCalculator.calculateStandardDryWeight(
        rawInput: countStr,
        inputMode: StandardDryWeightInputMode.fromYarnCount,
      )!;
      return StandardYarnRowData(
        countLabel: countStr,
        yarnFactor: result.yarnFactorUsed.toStringAsFixed(1),
        standardDryWeight: result.formattedThreeDecimals,
      );
    }).toList();
  }

  @override
  State<StandardYarnTableCard> createState() => _StandardYarnTableCardState();
}

class _StandardYarnTableCardState extends State<StandardYarnTableCard> {
  final TextEditingController _filterController = TextEditingController();
  late final List<StandardYarnRowData> _allRows;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _allRows = StandardYarnTableCard.buildRows();
    _filterController.addListener(() {
      setState(() {
        _query = _filterController.text.trim().replaceAll(',', '.');
      });
    });
  }

  @override
  void dispose() {
    _filterController.dispose();
    super.dispose();
  }

  List<StandardYarnRowData> get _filteredRows {
    if (_query.isEmpty) return _allRows;
    return _allRows.where((row) {
      return row.countLabel.contains(_query) ||
          row.yarnFactor.contains(_query) ||
          row.standardDryWeight.contains(_query);
    }).toList();
  }

  void _copyRow(StandardYarnRowData row) {
    final text =
        'Chỉ số ${row.countLabel} | Hiệu số: ${row.yarnFactor} | TL khô chuẩn: ${row.standardDryWeight}';
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Đã sao chép: $text'),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final rows = _filteredRows;

    final borderColor =
        isDark ? const Color.fromRGBO(255, 255, 255, 0.14) : colorScheme.outlineVariant;
    final headerBg = isDark
        ? AppTheme.spec.darkTintSurface.withValues(alpha: 0.90)
        : AppTheme.spec.lightTintSurface;
    final headerTextColor = colorScheme.primary;
    final oddRowBg = isDark
        ? AppTheme.spec.darkScaffoldBg.withValues(alpha: 0.72)
        : Colors.white.withValues(alpha: 0.72);
    final evenRowBg = isDark
        ? AppTheme.spec.darkTintSurface.withValues(alpha: 0.56)
        : AppTheme.spec.lightTintSurface.withValues(alpha: 0.42);
    final tableGrad = AppTheme.speedGradient;

    return LiquidGlassSurface(
      borderRadius: 24,
      tintColor: tableGrad.colors.first,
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
                    gradient: tableGrad,
                    borderRadius: BorderRadius.circular(13),
                    border: Border.all(
                      color: const Color.fromRGBO(255, 255, 255, 0.34),
                      width: 0.85,
                    ),
                  ),
                  child: const Icon(
                    Icons.view_list_rounded,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Bảng tra Hiệu số & TL khô chuẩn',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${_allRows.length} chỉ số có sẵn • Chạm vào dòng để sao chép',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),

            // Ô lọc nhanh theo chỉ số
            TextField(
              controller: _filterController,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                hintText: 'Tìm nhanh chỉ số (vd: 39.2, 30, 5.5)...',
                prefixIcon: const Icon(Icons.search_rounded),
                isDense: true,
                filled: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                suffixIcon: _query.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear_rounded),
                        onPressed: () => _filterController.clear(),
                      )
                    : null,
              ),
            ),
            const SizedBox(height: 14),

            // Bảng 3 cột gọn đẹp vừa khít màn hình
            Container(
              decoration: BoxDecoration(
                border: Border.all(color: borderColor, width: 1),
                borderRadius: BorderRadius.circular(12),
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  // Header bảng
                  Container(
                    color: headerBg,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 12,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          flex: 2,
                          child: Text(
                            'Chỉ số',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: headerTextColor,
                            ),
                          ),
                        ),
                        Expanded(
                          flex: 3,
                          child: Text(
                            'Hiệu số sợi',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: headerTextColor,
                            ),
                          ),
                        ),
                        Expanded(
                          flex: 4,
                          child: Text(
                            'TL khô tiêu chuẩn',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: headerTextColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  if (rows.isEmpty)
                    Padding(
                      padding: const EdgeInsets.all(20),
                      child: Text(
                        'Không có chỉ số "$_query" trong bảng tra sẵn.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    )
                  else
                    for (var i = 0; i < rows.length; i++)
                      Material(
                        color: i.isEven ? oddRowBg : evenRowBg,
                        child: InkWell(
                          onTap: () => _copyRow(rows[i]),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 11,
                            ),
                            decoration: BoxDecoration(
                              border: Border(
                                top: BorderSide(
                                  color: borderColor,
                                  width: 0.6,
                                ),
                              ),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  flex: 2,
                                  child: Text(
                                    rows[i].countLabel,
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                                Expanded(
                                  flex: 3,
                                  child: Text(
                                    rows[i].yarnFactor,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                      color: colorScheme.primary,
                                    ),
                                  ),
                                ),
                                Expanded(
                                  flex: 4,
                                  child: Text(
                                    rows[i].standardDryWeight,
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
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
