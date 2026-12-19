import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// Định nghĩa một công thức trong Menu để dễ dàng quản lý và mở rộng.
class FormulaDefinition {
  static const String yarnFactorId = 'yarn_factor';
  static const String coreYarnFactorId = 'core_yarn_factor';
  static const String dryingMoistureId = 'drying_moisture';
  static const String standardDryWeightId = 'standard_dry_weight';
  static const String weightDeviationId = 'weight_deviation';
  static const String cvbId = 'cvb_10_samples';
  static const String flatPulleyId = 'flat_pulley';
  static const String reworkCottonTableId = 'rework_cotton_table';
  static const String standardYarnTableId = 'standard_yarn_table';

  final String id;
  final String name;
  final String shortTitle;
  final String shortFormula;
  final String description;
  final IconData icon;
  final LinearGradient gradient;
  final bool isReady;

  const FormulaDefinition({
    required this.id,
    required this.name,
    required this.shortTitle,
    required this.shortFormula,
    required this.description,
    required this.icon,
    required this.gradient,
    this.isReady = true,
  });

  /// Lấy gradient thích ứng theo bảng màu Liquid Glass hiện tại.
  LinearGradient get activeGradient => AppTheme.formulaGradientById(id);

  static const List<FormulaDefinition> catalog = [
    FormulaDefinition(
      id: yarnFactorId,
      name: 'Tính hiệu số sợi',
      shortTitle: 'Hiệu số sợi',
      shortFormula: '583.1 ÷ Chỉ số',
      description: 'Tính 2 chiều Chỉ số ↔ Hiệu số (làm tròn 1 số lẻ), hỗ trợ sợi xe',
      icon: Icons.calculate_rounded,
      gradient: LinearGradient(
        colors: [Color(0xFF007AFF), Color(0xFF32ADE6)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      isReady: true,
    ),
    FormulaDefinition(
      id: coreYarnFactorId,
      name: 'Tính hiệu số sợi lõi',
      shortTitle: 'Hiệu số sợi lõi',
      shortFormula: 'Lõi D÷9÷BS + 583.1÷CS',
      description:
          'Tính hiệu số bình quân, hồi ẩm bình quân, TL khô TN sợi lõi & bảng 40D/70D',
      icon: Icons.donut_large_rounded,
      gradient: LinearGradient(
        colors: [Color(0xFF5856D6), Color(0xFF007AFF)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      isReady: true,
    ),
    FormulaDefinition(
      id: dryingMoistureId,
      name: 'Tính độ ẩm sấy',
      shortTitle: 'Độ ẩm sấy',
      shortFormula: '(Trước - Sau) ÷ Sau × 100',
      description: 'Tính % độ ẩm mẫu sợi/vải theo khối lượng trước và sau khi sấy',
      icon: Icons.water_drop_rounded,
      gradient: LinearGradient(
        colors: [Color(0xFF00C7BE), Color(0xFF30D158)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      isReady: true,
    ),
    FormulaDefinition(
      id: standardDryWeightId,
      name: 'Trọng lượng khô tiêu chuẩn',
      shortTitle: 'TL khô chuẩn',
      shortFormula: 'Hiệu số sợi ÷ 10.85',
      description: 'Tính từ Chỉ số hoặc Hiệu số sợi, làm tròn 3 chữ số thập phân',
      icon: Icons.balance_rounded,
      gradient: LinearGradient(
        colors: [Color(0xFF30B0C7), Color(0xFF007AFF)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      isReady: true,
    ),
    FormulaDefinition(
      id: weightDeviationId,
      name: 'Trọng lượng chênh lệch (%)',
      shortTitle: 'TL chênh lệch',
      shortFormula: '(N cọc÷N÷1.064 − Chuẩn)÷Chuẩn×100',
      description:
          'Tính % trọng lượng chênh lệch từ Chỉ số và quay 1–8 cọc 100m',
      icon: Icons.compare_arrows_rounded,
      gradient: LinearGradient(
        colors: [Color(0xFFFF2D55), Color(0xFFFF6482)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      isReady: true,
    ),
    FormulaDefinition(
      id: cvbId,
      name: 'Tính CVb (%) — 10 mẫu',
      shortTitle: 'CVb (10 mẫu)',
      shortFormula: '(S ÷ TB) × 100',
      description: 'Nhập 10 ô mẫu cân, tự tính Trung bình, Max/Min, S và CVb (%)',
      icon: Icons.analytics_rounded,
      gradient: LinearGradient(
        colors: [Color(0xFFAF52DE), Color(0xFF5856D6)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      isReady: true,
    ),
    FormulaDefinition(
      id: flatPulleyId,
      name: 'Tính Curoa dẹt',
      shortTitle: 'Curoa dẹt',
      shortFormula: 'Tốc độ ÷ 3.15 ÷ (25|27) ÷ Xoắn',
      description: 'Tính curoa dẹt theo Tốc độ, hệ số 25 hoặc 27 và Độ xoắn',
      icon: Icons.settings_suggest_rounded,
      gradient: LinearGradient(
        colors: [Color(0xFF5856D6), Color(0xFF0A84FF)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      isReady: true,
    ),
    FormulaDefinition(
      id: reworkCottonTableId,
      name: 'Công nghệ chạy lại lấy bông kết',
      shortTitle: 'Chạy lại bông kết',
      shortFormula: 'USTER / zent,zen+',
      description:
          'Bảng quy định giảm NSL1–NSL5, T1–T3, H và N, DS, SFI/D theo chỉ số',
      icon: Icons.table_chart_rounded,
      gradient: LinearGradient(
        colors: [Color(0xFFFF9500), Color(0xFFFF5E3A)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      isReady: true,
    ),
    FormulaDefinition(
      id: standardYarnTableId,
      name: 'Bảng tra Hiệu số & TL khô chuẩn',
      shortTitle: 'Bảng tra chuẩn',
      shortFormula: '27 chỉ số (5 → 60)',
      description:
          'Bảng có sẵn Hiệu số sợi và Trọng lượng khô tiêu chuẩn theo 27 chỉ số',
      icon: Icons.view_list_rounded,
      gradient: LinearGradient(
        colors: [Color(0xFF00C7BE), Color(0xFF007AFF)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      isReady: true,
    ),
  ];
}
