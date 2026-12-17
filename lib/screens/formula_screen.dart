import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../models/calculation_history.dart';
import '../models/formula_definition.dart';
import '../services/formula_calculator.dart';
import '../theme/app_theme.dart';
import '../widgets/modern_controls.dart';
import '../widgets/rework_cotton_table_card.dart';
import '../widgets/standard_yarn_table_card.dart';

class FormulaScreen extends StatefulWidget {
  final String selectedFormulaId;
  final ValueChanged<String>? onSelectFormula;

  const FormulaScreen({
    super.key,
    this.selectedFormulaId = FormulaDefinition.yarnFactorId,
    this.onSelectFormula,
  });

  @override
  State<FormulaScreen> createState() => _FormulaScreenState();
}

class _FormulaScreenState extends State<FormulaScreen> {
  // Bộ điều khiển công thức 1: Hiệu số sợi
  final TextEditingController _yarnInputController = TextEditingController();
  final FocusNode _yarnFocusNode = FocusNode();
  YarnFactorDirection _direction = YarnFactorDirection.countToFactor;
  YarnFactorResult? _yarnResult;
  String? _yarnErrorText;

  // Bộ điều khiển công thức 2: Độ ẩm sấy
  final TextEditingController _beforeDryController = TextEditingController();
  final TextEditingController _afterDryController = TextEditingController();
  DryingMoistureResult? _moistureResult;
  String? _moistureErrorText;

  // Bộ điều khiển công thức 3: Trọng lượng khô tiêu chuẩn
  final TextEditingController _dryWeightInputController =
      TextEditingController();
  final FocusNode _dryWeightFocusNode = FocusNode();
  StandardDryWeightInputMode _dryWeightMode =
      StandardDryWeightInputMode.fromYarnCount;
  StandardDryWeightResult? _dryWeightResult;
  String? _dryWeightErrorText;

  // Bộ điều khiển công thức 4: CVb (10 ô mẫu)
  late final List<TextEditingController> _cvbControllers;
  CvbStdDevMode _cvbMode = CvbStdDevMode.sample;
  CvbResult? _cvbResult;
  String? _cvbErrorText;
  int _cvbFilledCount = 0;

  // Lịch sử chung các công thức
  final List<CalculationHistoryItem> _history = [];

  static const List<String> _quickCounts = [
    '10',
    '16',
    '20',
    '30',
    '32',
    '39.2',
    '40',
    '40/2',
    '50',
    '60',
  ];

  @override
  void initState() {
    super.initState();
    _cvbControllers = List.generate(10, (_) => TextEditingController());
    _yarnInputController.addListener(_recalculateYarnFactor);
    _beforeDryController.addListener(_recalculateMoisture);
    _afterDryController.addListener(_recalculateMoisture);
    _dryWeightInputController.addListener(_recalculateDryWeight);
    for (final ctrl in _cvbControllers) {
      ctrl.addListener(_recalculateCvb);
    }
  }

  @override
  void dispose() {
    _yarnInputController.removeListener(_recalculateYarnFactor);
    _beforeDryController.removeListener(_recalculateMoisture);
    _afterDryController.removeListener(_recalculateMoisture);
    _dryWeightInputController.removeListener(_recalculateDryWeight);
    for (final ctrl in _cvbControllers) {
      ctrl.removeListener(_recalculateCvb);
      ctrl.dispose();
    }
    _yarnInputController.dispose();
    _yarnFocusNode.dispose();
    _beforeDryController.dispose();
    _afterDryController.dispose();
    _dryWeightInputController.dispose();
    _dryWeightFocusNode.dispose();
    super.dispose();
  }

  void _recalculateYarnFactor() {
    final text = _yarnInputController.text.trim();
    if (text.isEmpty) {
      setState(() {
        _yarnResult = null;
        _yarnErrorText = null;
      });
      return;
    }

    final calc = FormulaCalculator.calculateYarnFactor(
      rawInput: text,
      direction: _direction,
    );

    setState(() {
      if (calc == null) {
        _yarnResult = null;
        _yarnErrorText = _direction == YarnFactorDirection.countToFactor
            ? 'Nhập số dương (vd: 39.2, 30 hoặc sợi xe 40/2)'
            : 'Nhập hiệu số sợi lớn hơn 0 (vd: 14.9)';
      } else {
        _yarnResult = calc;
        _yarnErrorText = null;
      }
    });
  }

