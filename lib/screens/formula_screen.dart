import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../models/calculation_history.dart';
import '../models/formula_definition.dart';
import '../services/calculation_history_storage.dart';
import '../services/formula_calculator.dart';
import '../theme/app_theme.dart';
import '../widgets/liquid_glass.dart';
import '../widgets/modern_controls.dart';
import '../widgets/rework_cotton_table_card.dart';
import '../widgets/standard_yarn_table_card.dart';

part 'formulas/formula_shared_widgets.dart';
part 'formulas/yarn_and_drying_cards.dart';
part 'formulas/cvb_pulley_deviation_cards.dart';
part 'formulas/core_yarn_factor_card.dart';

class FormulaScreen extends StatefulWidget {
  final String selectedFormulaId;
  final ValueChanged<String>? onSelectFormula;

  const FormulaScreen({
    super.key,
    this.selectedFormulaId = FormulaDefinition.yarnFactorId,
    this.onSelectFormula,
  });

  @override
  State<FormulaScreen> createState() => FormulaScreenState();
}

class FormulaScreenState extends State<FormulaScreen> {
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

  // Bộ điều khiển công thức 5: Tính Curoa dẹt
  final TextEditingController _pulleySpeedController = TextEditingController();
  final TextEditingController _pulleyTwistController = TextEditingController();
  FlatPulleyFactor _pulleyFactor = FlatPulleyFactor.factor25;
  FlatPulleyResult? _pulleyResult;
  String? _pulleyErrorText;

  // Bộ điều khiển công thức 6: Trọng lượng chênh lệch (%)
  final TextEditingController _devCountController = TextEditingController();
  final TextEditingController _devSixSpindlesController =
      TextEditingController();
  int _devSpindleCount = kDefaultSpindlesCount;
  StandardDryWeightResult? _devPreviewStd;
  WeightDeviationResult? _devResult;
  String? _devErrorText;

