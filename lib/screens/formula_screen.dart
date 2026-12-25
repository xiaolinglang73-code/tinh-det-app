import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../models/calculation_history.dart';
import '../models/formula_definition.dart';
import '../services/calculation_history_storage.dart';
import '../services/formula_calculator.dart';
import '../theme/app_theme.dart';
import '../widgets/app_surface.dart';
import '../widgets/modern_controls.dart';
import '../widgets/motion.dart';
import '../widgets/rework_cotton_table_card.dart';
import '../widgets/standard_yarn_table_card.dart';
import '../widgets/vivid.dart';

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
  WeightDeviationBasis _devBasis = WeightDeviationBasis.yarnCount;
  final TextEditingController _devCountController = TextEditingController();
  final TextEditingController _devStdDryController = TextEditingController();
  final TextEditingController _devSixSpindlesController =
      TextEditingController();
  int _devSpindleCount = kDefaultSpindlesCount;
  String? _devPreviewText;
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
  bool _historyLoaded = false;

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
    _devStdDryController.addListener(_recalculateWeightDeviation);
    _devSixSpindlesController.addListener(_recalculateWeightDeviation);
    _coreCountController.addListener(_recalculateCoreYarnFactor);
    _coreDenierController.addListener(_recalculateCoreYarnFactor);
    _coreDraftController.addListener(_recalculateCoreYarnFactor);
    // Thẻ TL chênh lệch (chế độ Sợi lõi) dùng chung 3 ô nhập của thẻ Hiệu số sợi lõi.
    _coreCountController.addListener(_recalculateWeightDeviation);
    _coreDenierController.addListener(_recalculateWeightDeviation);
    _coreDraftController.addListener(_recalculateWeightDeviation);
    _loadSavedHistory();
  }

  Future<void> _loadSavedHistory() async {
    final List<CalculationHistoryItem> saved;
    try {
      saved = await CalculationHistoryStorage.instance.loadAll();
    } catch (_) {
      return; // Lần lưu tới sẽ đọc lại trước khi ghi.
    }
    if (!mounted) return;
    setState(() {
      _historyLoaded = true;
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
    _devStdDryController.removeListener(_recalculateWeightDeviation);
    _coreCountController.removeListener(_recalculateWeightDeviation);
    _coreDenierController.removeListener(_recalculateWeightDeviation);
    _coreDraftController.removeListener(_recalculateWeightDeviation);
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
    _devStdDryController.dispose();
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
    final weightRaw = _devSixSpindlesController.text.trim();

    double? standardDry;
    String? preview;
    String? basisError;

    switch (_devBasis) {
      case WeightDeviationBasis.yarnCount:
        final raw = _devCountController.text.trim();
        final std = FormulaCalculator.calculateStandardDryWeight(
          rawInput: raw,
          inputMode: StandardDryWeightInputMode.fromYarnCount,
        );
        if (std != null) {
          standardDry = std.roundedDryWeight;
          preview =
              'Hiệu số sợi: ${std.yarnFactorUsed.toStringAsFixed(1)}   •   TL khô chuẩn: ${std.formattedThreeDecimals}';
        } else if (raw.isNotEmpty) {
          basisError = 'Chỉ số sợi không hợp lệ';
        }
      case WeightDeviationBasis.standardDryWeight:
        final raw = _devStdDryController.text.trim();
        standardDry = FormulaCalculator.parseInput(raw, allowPlySyntax: false)
            ?.effectiveValue;
        if (standardDry == null && raw.isNotEmpty) {
          basisError = 'Trọng lượng khô tiêu chuẩn không hợp lệ';
        }
      case WeightDeviationBasis.coreYarnFactor:
        final inputs = [
          _coreCountController.text.trim(),
          _coreDenierController.text.trim(),
          _coreDraftController.text.trim(),
        ];
        final core = FormulaCalculator.calculateCoreYarnFactor(
          rawYarnCount: inputs[0],
          rawCoreDenier: inputs[1],
          rawCoreDraftRatio: inputs[2],
        );
        if (core != null) {
          standardDry = core.standardDryWeight;
          preview =
              'Hiệu số BQ: ${core.formattedAverageFactor}   •   Hệ số chia: ${core.formattedMoistureDivisor}   •   TL khô chuẩn: ${core.formattedStandardDryWeight}';
        } else if (inputs.every((v) => v.isNotEmpty)) {
          basisError = 'Chỉ số sợi, Trọng lượng lõi (D) và Bội số lõi phải > 0';
        }
    }

    WeightDeviationResult? calc;
    var error = basisError;
    if (standardDry != null && weightRaw.isNotEmpty) {
      calc = FormulaCalculator.calculateWeightDeviationFromStandard(
        standardDryWeight: standardDry,
        rawSpindlesWeight: weightRaw,
        spindleCount: _devSpindleCount,
      );
      if (calc == null) {
        error =
            'Vui lòng nhập trọng lượng $_devSpindleCount cọc 100m và TL khô chuẩn > 0';
      }
    }

    setState(() {
      _devPreviewText = preview;
      _devResult = calc;
      _devErrorText = error;
    });
  }

  String get _devBasisSummary => switch (_devBasis) {
        WeightDeviationBasis.yarnCount =>
          'Chỉ số: ${_devCountController.text.trim()}',
        WeightDeviationBasis.standardDryWeight =>
          'TL khô chuẩn: ${_devStdDryController.text.trim()}',
        WeightDeviationBasis.coreYarnFactor =>
          'Sợi lõi CS: ${_coreCountController.text.trim()}, ${_coreDenierController.text.trim()}D, BS: ${_coreDraftController.text.trim()}',
      };

  void _saveWeightDeviationHistory() {
    final result = _devResult;
    if (result == null) return;

    _addHistory(
      CalculationHistoryItem(
        formulaTitle: 'TL chênh lệch (${result.spindleCount} cọc)',
        inputSummary:
            '$_devBasisSummary | ${result.spindleCount} cọc 100m: ${FormulaCalculator.formatClean(result.totalSpindlesWeight, maxDecimals: 3)}',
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

  Future<void> _addHistory(CalculationHistoryItem item) async {
    HapticFeedback.lightImpact();
    if (!_historyLoaded) {
      await _loadSavedHistory();
      if (!mounted) return;
      if (!_historyLoaded) {
        _showHistorySaveError();
        return;
      }
    }
    setState(() {
      _history.insert(0, item);
      if (_history.length > CalculationHistoryStorage.maxItems) {
        _history.removeLast();
      }
    });
    try {
      await CalculationHistoryStorage.instance.saveAll(_history);
    } catch (_) {
      if (mounted) _showHistorySaveError();
      return;
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Đã lưu vào lịch sử tính gần đây'),
        behavior: SnackBarBehavior.floating,
        duration: Duration(seconds: 1),
      ),
    );
  }

  void _showHistorySaveError() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Chưa lưu được lịch sử. Kiểm tra dung lượng trống của máy.',
        ),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _clearHistory() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Xóa hết lịch sử tính?'),
        content: Text('${_history.length} phép tính đã lưu sẽ bị xóa.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(dialogContext).colorScheme.error,
              foregroundColor: Theme.of(dialogContext).colorScheme.onError,
            ),
            child: const Text('Xóa'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await CalculationHistoryStorage.instance.saveAll(const []);
      if (mounted) setState(_history.clear);
    } catch (_) {
      if (mounted) _showHistorySaveError();
    }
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
    String two(int v) => v.toString().padLeft(2, '0');
    final time = '${two(dt.hour)}:${two(dt.minute)}';
    final now = DateTime.now();
    final isToday =
        dt.year == now.year && dt.month == now.month && dt.day == now.day;
    return isToday ? time : '${two(dt.day)}/${two(dt.month)} $time';
  }

  Future<void> openFormulaPicker() async {
    FocusScope.of(context).unfocus();
    final picked = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _FormulaPickerSheet(selectedId: widget.selectedFormulaId),
    );
    if (picked != null && mounted) widget.onSelectFormula?.call(picked);
  }

  /// Kết quả đưa lên khối đầu trang; `null` với các bảng tra.
  _FormulaHeroData? _heroData(String id) {
    String clean(double v, int decimals) =>
        FormulaCalculator.formatClean(v, maxDecimals: decimals);

    switch (id) {
      case FormulaDefinition.reworkCottonTableId:
      case FormulaDefinition.standardYarnTableId:
        return null;
      case FormulaDefinition.weightDeviationId:
        final r = _devResult;
        return _FormulaHeroData(
          value: r == null ? null : '${r.formatSignedPercent()}%',
          note: r == null
              ? 'Nhập ${_devBasisInputLabel()} và trọng lượng $_devSpindleCount cọc'
              : 'Thực tế ${r.formattedActualDry3}   TL khô chuẩn ${r.formattedStandardDry3}',
          gaugePercent: r?.deviationPercent,
          showGauge: true,
        );
      case FormulaDefinition.coreYarnFactorId:
        final r = _coreResult;
        return _FormulaHeroData(
          value: r?.formattedAverageFactor,
          note: r == null
              ? 'Nhập chỉ số sợi, trọng lượng lõi và bội số lõi'
              : 'Hiệu số bình quân = ${r.formattedCoreFactor} + ${r.formattedFiberFactor}',
          second: r == null
              ? null
              : ('TL khô tiêu chuẩn', r.formattedStandardDryWeight),
        );
      case FormulaDefinition.dryingMoistureId:
        final r = _moistureResult;
        return _FormulaHeroData(
          value: r == null ? null : '${r.formattedPercent}%',
          note: r == null
              ? 'Nhập khối lượng trước sấy và sau sấy'
              : 'Làm tròn 1 số lẻ: ${r.formattedOneDecimal}%',
        );
      case FormulaDefinition.standardDryWeightId:
        final r = _dryWeightResult;
        return _FormulaHeroData(
          value: r?.formattedThreeDecimals,
          note: r == null
              ? 'Nhập chỉ số hoặc hiệu số sợi'
              : 'Chưa làm tròn: ${clean(r.rawDryWeight, 5)}',
        );
      case FormulaDefinition.cvbId:
        final r = _cvbResult;
        return _FormulaHeroData(
          value: r == null ? null : '${r.formattedCvb}%',
          note: r == null ? 'Nhập ít nhất 2 mẫu' : 'Tính từ ${r.count} mẫu',
        );
      case FormulaDefinition.flatPulleyId:
        final r = _pulleyResult;
        return _FormulaHeroData(
          value: r?.formattedMain,
          note: r == null
              ? 'Nhập tốc độ và độ xoắn'
              : 'Hệ số ${r.factor.divisor}, chưa làm tròn: ${clean(r.rawValue, 4)}',
        );
      default:
        final r = _yarnResult;
        return _FormulaHeroData(
          value: r?.formattedRounded,
          note: r == null
              ? (_direction == YarnFactorDirection.countToFactor
                  ? 'Nhập chỉ số sợi'
                  : 'Nhập hiệu số sợi')
              : 'Chưa làm tròn: ${clean(r.value, 4)}',
        );
    }
  }

  Widget _buildFormulaBody(String id, ThemeData theme, ColorScheme scheme) {
    return switch (id) {
      FormulaDefinition.coreYarnFactorId =>
        _buildCoreYarnFactorCard(theme, scheme),
      FormulaDefinition.dryingMoistureId =>
        _buildDryingMoistureCard(theme, scheme),
      FormulaDefinition.standardDryWeightId =>
        _buildStandardDryWeightCard(theme, scheme),
      FormulaDefinition.weightDeviationId =>
        _buildWeightDeviationCard(theme, scheme),
      FormulaDefinition.cvbId => _buildCvbCard(theme, scheme),
      FormulaDefinition.flatPulleyId => _buildFlatPulleyCard(theme, scheme),
      FormulaDefinition.reworkCottonTableId => const ReworkCottonTableCard(),
      FormulaDefinition.standardYarnTableId => const StandardYarnTableCard(),
      _ => _buildYarnFactorCard(theme, scheme),
    };
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final id = widget.selectedFormulaId;
    final formula = FormulaDefinition.catalog.firstWhere(
      (f) => f.id == id,
      orElse: () => FormulaDefinition.catalog.first,
    );

    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: Column(
          children: [
            _FormulaHero(
              formula: formula,
              data: _heroData(id),
              onChangeFormula: openFormulaPicker,
            ),
            Expanded(
              child: ListView(
                key: ValueKey('formula_body_$id'),
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: EdgeInsets.fromLTRB(
                  20,
                  18,
                  20,
                  24 + MediaQuery.paddingOf(context).bottom,
                ),
                children: [
                  _buildFormulaBody(id, theme, theme.colorScheme),
                  if (_history.isNotEmpty) ..._buildHistory(theme),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildHistory(ThemeData theme) {
    final isDark = theme.brightness == Brightness.dark;
    return [
      const SizedBox(height: 22),
      Row(
        children: [
          Expanded(
            child: Text('Đã lưu gần đây', style: theme.textTheme.titleLarge),
          ),
          TextButton(
            onPressed: _clearHistory,
            child: const Text('Xóa hết'),
          ),
        ],
      ),
      for (final item in _history)
        Container(
          padding: const EdgeInsets.symmetric(vertical: 11),
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: AppTheme.lineOf(isDark))),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(item.resultSummary, style: theme.textTheme.titleSmall),
                    const SizedBox(height: 2),
                    Text(
                      '${item.formulaTitle}\n${item.inputSummary}',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Text(
                _formatTime(item.timestamp),
                style: theme.textTheme.bodySmall,
              ),
            ],
          ),
        ),
    ];
  }

  void _updateUi(VoidCallback fn) => setState(fn);
}
