import 'dart:math' as math;

/// Hằng số tính hiệu số sợi (Tex = 583.1 / Chỉ số Ne).
const double kYarnFactorConstant = 583.1;

/// Hằng số chia để tính trọng lượng khô tiêu chuẩn (Hiệu số sợi / 10.85).
const double kStandardDryWeightDivisor = 10.85;

/// Hằng số cố định trong công thức tính Curoa dẹt (Tốc độ / 3.15 / (25 hoặc 27) / Xoắn).
const double kFlatPulleyConstant = 3.15;

/// Độ hồi ẩm quy chuẩn dùng cho công thức sợi lõi: lõi spandex 1.3%, sợi bông 8.5%.
const double kCoreDenierToTexDivisor = 9.0;
const double kCoreSpandexRegainPercent = 1.3;
const double kCottonRegainPercent = 8.5;

/// Số cọc mặc định, tối đa (1..8 cọc) quay mẫu 100m và hệ số quy đổi ẩm thực tế 1.064.
const int kDefaultSpindlesCount = 6;
const int kMaxSpindlesCount = 8;
const double kActualMoistureDivisor = 1.064;

enum FlatPulleyFactor {
  factor25(25),
  factor27(27);

  final int divisor;
  const FlatPulleyFactor(this.divisor);
}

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

class FlatPulleyResult {
  final double speed;
  final FlatPulleyFactor factor;
  final double twist;
  final double rawValue;
  final double roundedOneDecimal;
  final double roundedTwoDecimals;
  final int roundedInteger;
  final String expression;

  const FlatPulleyResult({
    required this.speed,
    required this.factor,
    required this.twist,
    required this.rawValue,
    required this.roundedOneDecimal,
    required this.roundedTwoDecimals,
    required this.roundedInteger,
    required this.expression,
  });

  String get formattedMain =>
      FormulaCalculator.formatClean(roundedTwoDecimals, maxDecimals: 2);

  String get formattedOneDecimal =>
      FormulaCalculator.formatOneDecimal(roundedOneDecimal);
}

/// Cách xác định TL khô tiêu chuẩn khi tính Trọng lượng chênh lệch (%).
enum WeightDeviationBasis {
  /// Từ Chỉ số sợi: round1(583.1 / Chỉ số) / 10.85
  yarnCount,

  /// Nhập thẳng TL khô tiêu chuẩn
  standardDryWeight,

  /// Từ Hiệu số sợi lõi: Hiệu số bình quân / Hệ số chia hồi ẩm
  coreYarnFactor,
}

class WeightDeviationResult {
  final int spindleCount;
  final double totalSpindlesWeight;

  /// Trọng lượng khô tiêu chuẩn (làm tròn 3 số lẻ)
  final double standardDryWeight;

  /// Trọng lượng khô thực tế 1 cọc 100m = Quay N cọc 100m / N / 1.064
  final double actualDryWeight;

  /// % Trọng lượng chênh lệch = ((actualDryWeight - standardDryWeight) / standardDryWeight) * 100
  /// (có thể âm, dương hoặc bằng 0)
  final double deviationPercent;
  final String expression;

  const WeightDeviationResult({
    required this.spindleCount,
    required this.totalSpindlesWeight,
    required this.standardDryWeight,
    required this.actualDryWeight,
    required this.deviationPercent,
    required this.expression,
  });

  /// Làm tròn half-up hỗ trợ cả số âm & dương đến [decimals] chữ số thập phân, kèm dấu + nếu > 0.
  String formatSignedPercent({int decimals = 2}) {
    final rounded =
        FormulaCalculator.roundSignedHalfUp(deviationPercent, decimals);
    if (rounded.abs() < 1e-9) {
      return '0.${'0' * decimals}';
    }
    final sign = rounded > 0 ? '+' : '-';
    return '$sign${rounded.abs().toStringAsFixed(decimals)}';
  }

  String get formattedActualDry3 =>
      FormulaCalculator.formatDecimals(actualDryWeight, 3);

  String get formattedStandardDry3 => standardDryWeight.toStringAsFixed(3);
}

class CoreYarnFactorResult {
  final ParsedYarnInput yarnCountInput;
  final double coreDenier;
  final double coreDraftRatio;

  /// Hiệu số lõi = Trọng lượng lõi (D) / 9 / Bội số lõi
  final double coreFactor;

  /// Hiệu số sợi (phần bông) = 583.1 / Chỉ số
  final double fiberFactor;

  /// Hiệu số bình quân = Hiệu số lõi + Hiệu số sợi
  final double averageFactor;