  // Bộ điều khiển công thức 7: Hiệu số sợi lõi (Sheet1 & Sheet2)
  final TextEditingController _coreCountController = TextEditingController();
  final TextEditingController _coreDenierController = TextEditingController();
  final TextEditingController _coreDraftController = TextEditingController();
  CoreYarnFactorResult? _coreResult;
  String? _coreErrorText;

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
    _pulleySpeedController.addListener(_recalculatePulley);
    _pulleyTwistController.addListener(_recalculatePulley);
    _devCountController.addListener(_recalculateWeightDeviation);
    _devSixSpindlesController.addListener(_recalculateWeightDeviation);
    _coreCountController.addListener(_recalculateCoreYarnFactor);
    _coreDenierController.addListener(_recalculateCoreYarnFactor);
    _coreDraftController.addListener(_recalculateCoreYarnFactor);
    _loadSavedHistory();
  }

  Future<void> _loadSavedHistory() async {
    final saved = await CalculationHistoryStorage.instance.loadAll();
    if (!mounted) return;
    setState(() {
      _history
        ..clear()
        ..addAll(saved);
    });
  }

  /// Tải lại lịch sử phép tính sau khi khôi phục dữ liệu từ bản sao lưu `.zip`.
  Future<void> reloadHistory() => _loadSavedHistory();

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
    _pulleySpeedController.removeListener(_recalculatePulley);
    _pulleyTwistController.removeListener(_recalculatePulley);
    _devCountController.removeListener(_recalculateWeightDeviation);
    _devSixSpindlesController.removeListener(_recalculateWeightDeviation);
    _coreCountController.removeListener(_recalculateCoreYarnFactor);
    _coreDenierController.removeListener(_recalculateCoreYarnFactor);
    _coreDraftController.removeListener(_recalculateCoreYarnFactor);
    _yarnInputController.dispose();
    _yarnFocusNode.dispose();
    _beforeDryController.dispose();
    _afterDryController.dispose();
    _dryWeightInputController.dispose();
    _dryWeightFocusNode.dispose();
    _pulleySpeedController.dispose();
    _pulleyTwistController.dispose();
    _devCountController.dispose();
    _devSixSpindlesController.dispose();
    _coreCountController.dispose();
    _coreDenierController.dispose();
    _coreDraftController.dispose();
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

  void _recalculatePulley() {
    final speedRaw = _pulleySpeedController.text.trim();
    final twistRaw = _pulleyTwistController.text.trim();

    if (speedRaw.isEmpty || twistRaw.isEmpty) {
      setState(() {
        _pulleyResult = null;
        _pulleyErrorText = null;
      });
      return;
    }

    final calc = FormulaCalculator.calculateFlatPulley(
      rawSpeed: speedRaw,
      factor: _pulleyFactor,
      rawTwist: twistRaw,
    );

    setState(() {
      if (calc == null) {
        _pulleyResult = null;
        _pulleyErrorText = 'Vui lòng nhập Tốc độ và Độ xoắn là số lớn hơn 0';
      } else {
        _pulleyResult = calc;
        _pulleyErrorText = null;
      }
    });
  }

  void _savePulleyHistory() {
    final result = _pulleyResult;
    if (result == null) return;

    _addHistory(
      CalculationHistoryItem(
        formulaTitle: 'Curoa dẹt (÷${result.factor.divisor})',
        inputSummary:
            'Tốc độ: ${FormulaCalculator.formatClean(result.speed, maxDecimals: 2)} | Xoắn: ${FormulaCalculator.formatClean(result.twist, maxDecimals: 3)}',
        resultSummary: 'Curoa = ${result.formattedMain}',
        expression: result.expression,
        timestamp: DateTime.now(),
      ),
    );
  }

  void _recalculateWeightDeviation() {
    final countRaw = _devCountController.text.trim();
    final sixRaw = _devSixSpindlesController.text.trim();

    final stdPreview = countRaw.isEmpty
        ? null
        : FormulaCalculator.calculateStandardDryWeight(
            rawInput: countRaw,
            inputMode: StandardDryWeightInputMode.fromYarnCount,
          );

    if (countRaw.isEmpty || sixRaw.isEmpty) {
      setState(() {
        _devPreviewStd = stdPreview;
        _devResult = null;
        _devErrorText = (countRaw.isNotEmpty && stdPreview == null)
            ? 'Chỉ số sợi không hợp lệ'
            : null;
      });
      return;
    }

    final calc = FormulaCalculator.calculateWeightDeviation(
      rawYarnCount: countRaw,
      rawSixSpindlesWeight: sixRaw,
      spindleCount: _devSpindleCount,
    );

    setState(() {
      _devPreviewStd = stdPreview;
      if (calc == null) {
        _devResult = null;
        _devErrorText =
            'Vui lòng nhập Chỉ số sợi và trọng lượng $_devSpindleCount cọc 100m > 0';
      } else {
        _devResult = calc;
        _devErrorText = null;
      }
    });
  }

  void _saveWeightDeviationHistory() {
    final result = _devResult;
    if (result == null) return;

    _addHistory(
      CalculationHistoryItem(
        formulaTitle: 'TL chênh lệch (${result.spindleCount} cọc)',
        inputSummary:
            'Chỉ số: ${_devCountController.text.trim()} | ${result.spindleCount} cọc 100m: ${FormulaCalculator.formatClean(result.totalSpindlesWeight, maxDecimals: 3)}',
        resultSummary: 'Chênh lệch = ${result.formatSignedPercent()}%',
        expression: result.expression,
        timestamp: DateTime.now(),
      ),
    );
  }

  void _recalculateCoreYarnFactor() {
    final countRaw = _coreCountController.text.trim();
    final denierRaw = _coreDenierController.text.trim();
    final draftRaw = _coreDraftController.text.trim();

    if (countRaw.isEmpty || denierRaw.isEmpty || draftRaw.isEmpty) {
      setState(() {
        _coreResult = null;
        _coreErrorText = null;
      });
      return;
    }

    final calc = FormulaCalculator.calculateCoreYarnFactor(
      rawYarnCount: countRaw,
      rawCoreDenier: denierRaw,
      rawCoreDraftRatio: draftRaw,
    );

    setState(() {
      if (calc == null) {
        _coreResult = null;
        _coreErrorText =
            'Vui lòng nhập Chỉ số sợi, Trọng lượng lõi (D) và Bội số lõi > 0';
      } else {
        _coreResult = calc;
        _coreErrorText = null;
      }
    });
  }

  void _saveCoreYarnHistory() {
    final result = _coreResult;
    if (result == null) return;

    _addHistory(
      CalculationHistoryItem(
        formulaTitle: 'Hiệu số sợi lõi',
        inputSummary:
            'CS: ${_coreCountController.text.trim()} | Lõi: ${FormulaCalculator.formatClean(result.coreDenier, maxDecimals: 1)}D | BS: ${FormulaCalculator.formatClean(result.coreDraftRatio, maxDecimals: 2)}',
        resultSummary:
            'HS BQ = ${result.formattedAverageFactor} | TT TL khô = ${result.formattedStandardDryWeight}',
        expression: result.expression,
        timestamp: DateTime.now(),
      ),
    );
  }

  Future<void> _openCoreDraftLookupSheet() async {
    final initialDenier =
        _coreDenierController.text.trim() == '70' ? 70 : 40;
    final picked = await showModalBottomSheet<CoreDraftTableRow>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _CoreDraftLookupModal(initialDenier: initialDenier),
    );
    if (picked == null || !mounted) return;
    HapticFeedback.selectionClick();
    _coreDenierController.text = '${picked.denier}';
    _coreDraftController.text = picked.formattedDraftRatio;
    _recalculateCoreYarnFactor();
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
    HapticFeedback.selectionClick();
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
    HapticFeedback.lightImpact();
    setState(() {
      _history.insert(0, item);
      if (_history.length > CalculationHistoryStorage.maxItems) {
        _history.removeLast();
      }
    });
    CalculationHistoryStorage.instance.saveAll(_history);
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
    final isKeyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 40;

    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          title: const Text('Công thức dệt'),
          centerTitle: false,
        ),
        body: Stack(
          children: [
            ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 108),
          children: [
            // Thanh chọn nhanh gọn các công thức: hiển thị đầy đủ không cần lướt ngang
            Wrap(
              spacing: 7,
              runSpacing: 7,
              children: FormulaDefinition.catalog.map((formula) {
                final isSelected = formula.id == selectedId;
                final isDark = theme.brightness == Brightness.dark;
                final activeGrad = formula.activeGradient;
                final rawAccent = activeGrad.colors.first;
                final accent = isDark
                    ? Color.lerp(rawAccent, Colors.white, 0.25)!
                    : rawAccent;

                return GestureDetector(
                  onTap: () {
                    HapticFeedback.selectionClick();
                    widget.onSelectFormula?.call(formula.id);
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 190),
                    curve: Curves.easeOutCubic,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      gradient: isSelected ? activeGrad : null,
                      color: isSelected
                          ? null
                          : (isDark
                                ? const Color.fromRGBO(255, 255, 255, 0.08)
                                : Colors.white.withValues(alpha: 0.72)),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: isSelected
                            ? const Color.fromRGBO(255, 255, 255, 0.36)
                            : (isDark
                                  ? const Color.fromRGBO(255, 255, 255, 0.14)
                                  : const Color.fromRGBO(255, 255, 255, 0.92)),
                        width: 0.9,
                      ),
                      boxShadow: isSelected
                          ? [
                              BoxShadow(
                                color: rawAccent.withValues(alpha: 0.26),
                                blurRadius: 10,
                                offset: const Offset(0, 3),
                              ),
                            ]
                          : null,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          formula.icon,
                          size: 15,
                          color: isSelected ? Colors.white : accent,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          formula.shortTitle,
                          style: TextStyle(
                            fontSize: 12.5,
                            letterSpacing: -0.15,
                            fontWeight: FontWeight.w600,
                            color: isSelected
                                ? Colors.white
                                : (isDark
                                      ? AppTheme.iosLabelDark
                                      : AppTheme.iosLabelLight),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 14),

            // Hiển thị thẻ công thức đang chọn với hiệu ứng trượt & hiện mượt
            TweenAnimationBuilder<double>(
              key: ValueKey(selectedId),
              tween: Tween(begin: 0.0, end: 1.0),
              duration: const Duration(milliseconds: 170),
              curve: Curves.easeOutCubic,
              builder: (context, value, child) {
                return Opacity(
                  opacity: 0.45 + 0.55 * value,
                  child: Transform.translate(
                    offset: Offset(0, 6 * (1 - value)),
                    child: child,
                  ),
                );
              },
              child: switch (selectedId) {
                FormulaDefinition.coreYarnFactorId =>
                  _buildCoreYarnFactorCard(theme, colorScheme),
                FormulaDefinition.dryingMoistureId =>
                  _buildDryingMoistureCard(theme, colorScheme),
                FormulaDefinition.standardDryWeightId =>
                  _buildStandardDryWeightCard(theme, colorScheme),
                FormulaDefinition.weightDeviationId =>
                  _buildWeightDeviationCard(theme, colorScheme),
                FormulaDefinition.cvbId =>
                  _buildCvbCard(theme, colorScheme),
                FormulaDefinition.flatPulleyId =>
                  _buildFlatPulleyCard(theme, colorScheme),
                FormulaDefinition.reworkCottonTableId =>
                  const ReworkCottonTableCard(),
                FormulaDefinition.standardYarnTableId =>
                  const StandardYarnTableCard(),
                _ => _buildYarnFactorCard(theme, colorScheme),
              },
            ),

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
                      CalculationHistoryStorage.instance.saveAll(const []);
                    },
                    child: const Text('Xóa hết'),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              ..._history.map(
                (item) => LiquidGlassSurface(
                  borderRadius: 16,
                  margin: const EdgeInsets.only(bottom: 8),
                  boxShadow: const [],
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
            if (isKeyboardOpen)
              Positioned(
                right: 14,
                bottom: 10,
                child: GradientPillButton(
                  label: 'Xong',
                  icon: Icons.keyboard_hide_rounded,
                  gradient: AppTheme.brandGradient,
                  compact: true,
                  onPressed: () => FocusScope.of(context).unfocus(),
                ),
              ),
          ],
        ),
      ),
    );
  }


  void _updateUi(VoidCallback fn) => setState(fn);
}