  void _recalculateMoisture() {
    final beforeRaw = _beforeDryController.text.trim();
    final afterRaw = _afterDryController.text.trim();

    if (beforeRaw.isEmpty || afterRaw.isEmpty) {
      setState(() {
        _moistureResult = null;
        _moistureErrorText = null;
      });
      return;
    }

    final beforeVal =
        FormulaCalculator.parseInput(beforeRaw, allowPlySyntax: false)
            ?.effectiveValue;
    final afterVal =
        FormulaCalculator.parseInput(afterRaw, allowPlySyntax: false)
            ?.effectiveValue;

    if (beforeVal == null || afterVal == null) {
      setState(() {
        _moistureResult = null;
        _moistureErrorText = 'Vui lòng nhập số dương hợp lệ cho cả 2 ô';
      });
      return;
    }

    if (beforeVal < afterVal) {
      setState(() {
        _moistureResult = null;
        _moistureErrorText =
            'Khối lượng trước sấy không được nhỏ hơn khối lượng sau sấy';
      });
      return;
    }

    final calc = FormulaCalculator.calculateDryingMoisture(
      rawBefore: beforeRaw,
      rawAfter: afterRaw,
    );

    setState(() {
      _moistureResult = calc;
      _moistureErrorText = null;
    });
  }

  void _recalculateDryWeight() {
    final text = _dryWeightInputController.text.trim();
    if (text.isEmpty) {
      setState(() {
        _dryWeightResult = null;
        _dryWeightErrorText = null;
      });
      return;
    }

    final calc = FormulaCalculator.calculateStandardDryWeight(
      rawInput: text,
      inputMode: _dryWeightMode,
    );

    setState(() {
      if (calc == null) {
        _dryWeightResult = null;
        _dryWeightErrorText =
            _dryWeightMode == StandardDryWeightInputMode.fromYarnCount
                ? 'Nhập chỉ số sợi dương (vd: 39.2, 30 hoặc 40/2)'
                : 'Nhập hiệu số sợi dương (vd: 14.9)';
      } else {
        _dryWeightResult = calc;
        _dryWeightErrorText = null;
      }
    });
  }

  void _insertSlashForDryWeightPly() {
    final current = _dryWeightInputController.text;
    if (current.isEmpty || current.contains('/')) return;
    _dryWeightInputController.text = '$current/';
    _dryWeightInputController.selection = TextSelection.fromPosition(
      TextPosition(offset: _dryWeightInputController.text.length),
    );
    _dryWeightFocusNode.requestFocus();
  }

  void _saveDryWeightHistory() {
    final result = _dryWeightResult;
    if (result == null) return;
    final raw = _dryWeightInputController.text.trim();
    final isFromCount =
        result.inputMode == StandardDryWeightInputMode.fromYarnCount;

    _addHistory(
      CalculationHistoryItem(
        formulaTitle: 'TL khô chuẩn',
        inputSummary: isFromCount ? 'Chỉ số: $raw' : 'Hiệu số sợi: $raw',
        resultSummary: 'TL khô = ${result.formattedThreeDecimals}',
        expression: result.expression,
        timestamp: DateTime.now(),
      ),
    );
  }

  void _recalculateCvb() {
    final rawValues = _cvbControllers.map((c) => c.text.trim()).toList();
    final nonEmpty = rawValues.where((s) => s.isNotEmpty).toList();

    if (nonEmpty.isEmpty) {
      setState(() {
        _cvbFilledCount = 0;
        _cvbResult = null;
        _cvbErrorText = null;
      });
      return;
    }

    var hasInvalid = false;
    var validCount = 0;
    for (final s in nonEmpty) {
      final parsed = FormulaCalculator.parseInput(s, allowPlySyntax: false);
      if (parsed == null) {
        hasInvalid = true;
      } else {
        validCount++;
      }
    }

    if (hasInvalid) {
      setState(() {
        _cvbFilledCount = validCount;
        _cvbResult = null;
        _cvbErrorText = 'Có ô chứa giá trị không hợp lệ (chỉ nhập số > 0)';
      });
      return;
    }

    if (validCount < 2) {
      setState(() {
        _cvbFilledCount = validCount;
        _cvbResult = null;
        _cvbErrorText = null;
      });
      return;
    }

    final calc = FormulaCalculator.calculateCvb(
      rawInputs: rawValues,
      mode: _cvbMode,
    );

    setState(() {
      _cvbFilledCount = validCount;
      _cvbResult = calc;
      _cvbErrorText = null;
    });
  }

  void _clearAllCvbInputs() {
    for (final ctrl in _cvbControllers) {
      ctrl.clear();
    }
    _recalculateCvb();
  }

