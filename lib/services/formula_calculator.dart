import 'dart:math' as math;

/// Hằng số tính hiệu số sợi (Tex = 583.1 / Chỉ số Ne).
const double kYarnFactorConstant = 583.1;

/// Hằng số chia để tính trọng lượng khô tiêu chuẩn (Hiệu số sợi / 10.85).
const double kStandardDryWeightDivisor = 10.85;

enum StandardDryWeightInputMode {
  /// Nhập Chỉ số -> Tính Hiệu số sợi (làm tròn 1 số lẻ) -> chia 10.85
  fromYarnCount,

  /// Nhập trực tiếp Hiệu số sợi -> chia 10.85
  fromYarnFactor,
}

enum CvbStdDevMode {
  /// Độ lệch chuẩn mẫu (chia n - 1, chuẩn STDEV.S / Uster / KCS)
  sample,

  /// Độ lệch chuẩn tổng thể (chia n, chuẩn STDEV.P)
  population,
}

enum YarnFactorDirection {
  /// Nhập Chỉ số -> Tính Hiệu số sợi = 583.1 / Chỉ số
  countToFactor,

  /// Nhập Hiệu số sợi -> Tính ngược Chỉ số = 583.1 / Hiệu số sợi
  factorToCount,
}

class ParsedYarnInput {
  final double effectiveValue;
  final bool isPlyYarn;
  final double? baseCount;
  final int? plyCount;

  const ParsedYarnInput({
    required this.effectiveValue,
    this.isPlyYarn = false,
    this.baseCount,
    this.plyCount,
  });
}

class YarnFactorResult {
  final YarnFactorDirection direction;
  final ParsedYarnInput input;

  /// Giá trị gốc chính xác trước khi làm tròn (vd: 14.875)
  final double value;

  /// Giá trị đã làm tròn 1 chữ số thập phân theo quy tắc >= 5 lên, < 5 giữ nguyên (vd: 14.9)
  final double roundedValue;
  final String expression;

  const YarnFactorResult({
    required this.direction,
    required this.input,
    required this.value,
    required this.roundedValue,
    required this.expression,
  });

  /// Chuỗi kết quả hiển thị chính (1 chữ số thập phân, vd: 14.9)
  String get formattedRounded => FormulaCalculator.formatOneDecimal(roundedValue);
}

class DryingMoistureResult {
  final double beforeDry;
  final double afterDry;

  /// Lượng nước / ẩm bay hơi = Trước sấy - Sau sấy
  final double waterLoss;

  /// Độ ẩm sấy (%) gốc = ((Trước sấy - Sau sấy) / Sau sấy) * 100
  final double moisturePercent;

  /// Độ ẩm sấy (%) làm tròn 1 chữ số thập phân (half-up)
  final double roundedPercent;
  final String expression;

  const DryingMoistureResult({
    required this.beforeDry,
    required this.afterDry,
    required this.waterLoss,
    required this.moisturePercent,
    required this.roundedPercent,
    required this.expression,
  });

  String get formattedPercent =>
      FormulaCalculator.formatClean(moisturePercent, maxDecimals: 2);

  String get formattedOneDecimal =>
      FormulaCalculator.formatOneDecimal(roundedPercent);
}

class StandardDryWeightResult {
  final StandardDryWeightInputMode inputMode;
  final ParsedYarnInput input;

  /// Hiệu số sợi dùng để chia cho 10.85 (nếu nhập Chỉ số thì là hiệu số đã làm tròn 1 số lẻ)
  final double yarnFactorUsed;

  /// Hiệu số sợi gốc chưa làm tròn (chỉ khác khi nhập từ Chỉ số)
  final double rawYarnFactor;

  /// Trọng lượng khô tiêu chuẩn gốc = yarnFactorUsed / 10.85
  final double rawDryWeight;

  /// Trọng lượng khô tiêu chuẩn làm tròn 3 chữ số thập phân (half-up)
  final double roundedDryWeight;

  /// Tham chiếu nếu chia trực tiếp hiệu số sợi chưa làm tròn cho 10.85
  final double unroundedIntermediateDryWeight;

  final String expression;

