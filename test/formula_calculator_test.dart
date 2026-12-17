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
}
