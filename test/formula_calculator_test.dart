import 'package:det_app/services/formula_calculator.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('FormulaCalculator - Hiệu số sợi (583.1 / Chỉ số)', () {
    test('ví dụ thực tế: 583.1 / 39.2 = 14.875 -> làm tròn 14.9', () {
      final result = FormulaCalculator.calculateYarnFactor(
        rawInput: '39.2',
        direction: YarnFactorDirection.countToFactor,
      );

      expect(result, isNotNull);
      expect(result!.value, closeTo(14.875, 0.0001));
      expect(result.roundedValue, 14.9);
      expect(result.formattedRounded, '14.9');
    });

    test('quy tắc làm tròn 1 chữ số thập phân (>= 5 lên, < 5 giữ nguyên)', () {
      expect(FormulaCalculator.formatOneDecimal(14.875), '14.9');
      expect(FormulaCalculator.formatOneDecimal(14.85), '14.9');
      expect(FormulaCalculator.formatOneDecimal(14.849), '14.8');
      expect(FormulaCalculator.formatOneDecimal(14.84), '14.8');
      expect(FormulaCalculator.formatOneDecimal(14.80), '14.8');
    });

    test('tính hiệu số sợi chuẩn từ chỉ số đơn: 583.1 / 30 = 19.4367 -> 19.4', () {
      final result = FormulaCalculator.calculateYarnFactor(
        rawInput: '30',
        direction: YarnFactorDirection.countToFactor,
      );

      expect(result, isNotNull);
      expect(result!.value, closeTo(583.1 / 30, 0.0001));
      expect(result.formattedRounded, '19.4');
    });

    test('hỗ trợ dấu phẩy thập phân tiếng Việt (39,2)', () {
      final result = FormulaCalculator.calculateYarnFactor(
        rawInput: '39,2',
        direction: YarnFactorDirection.countToFactor,
      );

      expect(result, isNotNull);
      expect(result!.formattedRounded, '14.9');
    });

    test('hỗ trợ sợi xe dạng 40/2 (tương đương chỉ số 20 -> 29.155 -> 29.2)', () {
      final result = FormulaCalculator.calculateYarnFactor(
        rawInput: '40/2',
        direction: YarnFactorDirection.countToFactor,
      );

      expect(result, isNotNull);
      expect(result!.input.isPlyYarn, isTrue);
      expect(result.input.effectiveValue, 20.0);
      expect(result.value, closeTo(29.155, 0.0001));
      expect(result.formattedRounded, '29.2');
    });

    test('tính ngược từ hiệu số sợi sang chỉ số', () {
      final result = FormulaCalculator.calculateYarnFactor(
        rawInput: '14.875',
        direction: YarnFactorDirection.factorToCount,
      );

      expect(result, isNotNull);
      expect(result!.formattedRounded, '39.2');
    });

    test('trả về null với giá trị <= 0 hoặc không hợp lệ', () {
      expect(
        FormulaCalculator.calculateYarnFactor(
          rawInput: '0',
          direction: YarnFactorDirection.countToFactor,
        ),
        isNull,
      );
      expect(
        FormulaCalculator.calculateYarnFactor(
          rawInput: '-10',
          direction: YarnFactorDirection.countToFactor,
        ),
        isNull,
      );
      expect(
        FormulaCalculator.calculateYarnFactor(
          rawInput: 'abc',
          direction: YarnFactorDirection.countToFactor,
        ),
        isNull,
      );
    });
  });

  group('FormulaCalculator - Độ ẩm sấy ((Trước - Sau) / Sau * 100)', () {
    test('tính đúng độ ẩm sấy cơ bản: (108.5 - 100) / 100 * 100 = 8.5%', () {
      final result = FormulaCalculator.calculateDryingMoisture(
        rawBefore: '108.5',
        rawAfter: '100',
      );

      expect(result, isNotNull);
      expect(result!.waterLoss, closeTo(8.5, 0.0001));
      expect(result.moisturePercent, closeTo(8.5, 0.0001));
      expect(result.formattedPercent, '8.5');
      expect(result.formattedOneDecimal, '8.5');
    });

    test('hỗ trợ dấu phẩy thập phân tiếng Việt', () {
      final result = FormulaCalculator.calculateDryingMoisture(
        rawBefore: '54,25',
        rawAfter: '50',
      );

      expect(result, isNotNull);
      expect(result!.moisturePercent, closeTo(8.5, 0.0001));
      expect(result.formattedPercent, '8.5');
    });

    test('trả về null nếu trước sấy nhỏ hơn sau sấy hoặc sau sấy <= 0', () {
      expect(
        FormulaCalculator.calculateDryingMoisture(
          rawBefore: '95',
          rawAfter: '100',
        ),
        isNull,
      );
      expect(
        FormulaCalculator.calculateDryingMoisture(
          rawBefore: '100',
          rawAfter: '0',
        ),
        isNull,
      );
    });
  });

  group('FormulaCalculator - Trọng lượng khô tiêu chuẩn (Hiệu số sợi / 10.85)', () {
    test('tính từ chỉ số 39.2 -> hiệu số 14.9 -> 14.9 / 10.85 = 1.373', () {
      final result = FormulaCalculator.calculateStandardDryWeight(
        rawInput: '39.2',
        inputMode: StandardDryWeightInputMode.fromYarnCount,
      );

      expect(result, isNotNull);
      expect(result!.yarnFactorUsed, 14.9);
      expect(result.formattedThreeDecimals, '1.373');
      // Tham chiếu chia thẳng từ hiệu số gốc 14.875 / 10.85 = 1.370967... -> 1.371
      expect(result.formattedUnroundedIntermediate, '1.371');
    });

    test('tính trực tiếp từ hiệu số sợi 14.9 -> 1.373 và 14.875 -> 1.371', () {
      final r1 = FormulaCalculator.calculateStandardDryWeight(
        rawInput: '14,9',
        inputMode: StandardDryWeightInputMode.fromYarnFactor,
      );
      expect(r1, isNotNull);
      expect(r1!.formattedThreeDecimals, '1.373');

      final r2 = FormulaCalculator.calculateStandardDryWeight(
        rawInput: '14.875',
        inputMode: StandardDryWeightInputMode.fromYarnFactor,
      );
      expect(r2, isNotNull);
      expect(r2!.formattedThreeDecimals, '1.371');
    });

    test('quy tắc làm tròn 3 chữ số thập phân (half-up)', () {
      expect(FormulaCalculator.formatDecimals(1.3735, 3), '1.374');
      expect(FormulaCalculator.formatDecimals(1.3734, 3), '1.373');
      expect(FormulaCalculator.formatDecimals(1.2, 3), '1.200');
    });
  });

  group('FormulaCalculator - CVb (%) 10 mẫu', () {
    test('tính đúng CVb chuẩn KCS (n - 1) cho 10 mẫu cân', () {
      final result = FormulaCalculator.calculateCvb(
        rawInputs: [
          '100', '102', '98', '101', '99',
          '100', '103', '97', '100', '100',
        ],
        mode: CvbStdDevMode.sample,
      );

      expect(result, isNotNull);
      expect(result!.count, 10);
      expect(result.mean, closeTo(100.0, 0.0001));
      expect(result.minValue, 97.0);
      expect(result.maxValue, 103.0);
      expect(result.formattedCvb, '1.76');
    });

    test('tính đúng CVb tổng thể (n) và hỗ trợ dấu phẩy thập phân', () {
      final result = FormulaCalculator.calculateCvb(
        rawInputs: [
          '100,0', '102', '98', '101', '99',
          '100', '103', '97', '100', '100',
        ],
        mode: CvbStdDevMode.population,
      );

      expect(result, isNotNull);
      expect(result!.formattedCvb, '1.67');
    });

    test('trả về null nếu dưới 2 mẫu hợp lệ hoặc có giá trị âm/0', () {
      expect(
        FormulaCalculator.calculateCvb(rawInputs: ['100', '', '', '']),
        isNull,
      );
      expect(
        FormulaCalculator.calculateCvb(rawInputs: ['100', '0']),
        isNull,
      );
    });
  });

  group('FormulaCalculator - Tính Curoa dẹt (Tốc độ / 3.15 / (25|27) / Xoắn)', () {
    test('tính đúng với hệ số 25: 15750 / 3.15 / 25 / 20 = 10', () {
      final result = FormulaCalculator.calculateFlatPulley(
        rawSpeed: '15750',
        factor: FlatPulleyFactor.factor25,
        rawTwist: '20',
      );

      expect(result, isNotNull);
      expect(result!.rawValue, closeTo(10.0, 0.0001));
      expect(result.formattedMain, '10');
      expect(result.roundedInteger, 10);
    });

    test('tính đúng với hệ số 27 và dấu phẩy thập phân: 15000 / 3.15 / 27 / 25 = 7.05', () {
      final result = FormulaCalculator.calculateFlatPulley(
        rawSpeed: '15000',
        factor: FlatPulleyFactor.factor27,
        rawTwist: '25,0',
      );

      expect(result, isNotNull);
      expect(result!.rawValue, closeTo(7.05467, 0.0001));
      expect(result.formattedMain, '7.05');
      expect(result.formattedOneDecimal, '7.1');
      expect(result.roundedInteger, 7);
    });

    test('trả về null với tốc độ hoặc độ xoắn <= 0', () {
      expect(
        FormulaCalculator.calculateFlatPulley(
          rawSpeed: '0',
          factor: FlatPulleyFactor.factor25,
          rawTwist: '20',
        ),
        isNull,
      );
      expect(
        FormulaCalculator.calculateFlatPulley(
          rawSpeed: '15000',
          factor: FlatPulleyFactor.factor27,
          rawTwist: '-5',
        ),
        isNull,
      );
    });
  });

  group('FormulaCalculator - Trọng lượng chênh lệch (%)', () {
    test('tính đúng độ lệch dương (+) với chỉ số 39.2 và 6 cọc 100m = 8.85', () {
      final result = FormulaCalculator.calculateWeightDeviation(
        rawYarnCount: '39.2',
        rawSixSpindlesWeight: '8.85',
      );

      expect(result, isNotNull);
      expect(result!.standardDryWeight, 1.373);
      expect(result.actualDryWeight, closeTo(8.85 / 6 / 1.064, 0.0001));
      expect(result.formatSignedPercent(decimals: 2), '+0.97');
      expect(result.formatSignedPercent(decimals: 1), '+1.0');
    });

    test('tính đúng độ lệch âm (-) với chỉ số 39,2 và 6 cọc 100m = 8,65', () {
      final result = FormulaCalculator.calculateWeightDeviation(
        rawYarnCount: '39,2',
        rawSixSpindlesWeight: '8,65',
      );

      expect(result, isNotNull);
      expect(result!.formatSignedPercent(decimals: 2), '-1.31');
      expect(result.formatSignedPercent(decimals: 1), '-1.3');
    });

    test('hỗ trợ chọn số cọc từ 1 đến tối đa 8 cọc (vd: 8 cọc = 11.80)', () {
      final result = FormulaCalculator.calculateWeightDeviation(
        rawYarnCount: '39.2',
        rawSixSpindlesWeight: '11.80',
        spindleCount: 8,
      );

      expect(result, isNotNull);
      expect(result!.spindleCount, 8);
      // 11.80 / 8 / 1.064 = 1.386278 -> +0.97%
      expect(result.formatSignedPercent(decimals: 2), '+0.97');

      // Quá 8 cọc trả về null
      expect(
        FormulaCalculator.calculateWeightDeviation(
          rawYarnCount: '39.2',
          rawSixSpindlesWeight: '11.80',
          spindleCount: 9,
        ),
        isNull,
      );
    });

    test('trả về null nếu chỉ số hoặc trọng lượng <= 0', () {
      expect(
        FormulaCalculator.calculateWeightDeviation(
          rawYarnCount: '0',
          rawSixSpindlesWeight: '8.85',
        ),
        isNull,
      );
      expect(
        FormulaCalculator.calculateWeightDeviation(
          rawYarnCount: '39.2',
          rawSixSpindlesWeight: '-1',
        ),
        isNull,
      );
    });
  });

  group('FormulaCalculator - TL chênh lệch từ TL khô tiêu chuẩn', () {
    test('nhập thẳng 1.373 cho cùng kết quả với chỉ số 39.2', () {
      final result = FormulaCalculator.calculateWeightDeviationFromStandard(
        standardDryWeight: 1.373,
        rawSpindlesWeight: '8,85',
      );
      expect(result!.formatSignedPercent(), '+0.97');
    });

    test('sợi lõi CS 12, 40D, BS 2.5 (TL khô 4.653) với 6 cọc = 30', () {
      final core = FormulaCalculator.calculateCoreYarnFactor(
        rawYarnCount: '12',
        rawCoreDenier: '40',
        rawCoreDraftRatio: '2.5',
      )!;
      final result = FormulaCalculator.calculateWeightDeviationFromStandard(
        standardDryWeight: core.standardDryWeight,
        rawSpindlesWeight: '30',
      )!;
      // 30 / 6 / 1.064 = 4.69925 -> (4.69925 - 4.653) / 4.653 = +0.99%
      expect(result.standardDryWeight, 4.653);
      expect(result.formatSignedPercent(), '+0.99');
    });

    test('trả về null khi TL khô chuẩn bằng 0 hoặc quá 8 cọc', () {
      expect(
        FormulaCalculator.calculateWeightDeviationFromStandard(
          standardDryWeight: 0,
          rawSpindlesWeight: '8.85',
        ),
        isNull,
      );
      expect(
        FormulaCalculator.calculateWeightDeviationFromStandard(
          standardDryWeight: 1.373,
          rawSpindlesWeight: '8.85',
          spindleCount: 9,
        ),
        isNull,
      );
    });
  });

  group('FormulaCalculator - Hiệu số sợi lõi (Sheet1 & Sheet2)', () {
    test('tính đúng mẫu Excel Sheet1: chỉ số 12, lõi 40D, bội số 2.5', () {
      final res = FormulaCalculator.calculateCoreYarnFactor(
        rawYarnCount: '12',
        rawCoreDenier: '40',
        rawCoreDraftRatio: '2,5',
      );

      expect(res, isNotNull);
      expect(res!.formattedCoreFactor, '1.8');
      expect(res.formattedFiberFactor, '48.6');
      expect(res.formattedAverageFactor, '50.4');
      expect(res.formattedCoreRatio, '0.035');
      expect(res.formattedCottonRatio, '0.965');
      expect(res.formattedCoreMoisture, '0.05');
      expect(res.formattedCottonMoisture, '8.20');
      expect(res.formattedAverageMoisture, '8.2');
      expect(res.formattedMoistureDivisor, '10.82');
      expect(res.formattedStandardDryWeight, '4.653');
    });

    test('bảng tra Sheet2 40D & 70D khớp từng dòng Excel', () {
      final rows40 = FormulaCalculator.buildCoreDraftRows(denier: 40);
      expect(rows40.length, 74);
      expect(rows40.first.formattedReading, '11.0');
      expect(rows40.first.formattedDividedByThree, '3.67');
      expect(rows40.first.formattedDraftRatio, '3.27');
      final row144 = rows40.firstWhere((r) => r.formattedReading == '14.4');
      expect(row144.formattedDividedByThree, '4.80');
      expect(row144.formattedDraftRatio, '2.50');
      expect(rows40.last.formattedReading, '18.3');
      expect(rows40.last.formattedDividedByThree, '6.10');
      expect(rows40.last.formattedDraftRatio, '1.97');

      final rows70 = FormulaCalculator.buildCoreDraftRows(denier: 70);
      expect(rows70.length, 74);
      expect(rows70.first.formattedReading, '18.0');
      expect(rows70.first.formattedDividedByThree, '6.00');
      expect(rows70.first.formattedDraftRatio, '3.50');
      expect(rows70.last.formattedReading, '25.3');
      expect(rows70.last.formattedDividedByThree, '8.43');
      expect(rows70.last.formattedDraftRatio, '2.49');
    });

    test('trả về null khi có thông số <= 0 hoặc trống', () {
      expect(
        FormulaCalculator.calculateCoreYarnFactor(
          rawYarnCount: '12',
          rawCoreDenier: '0',
          rawCoreDraftRatio: '2.5',
        ),
        isNull,
      );
      expect(
        FormulaCalculator.calculateCoreYarnFactor(
          rawYarnCount: '',
          rawCoreDenier: '40',
          rawCoreDraftRatio: '2.5',
        ),
        isNull,
      );
    });
  });
}