  const StandardDryWeightResult({
    required this.inputMode,
    required this.input,
    required this.yarnFactorUsed,
    required this.rawYarnFactor,
    required this.rawDryWeight,
    required this.roundedDryWeight,
    required this.unroundedIntermediateDryWeight,
    required this.expression,
  });

  String get formattedThreeDecimals =>
      FormulaCalculator.formatDecimals(roundedDryWeight, 3);

  String get formattedUnroundedIntermediate =>
      FormulaCalculator.formatDecimals(unroundedIntermediateDryWeight, 3);
}

class CvbResult {
  final List<double> values;
  final CvbStdDevMode mode;
  final double mean;
  final double stdDev;
  final double cvbPercent;
  final double minValue;
  final double maxValue;
  final double range;
  final String expression;

  const CvbResult({
    required this.values,
    required this.mode,
    required this.mean,
    required this.stdDev,
    required this.cvbPercent,
    required this.minValue,
    required this.maxValue,
    required this.range,
    required this.expression,
  });

  int get count => values.length;

  String get formattedCvb => FormulaCalculator.formatDecimals(cvbPercent, 2);

  String get formattedMean => FormulaCalculator.formatClean(mean, maxDecimals: 4);

  String get formattedStdDev =>
      FormulaCalculator.formatClean(stdDev, maxDecimals: 5);
}

class FormulaCalculator {
  /// Làm tròn half-up (chữ số kế tiếp >= 5 làm tròn lên, < 5 giữ nguyên) đến [decimals] chữ số thập phân.
  static double roundHalfUp(double value, int decimals) {
    var factor = 1.0;
    for (var i = 0; i < decimals; i++) {
      factor *= 10.0;
    }
    final scaled = (value * factor) + 0.5 + 1e-9;
    return scaled.floorToDouble() / factor;
  }

  /// Làm tròn đến 1 chữ số thập phân theo quy tắc:
  /// chữ số thập phân thứ 2 >= 5 làm tròn lên, < 5 giữ nguyên.
  /// Ví dụ: 14.875 -> 14.9; 14.85 -> 14.9; 14.84 -> 14.8.
  static double roundHalfUpOneDecimal(double value) {
    return roundHalfUp(value, 1);
  }

  /// Định dạng kết quả làm tròn 1 chữ số thập phân (vd: 14.9, 14.8).
  static String formatOneDecimal(double value) {
    return roundHalfUp(value, 1).toStringAsFixed(1);
  }

  /// Định dạng kết quả làm tròn [decimals] chữ số thập phân (vd: 1.373).
  static String formatDecimals(double value, int decimals) {
    return roundHalfUp(value, decimals).toStringAsFixed(decimals);
  }

  /// Phân tích giá trị người dùng nhập:
  /// - Hỗ trợ dấu chấm hoặc dấu phẩy thập phân (vd: `39.2` hoặc `39,2`).
  /// - Hỗ trợ cú pháp sợi xe/chập khi tính từ chỉ số (vd: `40/2` -> chỉ số tương đương `20`).
  static ParsedYarnInput? parseInput(
    String raw, {
    bool allowPlySyntax = true,
  }) {
    final cleaned = raw.trim().replaceAll(',', '.').replaceAll(' ', '');
    if (cleaned.isEmpty) return null;

    if (allowPlySyntax && cleaned.contains('/')) {
      final parts = cleaned.split('/');
      if (parts.length != 2) return null;
      final base = double.tryParse(parts[0]);
      final ply = int.tryParse(parts[1]);
      if (base == null || ply == null || base <= 0 || ply <= 0) {
        return null;
      }
      final effective = base / ply;
      if (!effective.isFinite || effective <= 0) return null;
      return ParsedYarnInput(
        effectiveValue: effective,
        isPlyYarn: true,
        baseCount: base,
        plyCount: ply,
      );
    }

    final val = double.tryParse(cleaned);
    if (val == null || !val.isFinite || val <= 0) return null;
    return ParsedYarnInput(effectiveValue: val);
  }