  void _saveCvbHistory() {
    final result = _cvbResult;
    if (result == null) return;

    _addHistory(
      CalculationHistoryItem(
        formulaTitle: 'CVb (${result.count} mẫu)',
        inputSummary:
            'TB: ${result.formattedMean} | Min: ${FormulaCalculator.formatClean(result.minValue, maxDecimals: 3)} | Max: ${FormulaCalculator.formatClean(result.maxValue, maxDecimals: 3)}',
        resultSummary: 'CVb = ${result.formattedCvb}%',
        expression: result.expression,
        timestamp: DateTime.now(),
      ),
    );
  }

  void _insertSlashForPlyYarn() {
    final current = _yarnInputController.text;
    if (current.isEmpty || current.contains('/')) return;
    _yarnInputController.text = '$current/';
    _yarnInputController.selection = TextSelection.fromPosition(
      TextPosition(offset: _yarnInputController.text.length),
    );
    _yarnFocusNode.requestFocus();
  }

  void _applyQuickCount(String value) {
    setState(() {
      _direction = YarnFactorDirection.countToFactor;
    });
    _yarnInputController.text = value;
    _yarnInputController.selection = TextSelection.fromPosition(
      TextPosition(offset: value.length),
    );
    _recalculateYarnFactor();
  }

  void _copyText(String value) {
    Clipboard.setData(ClipboardData(text: value));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Đã sao chép kết quả: $value'),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  void _addHistory(CalculationHistoryItem item) {
    setState(() {
      _history.insert(0, item);
      if (_history.length > 25) {
        _history.removeLast();
      }
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Đã lưu vào lịch sử tính gần đây'),
        behavior: SnackBarBehavior.floating,
        duration: Duration(seconds: 1),
      ),
    );
  }

  void _saveYarnHistory() {
    final result = _yarnResult;
    if (result == null) return;
    final raw = _yarnInputController.text.trim();
    final isCountToFactor =
        result.direction == YarnFactorDirection.countToFactor;

    _addHistory(
      CalculationHistoryItem(
        formulaTitle: 'Hiệu số sợi',
        inputSummary: isCountToFactor ? 'Chỉ số: $raw' : 'Hiệu số: $raw',
        resultSummary: isCountToFactor
            ? 'Hiệu số = ${result.formattedRounded}'
            : 'Chỉ số = ${result.formattedRounded}',
        expression: result.expression,
        timestamp: DateTime.now(),
      ),
    );
  }

  void _saveMoistureHistory() {
    final result = _moistureResult;
    if (result == null) return;

    _addHistory(
      CalculationHistoryItem(
        formulaTitle: 'Độ ẩm sấy',
        inputSummary:
            'Trước: ${FormulaCalculator.formatClean(result.beforeDry, maxDecimals: 3)} | Sau: ${FormulaCalculator.formatClean(result.afterDry, maxDecimals: 3)}',
        resultSummary: 'Độ ẩm = ${result.formattedPercent}%',
        expression: result.expression,
        timestamp: DateTime.now(),
      ),
    );
  }

