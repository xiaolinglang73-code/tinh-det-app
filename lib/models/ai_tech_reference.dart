import 'clearer_tech.dart';
import 'machine_panels.dart';

/// Công nghệ lấy từ kho Excel, gửi cho AI dưới dạng bảng chữ để so với ảnh máy.
/// Lưu kèm tin nhắn nên mở lại lịch sử vẫn biết đã so với bản nào, kể cả khi
/// bảng Excel sau này bị xóa hoặc thay.
class AiTechReference {
  /// Mã hàng.
  final String name;

  /// Lấy từ bảng nào, bản nào: "USTER PUSHU, tháng 12, dòng 543".
  final String source;
  final String table;

  const AiTechReference({
    required this.name,
    required this.source,
    required this.table,
  });

  factory AiTechReference.fromExcel(ClearerSheet sheet, ClearerTech tech) {
    final panels = MachinePanels.of(sheet, tech);
    // Bảng Loepfe không có trang tổng quan như USTER nên so toàn bộ.
    final hasOverview = panels.overview.isNotEmpty;
    final required = hasOverview ? panels.overview : panels.others;
    final optional = hasOverview ? panels.others : const <MachinePanel>[];

    String oneLine(String text) => text.replaceAll(RegExp(r'\s*\n\s*'), ' / ');
    List<String> linesOf(List<MachinePanel> list) => [
          for (final panel in list)
            if (panel.rows.where((r) => !r.isUnset && !r.isInfo).toList()
                case final rows when rows.isNotEmpty) ...[
              '[${panel.title}]',
              for (final r in rows) '- ${r.label}: ${oneLine(r.text)}',
            ],
        ];
    int count(List<String> lines) =>
        lines.where((l) => l.startsWith('- ')).length;

    final must = linesOf(required);
    final extra = [
      ...linesOf(optional),
      if (tech.speed.isNotEmpty) '- Tốc độ: ${oneLine(tech.speed)}',
      if (tech.tension.isNotEmpty) '- Sức căng: ${oneLine(tech.tension)}',
    ];
    final notes = [
      if (tech.remark.isNotEmpty) oneLine(tech.remark),
      ...tech.cellNotes.map(oneLine),
    ];

    return AiTechReference(
      name: tech.code,
      source: [
        sheet.shortName,
        'tháng ${sheet.monthOf(tech)}',
        'dòng ${tech.row}',
      ].join(', '),
      table: [
        'BẢNG THÔNG SỐ CÔNG NGHỆ CHUẨN (từ Excel)',
        'Mã hàng: ${tech.code}',
        if (tech.count.isNotEmpty) 'Chỉ số: ${tech.count}',
        'BẮT BUỘC SO (${count(must)} thông số):',
        ...must,
        if (extra.isNotEmpty) ...[
          'SO NẾU THẤY TRONG ẢNH (${count(extra)} thông số):',
          ...extra,
        ],
        if (notes.isNotEmpty)
          'Ghi chú trong Excel (để tham khảo, không phải giá trị cài): ${notes.join('; ')}',
      ].join('\n'),
    );
  }

  Map<String, dynamic> toJson() =>
      {'name': name, 'source': source, 'table': table};

  static AiTechReference? fromJson(Object? json) {
    if (json is! Map) return null;
    final name = json['name'];
    final table = json['table'];
    if (name is! String || table is! String) return null;
    return AiTechReference(
      name: name,
      source: (json['source'] as String?) ?? '',
      table: table,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is AiTechReference &&
      other.name == name &&
      other.source == source &&
      other.table == table;

  @override
  int get hashCode => Object.hash(name, source, table);
}