  /// Tính hiệu số sợi theo công thức `583.1 / Chỉ số` (và chiều ngược lại).
  /// Kết quả chính được làm tròn 1 chữ số thập phân (>= 5 làm tròn lên, < 5 giữ nguyên).
  static YarnFactorResult? calculateYarnFactor({
    required String rawInput,
    required YarnFactorDirection direction,
  }) {
    final parsed = parseInput(
      rawInput,
      allowPlySyntax: direction == YarnFactorDirection.countToFactor,
    );
    if (parsed == null) return null;

    final rawResult = kYarnFactorConstant / parsed.effectiveValue;
    if (!rawResult.isFinite || rawResult <= 0) return null;

    final rounded = roundHalfUpOneDecimal(rawResult);
    final formattedEffective = formatClean(parsed.effectiveValue, maxDecimals: 4);
    final formattedRaw = formatClean(rawResult, maxDecimals: 4);
    final formattedRounded = rounded.toStringAsFixed(1);

    final expression = parsed.isPlyYarn
        ? '$kYarnFactorConstant ÷ (${formatClean(parsed.baseCount!, maxDecimals: 2)} / ${parsed.plyCount}) = $kYarnFactorConstant ÷ $formattedEffective = $formattedRaw → $formattedRounded'
        : '$kYarnFactorConstant ÷ $formattedEffective = $formattedRaw → $formattedRounded';

    return YarnFactorResult(
      direction: direction,
      input: parsed,
      value: rawResult,
      roundedValue: rounded,
      expression: expression,
    );
  }

  /// Tính độ ẩm sấy (%): `((Trước sấy - Sau sấy) / Sau sấy) * 100`.
  /// Trả về null nếu đầu vào không hợp lệ hoặc Trước sấy < Sau sấy.
  static DryingMoistureResult? calculateDryingMoisture({
    required String rawBefore,
    required String rawAfter,
  }) {
    final before = parseInput(rawBefore, allowPlySyntax: false)?.effectiveValue;
    final after = parseInput(rawAfter, allowPlySyntax: false)?.effectiveValue;
    if (before == null || after == null) return null;
    if (before < after) return null;

    final waterLoss = before - after;
    final moisturePercent = (waterLoss / after) * 100.0;
    if (!moisturePercent.isFinite || moisturePercent < 0) return null;

    final rounded = roundHalfUpOneDecimal(moisturePercent);
    final beforeStr = formatClean(before, maxDecimals: 4);
    final afterStr = formatClean(after, maxDecimals: 4);
    final percentStr = formatClean(moisturePercent, maxDecimals: 2);

    final expression =
        '($beforeStr - $afterStr) ÷ $afterStr × 100 = $percentStr%';

    return DryingMoistureResult(
      beforeDry: before,
      afterDry: after,
      waterLoss: waterLoss,
      moisturePercent: moisturePercent,
      roundedPercent: rounded,
      expression: expression,
    );
  }