  String _formatTime(DateTime dt) {
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    return '$hh:$mm';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final selectedId = widget.selectedFormulaId;

    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          title: const Text(
            'Công thức dệt',
            style: TextStyle(fontWeight: FontWeight.w800),
          ),
          centerTitle: false,
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 108),
          children: [
            // Thanh chọn nhanh giữa các công thức (màu gradient linh hoạt riêng từng công thức)
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: FormulaDefinition.catalog.map((formula) {
                  final isSelected = formula.id == selectedId;
                  final isDark = theme.brightness == Brightness.dark;
                  final accent = formula.gradient.colors.first;

                  return Padding(
                    padding: const EdgeInsets.only(right: 10),
                    child: GestureDetector(
                      onTap: () => widget.onSelectFormula?.call(formula.id),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        curve: Curves.easeOutCubic,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          gradient: isSelected ? formula.gradient : null,
                          color: isSelected
                              ? null
                              : (isDark
                                  ? const Color(0xFF141D2E)
                                  : Colors.white),
                          borderRadius: BorderRadius.circular(15),
                          border: isSelected
                              ? null
                              : Border.all(
                                  color: isDark
                                      ? const Color(0xFF263349)
                                      : const Color(0xFFE2E8F0),
                                ),
                          boxShadow: isSelected
                              ? [
                                  BoxShadow(
                                    color: Color.fromRGBO(
                                      (accent.r * 255).round(),
                                      (accent.g * 255).round(),
                                      (accent.b * 255).round(),
                                      0.32,
                                    ),
                                    blurRadius: 10,
                                    offset: const Offset(0, 4),
                                  ),
                                ]
                              : null,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              formula.icon,
                              size: 17,
                              color: isSelected ? Colors.white : accent,
                            ),
                            const SizedBox(width: 7),
                            Text(
                              formula.shortTitle,
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: isSelected
                                    ? Colors.white
                                    : (isDark
                                        ? const Color(0xFFE2E8F0)
                                        : const Color(0xFF1E293B)),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 14),

            // Hiển thị thẻ công thức đang chọn
            if (selectedId == FormulaDefinition.dryingMoistureId)
              _buildDryingMoistureCard(theme, colorScheme)
            else if (selectedId == FormulaDefinition.standardDryWeightId)
              _buildStandardDryWeightCard(theme, colorScheme)
            else if (selectedId == FormulaDefinition.cvbId)
              _buildCvbCard(theme, colorScheme)
            else if (selectedId == FormulaDefinition.reworkCottonTableId)
              const ReworkCottonTableCard()
            else if (selectedId == FormulaDefinition.standardYarnTableId)
              const StandardYarnTableCard()
            else
              _buildYarnFactorCard(theme, colorScheme),

            // Lịch sử tính toán gần đây
            if (_history.isNotEmpty) ...[
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Lịch sử tính gần đây',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  TextButton(
                    onPressed: () {
                      setState(() {
                        _history.clear();
                      });
                    },
                    child: const Text('Xóa hết'),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              ..._history.map(
                (item) => Card(
                  elevation: 0,
                  margin: const EdgeInsets.only(bottom: 8),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                    side: BorderSide(color: colorScheme.outlineVariant),
                  ),
                  child: ListTile(
                    dense: true,
                    title: Text(
                      '[${item.formulaTitle}] ${item.resultSummary}',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text('${item.inputSummary}\n${item.expression}'),
                    isThreeLine: true,
                    trailing: Text(
                      _formatTime(item.timestamp),
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildYarnFactorCard(ThemeData theme, ColorScheme colorScheme) {
    final isCountToFactor = _direction == YarnFactorDirection.countToFactor;

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: colorScheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    gradient: AppTheme.formulaGradient,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(
                    Icons.calculate_rounded,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Tính hiệu số sợi',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '583.1 ÷ Chỉ số (làm tròn 1 số lẻ: ≥5 lên, <5 giữ)',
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

            IosSegmentedSwitch<YarnFactorDirection>(
              options: const [
                IosSegmentOption(
                  value: YarnFactorDirection.countToFactor,
                  label: 'Chỉ số → Hiệu số',
                ),
                IosSegmentOption(
                  value: YarnFactorDirection.factorToCount,
                  label: 'Hiệu số → Chỉ số',
                ),
              ],
              selectedValue: _direction,
              activeGradient: AppTheme.formulaGradient,
              onChanged: (value) {
                setState(() {
                  _direction = value;
                });
                _recalculateYarnFactor();
              },
            ),
            const SizedBox(height: 16),

            TextField(
              controller: _yarnInputController,
              focusNode: _yarnFocusNode,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              textInputAction: TextInputAction.done,
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w600,
              ),
              decoration: InputDecoration(
                labelText: isCountToFactor
                    ? 'Nhập chỉ số sợi (vd: 39.2 hoặc 40/2)'
                    : 'Nhập hiệu số sợi (vd: 14.9)',
                hintText: isCountToFactor ? 'Ví dụ: 39.2' : 'Ví dụ: 14.9',
                errorText: _yarnErrorText,
                filled: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                suffixIcon: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (isCountToFactor &&
                        _yarnInputController.text.isNotEmpty &&
                        !_yarnInputController.text.contains('/'))
                      TextButton(
                        onPressed: _insertSlashForPlyYarn,
                        style: TextButton.styleFrom(
                          minimumSize: const Size(36, 36),
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                        ),
                        child: const Text(
                          '/',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    if (_yarnInputController.text.isNotEmpty)
                      IconButton(
                        icon: const Icon(Icons.clear_rounded),
                        tooltip: 'Xóa',
                        onPressed: () => _yarnInputController.clear(),
                      ),
                  ],
                ),
              ),
            ),

            if (isCountToFactor) ...[
              const SizedBox(height: 12),
              Text(
                'Chọn nhanh chỉ số phổ biến:',
                style: theme.textTheme.labelMedium?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _quickCounts.map((count) {
                  final isSelected = _yarnInputController.text.trim() == count;
                  return QuickValuePill(
                    label: count,
                    selected: isSelected,
                    activeGradient: AppTheme.formulaGradient,
                    onTap: () => _applyQuickCount(count),
                  );
                }).toList(),
              ),
            ],

            const SizedBox(height: 18),

            AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              width: double.infinity,
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                gradient:
                    _yarnResult != null ? AppTheme.formulaGradient : null,
                color: _yarnResult != null
                    ? null
                    : colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(18),
              ),
              child: _yarnResult == null
                  ? Column(
                      children: [
                        Icon(
                          Icons.functions_rounded,
                          size: 28,
                          color: colorScheme.onSurfaceVariant,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Nhập số ở trên để tính tự động',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isCountToFactor
                              ? 'HIỆU SỐ SỢI'
                              : 'CHỈ SỐ SỢI TƯƠNG ĐƯƠNG',
                          style: theme.textTheme.labelMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.8,
                            color: const Color(0xFFE0F2FE),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          crossAxisAlignment: WrapCrossAlignment.end,
                          spacing: 10,
                          children: [
                            Text(
                              _yarnResult!.formattedRounded,
                              style: theme.textTheme.displaySmall?.copyWith(
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.only(bottom: 6),
                              child: Text(
                                '(gốc: ${FormulaCalculator.formatClean(_yarnResult!.value, maxDecimals: 4)})',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: const Color(0xFFE0F2FE),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          _yarnResult!.expression,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: const Color(0xFFF0F9FF),
                          ),
                        ),
                        const SizedBox(height: 14),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            FilledButton.tonalIcon(
                              onPressed: () =>
                                  _copyText(_yarnResult!.formattedRounded),
                              style: FilledButton.styleFrom(
                                backgroundColor: Colors.white,
                                foregroundColor: AppTheme.primaryBlue,
                              ),
                              icon: const Icon(Icons.copy_rounded, size: 18),
                              label: const Text('Sao chép'),
                            ),
                            OutlinedButton.icon(
                              onPressed: _saveYarnHistory,
                              style: OutlinedButton.styleFrom(
                                foregroundColor: Colors.white,
                                side: const BorderSide(color: Colors.white70),
                              ),
                              icon: const Icon(
                                Icons.bookmark_add_outlined,
                                size: 18,
                              ),
                              label: const Text('Lưu lịch sử'),
                            ),
                          ],
                        ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDryingMoistureCard(ThemeData theme, ColorScheme colorScheme) {
    const moistureGradient = LinearGradient(
      colors: [Color(0xFF059669), Color(0xFF06B6D4)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    );

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: colorScheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    gradient: moistureGradient,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(
                    Icons.water_drop_rounded,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Tính độ ẩm sấy',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '(Trước sấy − Sau sấy) ÷ Sau sấy × 100',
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

            // Ô nhập Trước sấy
            TextField(
              controller: _beforeDryController,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              textInputAction: TextInputAction.next,
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w600,
              ),
              decoration: InputDecoration(
                labelText: 'Khối lượng trước sấy',
                hintText: 'Ví dụ: 108.5',
                prefixIcon: const Icon(Icons.scale_outlined),
                filled: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                suffixIcon: _beforeDryController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear_rounded),
                        onPressed: () => _beforeDryController.clear(),
                      )
                    : null,
              ),
            ),
            const SizedBox(height: 14),

            // Ô nhập Sau sấy
            TextField(
              controller: _afterDryController,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              textInputAction: TextInputAction.done,
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w600,
              ),
              decoration: InputDecoration(
                labelText: 'Khối lượng sau sấy',
                hintText: 'Ví dụ: 100',
                prefixIcon: const Icon(Icons.local_fire_department_outlined),
                errorText: _moistureErrorText,
                filled: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                suffixIcon: _afterDryController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear_rounded),
                        onPressed: () => _afterDryController.clear(),
                      )
                    : null,
              ),
            ),

            if (_beforeDryController.text.isNotEmpty ||
                _afterDryController.text.isNotEmpty) ...[
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: () {
                    _beforeDryController.clear();
                    _afterDryController.clear();
                  },
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  label: const Text('Nhập lại'),
                ),
              ),
            ] else
              const SizedBox(height: 18),

            // Kết quả độ ẩm sấy
            AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              width: double.infinity,
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                gradient: _moistureResult != null ? moistureGradient : null,
                color: _moistureResult != null
                    ? null
                    : colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(18),
              ),
              child: _moistureResult == null
                  ? Column(
                      children: [
                        Icon(
                          Icons.water_drop_outlined,
                          size: 28,
                          color: colorScheme.onSurfaceVariant,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Nhập khối lượng trước sấy và sau sấy để tính % độ ẩm',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'ĐỘ ẨM SẤY (%)',
                          style: theme.textTheme.labelMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.8,
                            color: const Color(0xFFD1FAE5),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          crossAxisAlignment: WrapCrossAlignment.end,
                          spacing: 10,
                          children: [
                            Text(
                              '${_moistureResult!.formattedPercent}%',
                              style: theme.textTheme.displaySmall?.copyWith(
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.only(bottom: 6),
                              child: Text(
                                '(làm tròn 1 số lẻ: ${_moistureResult!.formattedOneDecimal}%)',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: const Color(0xFFD1FAE5),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Lượng ẩm bay hơi: ${FormulaCalculator.formatClean(_moistureResult!.waterLoss, maxDecimals: 4)}',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: const Color(0xFFECFDF5),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _moistureResult!.expression,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: const Color(0xFFECFDF5),
                          ),
                        ),
                        const SizedBox(height: 14),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            FilledButton.tonalIcon(
                              onPressed: () => _copyText(
                                '${_moistureResult!.formattedPercent}%',
                              ),
                              style: FilledButton.styleFrom(
                                backgroundColor: Colors.white,
                                foregroundColor: const Color(0xFF047857),
                              ),
                              icon: const Icon(Icons.copy_rounded, size: 18),
                              label: const Text('Sao chép'),
                            ),
                            OutlinedButton.icon(
                              onPressed: _saveMoistureHistory,
                              style: OutlinedButton.styleFrom(
                                foregroundColor: Colors.white,
                                side: const BorderSide(color: Colors.white70),
                              ),
                              icon: const Icon(
                                Icons.bookmark_add_outlined,
                                size: 18,
                              ),
                              label: const Text('Lưu lịch sử'),
                            ),
                          ],
                        ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStandardDryWeightCard(ThemeData theme, ColorScheme colorScheme) {
    const dryWeightGradient = LinearGradient(
      colors: [Color(0xFF6366F1), Color(0xFF0EA5E9)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    );
    final isFromCount =
        _dryWeightMode == StandardDryWeightInputMode.fromYarnCount;

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: colorScheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    gradient: dryWeightGradient,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(
                    Icons.balance_rounded,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Trọng lượng khô tiêu chuẩn',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '(583.1 ÷ Chỉ số) ÷ 10.85 = Hiệu số sợi ÷ 10.85 (làm tròn 3 số lẻ)',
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

            // Chọn nhập từ Chỉ số hay trực tiếp Hiệu số sợi
            IosSegmentedSwitch<StandardDryWeightInputMode>(
              options: const [
                IosSegmentOption(
                  value: StandardDryWeightInputMode.fromYarnCount,
                  label: 'Từ Chỉ số',
                ),
                IosSegmentOption(
                  value: StandardDryWeightInputMode.fromYarnFactor,
                  label: 'Từ Hiệu số sợi',
                ),
              ],
              selectedValue: _dryWeightMode,
              activeGradient: dryWeightGradient,
              onChanged: (value) {
                setState(() {
                  _dryWeightMode = value;
                });
                _recalculateDryWeight();
              },
            ),
            const SizedBox(height: 16),

            TextField(
              controller: _dryWeightInputController,
              focusNode: _dryWeightFocusNode,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              textInputAction: TextInputAction.done,
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w600,
              ),
              decoration: InputDecoration(
                labelText: isFromCount
                    ? 'Nhập chỉ số sợi (vd: 39.2 hoặc 40/2)'
                    : 'Nhập hiệu số sợi (vd: 14.9)',
                hintText: isFromCount ? 'Ví dụ: 39.2' : 'Ví dụ: 14.9',
                errorText: _dryWeightErrorText,
                filled: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                suffixIcon: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (isFromCount &&
                        _dryWeightInputController.text.isNotEmpty &&
                        !_dryWeightInputController.text.contains('/'))
                      TextButton(
                        onPressed: _insertSlashForDryWeightPly,
                        style: TextButton.styleFrom(
                          minimumSize: const Size(36, 36),
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                        ),
                        child: const Text(
                          '/',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    if (_dryWeightInputController.text.isNotEmpty)
                      IconButton(
                        icon: const Icon(Icons.clear_rounded),
                        tooltip: 'Xóa',
                        onPressed: () => _dryWeightInputController.clear(),
                      ),
                  ],
                ),
              ),
            ),

            if (isFromCount) ...[
              const SizedBox(height: 12),
              Text(
                'Chọn nhanh chỉ số phổ biến:',
                style: theme.textTheme.labelMedium?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _quickCounts.map((count) {
                  final isSelected =
                      _dryWeightInputController.text.trim() == count;
                  return QuickValuePill(
                    label: count,
                    selected: isSelected,
                    activeGradient: dryWeightGradient,
                    onTap: () {
                      _dryWeightInputController.text = count;
                      _dryWeightInputController.selection =
                          TextSelection.fromPosition(
                        TextPosition(offset: count.length),
                      );
                      _recalculateDryWeight();
                    },
                  );
                }).toList(),
              ),
            ],

            const SizedBox(height: 18),

            AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              width: double.infinity,
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                gradient: _dryWeightResult != null ? dryWeightGradient : null,
                color: _dryWeightResult != null
                    ? null
                    : colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(18),
              ),
              child: _dryWeightResult == null
                  ? Column(
                      children: [
                        Icon(
                          Icons.balance_outlined,
                          size: 28,
                          color: colorScheme.onSurfaceVariant,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          isFromCount
                              ? 'Nhập chỉ số sợi để tính trọng lượng khô tiêu chuẩn'
                              : 'Nhập hiệu số sợi để tính trọng lượng khô tiêu chuẩn',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'TRỌNG LƯỢNG KHÔ TIÊU CHUẨN',
                          style: theme.textTheme.labelMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.8,
                            color: const Color(0xFFE0E7FF),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          crossAxisAlignment: WrapCrossAlignment.end,
                          spacing: 10,
                          children: [
                            Text(
                              _dryWeightResult!.formattedThreeDecimals,
                              style: theme.textTheme.displaySmall?.copyWith(
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.only(bottom: 6),
                              child: Text(
                                '(gốc: ${FormulaCalculator.formatClean(_dryWeightResult!.rawDryWeight, maxDecimals: 5)})',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: const Color(0xFFE0E7FF),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        if (isFromCount) ...[
                          Text(
                            'Hiệu số sợi: ${_dryWeightResult!.yarnFactorUsed.toStringAsFixed(1)} (gốc: ${FormulaCalculator.formatClean(_dryWeightResult!.rawYarnFactor, maxDecimals: 4)})',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 4),
                        ],
                        Text(
                          _dryWeightResult!.expression,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: const Color(0xFFEEF2FF),
                          ),
                        ),
                        if (isFromCount &&
                            _dryWeightResult!.formattedUnroundedIntermediate !=
                                _dryWeightResult!.formattedThreeDecimals) ...[
                          const SizedBox(height: 4),
                          Text(
                            'Nếu chia thẳng hiệu số gốc chưa làm tròn: ${_dryWeightResult!.formattedUnroundedIntermediate}',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: const Color(0xFFC7D2FE),
                            ),
                          ),
                        ],
                        const SizedBox(height: 14),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            FilledButton.tonalIcon(
                              onPressed: () => _copyText(
                                _dryWeightResult!.formattedThreeDecimals,
                              ),
                              style: FilledButton.styleFrom(
                                backgroundColor: Colors.white,
                                foregroundColor: const Color(0xFF4338CA),
                              ),
                              icon: const Icon(Icons.copy_rounded, size: 18),
                              label: const Text('Sao chép'),
                            ),
                            OutlinedButton.icon(
                              onPressed: _saveDryWeightHistory,
                              style: OutlinedButton.styleFrom(
                                foregroundColor: Colors.white,
                                side: const BorderSide(color: Colors.white70),
                              ),
                              icon: const Icon(
                                Icons.bookmark_add_outlined,
                                size: 18,
                              ),
                              label: const Text('Lưu lịch sử'),
                            ),
                          ],
                        ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCvbCard(ThemeData theme, ColorScheme colorScheme) {
    const cvbGradient = LinearGradient(
      colors: [Color(0xFFEC4899), Color(0xFF8B5CF6)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    );

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: colorScheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    gradient: cvbGradient,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(
                    Icons.analytics_rounded,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Tính CVb (%) — 10 mẫu',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'CVb = (Độ lệch chuẩn S ÷ Trung bình) × 100',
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

            // Chọn chuẩn chia n-1 (mẫu KCS) hay chia n (tổng thể)
            IosSegmentedSwitch<CvbStdDevMode>(
              options: const [
                IosSegmentOption(
                  value: CvbStdDevMode.sample,
                  label: 'Chuẩn KCS (n - 1)',
                ),
                IosSegmentOption(
                  value: CvbStdDevMode.population,
                  label: 'Tổng thể (n)',
                ),
              ],
              selectedValue: _cvbMode,
              activeGradient: cvbGradient,
              onChanged: (value) {
                setState(() {
                  _cvbMode = value;
                });
                _recalculateCvb();
              },
            ),
            const SizedBox(height: 14),

            // Thanh trạng thái số ô đã nhập + nút xóa nhanh 10 ô
            Row(
              children: [
                Flexible(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: const Color.fromRGBO(236, 72, 153, 0.12),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      'Đã nhập: $_cvbFilledCount / 10 mẫu',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppTheme.pinkAccent,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
                const Spacer(),
                if (_cvbFilledCount > 0 || _cvbErrorText != null)
                  TextButton.icon(
                    onPressed: _clearAllCvbInputs,
                    icon: const Icon(Icons.refresh_rounded, size: 18),
                    label: const Text('Xóa 10 ô'),
                  ),
              ],
            ),
            const SizedBox(height: 10),

            // Lưới 10 ô nhập liệu (5 hàng x 2 cột)
            for (var row = 0; row < 5; row++) ...[
              Row(
                children: [
                  Expanded(
                    child: _buildCvbSampleField(row * 2),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _buildCvbSampleField(row * 2 + 1),
                  ),
                ],
              ),
              if (row < 4) const SizedBox(height: 10),
            ],

            if (_cvbErrorText != null) ...[
              const SizedBox(height: 10),
              Text(
                _cvbErrorText!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colorScheme.error,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],

            const SizedBox(height: 18),

            // Khung kết quả CVb (%)
            AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              width: double.infinity,
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                gradient: _cvbResult != null ? cvbGradient : null,
                color: _cvbResult != null
                    ? null
                    : colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(18),
              ),
              child: _cvbResult == null
                  ? Column(
                      children: [
                        Icon(
                          Icons.analytics_outlined,
                          size: 28,
                          color: colorScheme.onSurfaceVariant,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Nhập tối thiểu 2 ô (chuẩn là đủ 10 ô) để tự động tính CVb (%)',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                'HỆ SỐ BIẾN THIÊN CVb (%)',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.labelMedium?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.8,
                                  color: const Color(0xFFFCE7F3),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: const Color.fromRGBO(255, 255, 255, 0.2),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                '${_cvbResult!.count} mẫu',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '${_cvbResult!.formattedCvb}%',
                          style: theme.textTheme.displaySmall?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 12),

                        // 4 thông số phụ KCS: Trung bình, Độ lệch chuẩn S, Max, Min
                        Row(
                          children: [
                            Expanded(
                              child: _CvbMiniStat(
                                label: 'Trung bình',
                                value: _cvbResult!.formattedMean,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _CvbMiniStat(
                                label: 'Độ lệch (S)',
                                value: _cvbResult!.formattedStdDev,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: _CvbMiniStat(
                                label: 'Lớn nhất (Max)',
                                value: FormulaCalculator.formatClean(
                                  _cvbResult!.maxValue,
                                  maxDecimals: 4,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _CvbMiniStat(
                                label: 'Nhỏ nhất (Min)',
                                value: FormulaCalculator.formatClean(
                                  _cvbResult!.minValue,
                                  maxDecimals: 4,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Text(
                          _cvbResult!.expression,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: const Color(0xFFFDF2F8),
                          ),
                        ),
                        const SizedBox(height: 14),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            FilledButton.tonalIcon(
                              onPressed: () => _copyText(
                                'CVb=${_cvbResult!.formattedCvb}% | TB=${_cvbResult!.formattedMean} | S=${_cvbResult!.formattedStdDev}',
                              ),
                              style: FilledButton.styleFrom(
                                backgroundColor: Colors.white,
                                foregroundColor: const Color(0xFFBE185D),
                              ),
                              icon: const Icon(Icons.copy_rounded, size: 18),
                              label: const Text('Sao chép'),
                            ),
                            OutlinedButton.icon(
                              onPressed: _saveCvbHistory,
                              style: OutlinedButton.styleFrom(
                                foregroundColor: Colors.white,
                                side: const BorderSide(color: Colors.white70),
                              ),
                              icon: const Icon(
                                Icons.bookmark_add_outlined,
                                size: 18,
                              ),
                              label: const Text('Lưu lịch sử'),
                            ),
                          ],
                        ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCvbSampleField(int index) {
    final controller = _cvbControllers[index];
    return TextField(
      key: ValueKey('cvb_sample_$index'),
      controller: controller,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      textInputAction: index < 9 ? TextInputAction.next : TextInputAction.done,
      style: const TextStyle(fontWeight: FontWeight.w600),
      decoration: InputDecoration(
        labelText: 'Mẫu ${index + 1}',
        isDense: true,
        filled: true,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 12,
        ),
      ),
    );
  }
}

class _CvbMiniStat extends StatelessWidget {
  final String label;
  final String value;

  const _CvbMiniStat({
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: const Color.fromRGBO(255, 255, 255, 0.16),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              color: Color(0xFFFCE7F3),
              fontSize: 11,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