  /// Tỉ lệ sợi bông = Hiệu số sợi / Hiệu số bình quân
  final double cottonRatio;

  /// Tỉ lệ sợi lõi = 1 - Tỉ lệ sợi bông
  final double coreRatio;

  /// Hồi ẩm lõi (%) = Tỉ lệ sợi lõi × 1.3
  final double coreMoisture;

  /// Hồi ẩm bông (%) = Tỉ lệ sợi bông × 8.5
  final double cottonMoisture;

  /// Hồi ẩm bình quân (%) = Hồi ẩm lõi + Hồi ẩm bông
  final double averageMoisture;

  /// Hệ số chia hồi ẩm = Hồi ẩm bình quân / 10 + 10 (vd: 10.82)
  final double moistureDivisor;

  /// Trọng lượng khô tiêu chuẩn thực tế = Hiệu số bình quân / Hệ số chia hồi ẩm (vd: 4.653)
  final double standardDryWeight;

  final String expression;

  const CoreYarnFactorResult({
    required this.yarnCountInput,
    required this.coreDenier,
    required this.coreDraftRatio,
    required this.coreFactor,
    required this.fiberFactor,
    required this.averageFactor,
    required this.cottonRatio,
    required this.coreRatio,
    required this.coreMoisture,
    required this.cottonMoisture,
    required this.averageMoisture,
    required this.moistureDivisor,
    required this.standardDryWeight,
    required this.expression,
  });

  String get formattedCoreFactor => FormulaCalculator.formatOneDecimal(coreFactor);
  String get formattedFiberFactor => FormulaCalculator.formatOneDecimal(fiberFactor);
  String get formattedAverageFactor =>
      FormulaCalculator.formatOneDecimal(averageFactor);
  String get formattedCoreRatio => FormulaCalculator.formatDecimals(coreRatio, 3);
  String get formattedCottonRatio =>
      FormulaCalculator.formatDecimals(cottonRatio, 3);
  String get formattedCorePercent =>
      FormulaCalculator.formatOneDecimal(coreRatio * 100);
  String get formattedCottonPercent =>
      FormulaCalculator.formatOneDecimal(cottonRatio * 100);
  String get formattedCoreMoisture =>
      FormulaCalculator.formatDecimals(coreMoisture, 2);
  String get formattedCottonMoisture =>
      FormulaCalculator.formatDecimals(cottonMoisture, 2);
  String get formattedAverageMoisture =>
      FormulaCalculator.formatOneDecimal(averageMoisture);
  String get formattedMoistureDivisor =>
      FormulaCalculator.formatDecimals(moistureDivisor, 2);
  String get formattedStandardDryWeight =>
      FormulaCalculator.formatDecimals(standardDryWeight, 3);
}

class CoreDraftTableRow {
  final int denier;
  final double standardConstant; // 40/9*2.7 = 12 hoặc 70/9*2.7 = 21
  final double inputReading; // E (11.0..18.3) hoặc L (18.0..25.3)
  final double dividedByThree; // reading / 3
  final double draftRatio; // standardConstant / dividedByThree

  const CoreDraftTableRow({
    required this.denier,
    required this.standardConstant,
    required this.inputReading,
    required this.dividedByThree,
    required this.draftRatio,
  });

  String get formattedReading =>
      FormulaCalculator.formatOneDecimal(inputReading);
  String get formattedDividedByThree =>
      FormulaCalculator.formatDecimals(dividedByThree, 2);
  String get formattedDraftRatio =>
      FormulaCalculator.formatDecimals(draftRatio, 2);
}

class FormulaCalculator {
  /// Làm tròn half-up đúng cho cả số dương và số âm (vd: -1.315 -> -1.32; +1.315 -> +1.32).
  static double roundSignedHalfUp(double value, int decimals) {
    if (value >= 0) return roundHalfUp(value, decimals);
    return -roundHalfUp(value.abs(), decimals);
  }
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