  /// Tính trọng lượng khô tiêu chuẩn:
  /// - Từ Chỉ số: `Hiệu số sợi = làm tròn 1 số lẻ(583.1 / Chỉ số)` -> `Trọng lượng khô = Hiệu số sợi / 10.85` (làm tròn 3 chữ số thập phân).
  /// - Từ Hiệu số sợi: `Trọng lượng khô = Hiệu số sợi / 10.85` (làm tròn 3 chữ số thập phân).
  static StandardDryWeightResult? calculateStandardDryWeight({
    required String rawInput,
    required StandardDryWeightInputMode inputMode,
  }) {
    final parsed = parseInput(
      rawInput,
      allowPlySyntax: inputMode == StandardDryWeightInputMode.fromYarnCount,
    );
    if (parsed == null) return null;

    final double rawYarnFactor;
    final double yarnFactorUsed;

    if (inputMode == StandardDryWeightInputMode.fromYarnCount) {
      rawYarnFactor = kYarnFactorConstant / parsed.effectiveValue;
      yarnFactorUsed = roundHalfUpOneDecimal(rawYarnFactor);
    } else {
      rawYarnFactor = parsed.effectiveValue;
      yarnFactorUsed = parsed.effectiveValue;
    }

    final rawDryWeight = yarnFactorUsed / kStandardDryWeightDivisor;
    final roundedDryWeight = roundHalfUp(rawDryWeight, 3);
    final unroundedIntermediate =
        roundHalfUp(rawYarnFactor / kStandardDryWeightDivisor, 3);

    if (!rawDryWeight.isFinite || rawDryWeight <= 0) return null;

    final factorStr = inputMode == StandardDryWeightInputMode.fromYarnCount
        ? yarnFactorUsed.toStringAsFixed(1)
        : formatClean(yarnFactorUsed, maxDecimals: 4);
    final dryStr = roundedDryWeight.toStringAsFixed(3);

    final String expression;
    if (inputMode == StandardDryWeightInputMode.fromYarnCount) {
      final countStr = formatClean(parsed.effectiveValue, maxDecimals: 4);
      expression =
          '583.1 ÷ $countStr = $factorStr → $factorStr ÷ $kStandardDryWeightDivisor = $dryStr';
    } else {
      expression = '$factorStr ÷ $kStandardDryWeightDivisor = $dryStr';
    }

    return StandardDryWeightResult(
      inputMode: inputMode,
      input: parsed,
      yarnFactorUsed: yarnFactorUsed,
      rawYarnFactor: rawYarnFactor,
      rawDryWeight: rawDryWeight,
      roundedDryWeight: roundedDryWeight,
      unroundedIntermediateDryWeight: unroundedIntermediate,
      expression: expression,
    );
  }

  /// Tính CVb (%) từ danh sách tối đa 10 ô mẫu (yêu cầu tối thiểu 2 giá trị > 0).
  /// Công thức:
  /// - Trung bình: mean = sum(x_i) / n
  /// - Độ lệch chuẩn: S = sqrt(sum((x_i - mean)^2) / (n - 1)) [hoặc chia n nếu population]
  /// - CVb (%) = (S / mean) * 100
  static CvbResult? calculateCvb({
    required List<String> rawInputs,
    CvbStdDevMode mode = CvbStdDevMode.sample,
  }) {
    final values = <double>[];
    for (final raw in rawInputs) {
      final trimmed = raw.trim();
      if (trimmed.isEmpty) continue;
      final parsed = parseInput(trimmed, allowPlySyntax: false);
      if (parsed == null) return null;
      values.add(parsed.effectiveValue);
    }

    if (values.length < 2) return null;

    final n = values.length;
    var sum = 0.0;
    var minVal = values.first;
    var maxVal = values.first;
    for (final v in values) {
      sum += v;
      if (v < minVal) minVal = v;
      if (v > maxVal) maxVal = v;
    }

    final mean = sum / n;
    if (!mean.isFinite || mean <= 0) return null;

    var sumSquaredDiff = 0.0;
    for (final v in values) {
      final diff = v - mean;
      sumSquaredDiff += diff * diff;
    }

    final divisor = mode == CvbStdDevMode.sample ? (n - 1) : n;
    final variance = sumSquaredDiff / divisor;
    final stdDev = math.sqrt(variance);
    final cvbPercent = (stdDev / mean) * 100.0;

    if (!cvbPercent.isFinite || cvbPercent < 0) return null;

    final sStr = formatClean(stdDev, maxDecimals: 5);
    final mStr = formatClean(mean, maxDecimals: 4);
    final cvbStr = formatDecimals(cvbPercent, 2);
    final denomLabel = mode == CvbStdDevMode.sample ? 'n-1=${n - 1}' : 'n=$n';

    final expression = '($sStr ÷ $mStr) × 100 = $cvbStr% ($denomLabel)';

    return CvbResult(
      values: values,
      mode: mode,
      mean: mean,
      stdDev: stdDev,
      cvbPercent: cvbPercent,
      minValue: minVal,
      maxValue: maxVal,
      range: maxVal - minVal,
      expression: expression,
    );
  }

  /// Định dạng số gọn gàng, bỏ số 0 thừa sau dấu thập phân.
  static String formatClean(double value, {int maxDecimals = 2}) {
    final fixed = value.toStringAsFixed(maxDecimals);
    if (!fixed.contains('.')) return fixed;
    return fixed.replaceFirst(RegExp(r'\.?0+$'), '');
  }
}
