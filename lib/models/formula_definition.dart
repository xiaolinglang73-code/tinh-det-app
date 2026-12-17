import 'package:material_ui/material_ui.dart';

/// Định nghĩa một công thức trong Menu để dễ dàng quản lý và mở rộng.
class FormulaDefinition {
  static const String yarnFactorId = 'yarn_factor';
  static const String dryingMoistureId = 'drying_moisture';
  static const String standardDryWeightId = 'standard_dry_weight';
  static const String cvbId = 'cvb_10_samples';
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

  static const List<FormulaDefinition> catalog = [
    FormulaDefinition(
      id: yarnFactorId,
      name: 'Tính hiệu số sợi',
      shortTitle: 'Hiệu số sợi',
      shortFormula: '583.1 ÷ Chỉ số',
      description: 'Tính 2 chiều Chỉ số ↔ Hiệu số (làm tròn 1 số lẻ), hỗ trợ sợi xe',
      icon: Icons.calculate_rounded,
      gradient: LinearGradient(
        colors: [Color(0xFF0284C7), Color(0xFF06B6D4)],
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
        colors: [Color(0xFF059669), Color(0xFF06B6D4)],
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
        colors: [Color(0xFF6366F1), Color(0xFF0EA5E9)],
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
        colors: [Color(0xFFEC4899), Color(0xFF8B5CF6)],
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
        colors: [Color(0xFFF59E0B), Color(0xFFEF4444)],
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
        colors: [Color(0xFF0EA5E9), Color(0xFF10B981)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      isReady: true,
    ),
  ];
}