  /// Tính Curoa dẹt: `Tốc độ / 3.15 / (25 hoặc 27) / Xoắn`.
  static FlatPulleyResult? calculateFlatPulley({
    required String rawSpeed,
    required FlatPulleyFactor factor,
    required String rawTwist,
  }) {
    final speed = parseInput(rawSpeed, allowPlySyntax: false)?.effectiveValue;
    final twist = parseInput(rawTwist, allowPlySyntax: false)?.effectiveValue;
    if (speed == null || twist == null) return null;

    final rawValue = speed / kFlatPulleyConstant / factor.divisor / twist;
    if (!rawValue.isFinite || rawValue <= 0) return null;

    final oneDec = roundHalfUp(rawValue, 1);
    final twoDec = roundHalfUp(rawValue, 2);
    final nearestInt = roundHalfUp(rawValue, 0).round();

    final speedStr = formatClean(speed, maxDecimals: 3);
    final twistStr = formatClean(twist, maxDecimals: 4);
    final mainStr = formatClean(twoDec, maxDecimals: 2);

    final expression =
        '$speedStr ÷ $kFlatPulleyConstant ÷ ${factor.divisor} ÷ $twistStr = $mainStr';

    return FlatPulleyResult(
      speed: speed,
      factor: factor,
      twist: twist,
      rawValue: rawValue,
      roundedOneDecimal: oneDec,
      roundedTwoDecimals: twoDec,
      roundedInteger: nearestInt,
      expression: expression,
    );
  }

  /// Tính Trọng lượng chênh lệch (%) dựa vào Chỉ số, số cọc quay (1..8) và tổng khối lượng N cọc 100m:
  /// - `TL khô tiêu chuẩn` = làm tròn 3 số lẻ (`làm tròn 1 số lẻ(583.1 / Chỉ số) / 10.85`)
  /// - `TL khô thực tế` = `Quay N cọc 100m / N / 1.064`
  /// - `TL chênh lệch (%)` = `((TL khô thực tế - TL khô tiêu chuẩn) / TL khô tiêu chuẩn) * 100`
  static WeightDeviationResult? calculateWeightDeviation({
    required String rawYarnCount,
    required String rawSixSpindlesWeight,
    int spindleCount = kDefaultSpindlesCount,
  }) {
    final stdResult = calculateStandardDryWeight(
      rawInput: rawYarnCount,
      inputMode: StandardDryWeightInputMode.fromYarnCount,
    );
    if (stdResult == null) return null;

    return calculateWeightDeviationFromStandard(
      standardDryWeight: stdResult.roundedDryWeight,
      rawSpindlesWeight: rawSixSpindlesWeight,
      spindleCount: spindleCount,
    );
  }

  /// Tính Trọng lượng chênh lệch (%) khi đã có TL khô tiêu chuẩn
  /// (nhập thẳng hoặc lấy từ công thức Hiệu số sợi lõi), làm tròn 3 số lẻ trước khi tính.
  static WeightDeviationResult? calculateWeightDeviationFromStandard({
    required double standardDryWeight,
    required String rawSpindlesWeight,
    int spindleCount = kDefaultSpindlesCount,
  }) {
    if (spindleCount < 1 || spindleCount > kMaxSpindlesCount) return null;

    final totalWeight =
        parseInput(rawSpindlesWeight, allowPlySyntax: false)?.effectiveValue;

    if (totalWeight == null || !standardDryWeight.isFinite) return null;

    final stdDry = roundHalfUp(standardDryWeight, 3);
    if (stdDry <= 0) return null;

    final actualDry = totalWeight / spindleCount / kActualMoistureDivisor;
    if (!actualDry.isFinite || actualDry <= 0) return null;

    final deviation = ((actualDry - stdDry) / stdDry) * 100.0;
    if (!deviation.isFinite) return null;

    final totalStr = formatClean(totalWeight, maxDecimals: 3);
    final stdStr = stdDry.toStringAsFixed(3);
    final actualStr = formatClean(actualDry, maxDecimals: 4);
    final rounded2 = roundSignedHalfUp(deviation, 2);
    final devStr = rounded2 > 0
        ? '+${rounded2.toStringAsFixed(2)}'
        : (rounded2 == 0 ? 0.0 : rounded2).toStringAsFixed(2);

    final expression =
        '(($totalStr ÷ $spindleCount ÷ 1.064) − $stdStr) ÷ $stdStr × 100 = ($actualStr − $stdStr) ÷ $stdStr × 100 = $devStr%';

    return WeightDeviationResult(
      spindleCount: spindleCount,
      totalSpindlesWeight: totalWeight,
      standardDryWeight: stdDry,
      actualDryWeight: actualDry,
      deviationPercent: deviation,
      expression: expression,
    );
  }

  /// Tính Hiệu số sợi lõi & Trọng lượng khô tiêu chuẩn thực tế (theo Sheet1 Excel):
  /// - `Hiệu số lõi` = `Trọng lượng lõi (D) / 9 / Bội số lõi`
  /// - `Hiệu số sợi` = `583.1 / Chỉ số`
  /// - `Hiệu số bình quân` = `Hiệu số lõi + Hiệu số sợi`
  /// - `Tỉ lệ sợi bông` = `Hiệu số sợi / Hiệu số bình quân`; `Tỉ lệ sợi lõi` = `1 - Tỉ lệ sợi bông`
  /// - `Hồi ẩm lõi` = `Tỉ lệ lõi × 1.3`; `Hồi ẩm bông` = `Tỉ lệ bông × 8.5`
  /// - `Hồi ẩm bình quân` = `Hồi ẩm lõi + Hồi ẩm bông`
  /// - `Hệ số chia` = `Hồi ẩm bình quân / 10 + 10`
  /// - `TT trọng lượng khô TN` = `Hiệu số bình quân / Hệ số chia`
  static CoreYarnFactorResult? calculateCoreYarnFactor({
    required String rawYarnCount,
    required String rawCoreDenier,
    required String rawCoreDraftRatio,
  }) {
    final parsedCount = parseInput(rawYarnCount, allowPlySyntax: true);
    final coreDenier =
        parseInput(rawCoreDenier, allowPlySyntax: false)?.effectiveValue;
    final coreDraftRatio =
        parseInput(rawCoreDraftRatio, allowPlySyntax: false)?.effectiveValue;

    if (parsedCount == null || coreDenier == null || coreDraftRatio == null) {
      return null;
    }

    final coreFactor = coreDenier / kCoreDenierToTexDivisor / coreDraftRatio;
    final fiberFactor = kYarnFactorConstant / parsedCount.effectiveValue;
    final averageFactor = coreFactor + fiberFactor;
    if (!averageFactor.isFinite || averageFactor <= 0) return null;

    final cottonRatio = fiberFactor / averageFactor;
    final coreRatio = 1.0 - cottonRatio;
    final coreMoisture = coreRatio * kCoreSpandexRegainPercent;
    final cottonMoisture = cottonRatio * kCottonRegainPercent;
    final averageMoisture = coreMoisture + cottonMoisture;
    final moistureDivisor = averageMoisture / 10.0 + 10.0;
    if (!moistureDivisor.isFinite || moistureDivisor <= 0) return null;

    final standardDryWeight = averageFactor / moistureDivisor;
    if (!standardDryWeight.isFinite || standardDryWeight <= 0) return null;

    final countStr = formatClean(parsedCount.effectiveValue, maxDecimals: 2);
    final denierStr = formatClean(coreDenier, maxDecimals: 1);
    final draftStr = formatClean(coreDraftRatio, maxDecimals: 2);
    final avgFactorStr = formatOneDecimal(averageFactor);
    final divisorStr = formatDecimals(moistureDivisor, 2);
    final stdDryStr = formatDecimals(standardDryWeight, 3);

    final expression =
        'Lõi ${denierStr}D ÷ 9 ÷ $draftStr + 583.1 ÷ $countStr = $avgFactorStr | $avgFactorStr ÷ $divisorStr = $stdDryStr';

    return CoreYarnFactorResult(
      yarnCountInput: parsedCount,
      coreDenier: coreDenier,
      coreDraftRatio: coreDraftRatio,
      coreFactor: coreFactor,
      fiberFactor: fiberFactor,
      averageFactor: averageFactor,
      cottonRatio: cottonRatio,
      coreRatio: coreRatio,
      coreMoisture: coreMoisture,
      cottonMoisture: cottonMoisture,
      averageMoisture: averageMoisture,
      moistureDivisor: moistureDivisor,
      standardDryWeight: standardDryWeight,
      expression: expression,
    );
  }

  /// Tạo bảng tra Bội số lõi cho Spandex `40D` (`11.0 → 18.3`) hoặc `70D` (`18.0 → 25.3`) theo Sheet2.
  static List<CoreDraftTableRow> buildCoreDraftRows({required int denier}) {
    final startTenths = denier == 70 ? 180 : 110;
    final standardConstant = denier / kCoreDenierToTexDivisor * 2.7;
    const count = 74;

    return List<CoreDraftTableRow>.generate(count, (i) {
      final reading = (startTenths + i) / 10.0;
      final div3 = reading / 3.0;
      final draftRatio = standardConstant / div3;
      return CoreDraftTableRow(
        denier: denier,
        standardConstant: standardConstant,
        inputReading: reading,
        dividedByThree: div3,
        draftRatio: draftRatio,
      );
    });
  }

  /// Định dạng số gọn gàng, bỏ số 0 thừa sau dấu thập phân.
  static String formatClean(double value, {int maxDecimals = 2}) {
    final fixed = value.toStringAsFixed(maxDecimals);
    if (!fixed.contains('.')) return fixed;
    return fixed.replaceFirst(RegExp(r'\.?0+$'), '');
  }
}
