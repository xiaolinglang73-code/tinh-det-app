import '../utils/vietnamese_search.dart';

/// Một cột thông số trong bảng công nghệ (USTER / Loepfe).
class ClearerColumn {
  final String group;
  final String name;
  final String unit;

  const ClearerColumn({
    required this.group,
    required this.name,
    this.unit = '',
  });

  List<String> toJson() => [group, name, unit];

  factory ClearerColumn.fromJson(List<dynamic> json) => ClearerColumn(
        group: '${json[0]}',
        name: '${json[1]}',
        unit: '${json[2]}',
      );
}

/// Công nghệ cài đặt máy ống của một mã hàng, đọc từ một dòng Excel.
class ClearerTech {
  /// Số dòng trong Excel; dòng lớn hơn là công nghệ thêm sau.
  final int row;
  final String code;
  final int? month;
  final String cotton;
  final String spin;
  final String count;
  final String customer;
  final String tension;
  final String speed;
  final String remark;

  /// Ghi chú gắn vào ô (comment) trong Excel.
  final List<String> cellNotes;

  /// Giá trị đã định dạng kèm đơn vị, theo vị trí trong [ClearerSheet.columns].
  final Map<int, String> values;

  ClearerTech({
    required this.row,
    required this.code,
    this.month,
    this.cotton = '',
    this.spin = '',
    this.count = '',
    this.customer = '',
    this.tension = '',
    this.speed = '',
    this.remark = '',
    this.cellNotes = const [],
    this.values = const {},
  });

  late final String normalizedCode =
      VietnameseSearch.normalize(code).replaceAll(',', '.');
  late final String normalizedMeta = VietnameseSearch.normalize(
    [cotton, spin, count, customer, remark, ...cellNotes].join(' '),
  ).replaceAll(',', '.');

  /// Mọi ghi chú của dòng này trong Excel: cột 备注 trước, rồi tới comment ô.
  late final List<String> allNotes = [
    if (remark.isNotEmpty) remark,
    ...cellNotes,
  ];

  /// Ghi chú hiện ở danh sách; bỏ comment ngày vì ngày đã có chỗ riêng.
  late final String listNote = [
    for (final note in allNotes)
      if (dateNote == null || !note.startsWith('Ngày:')) note,
  ].join('; ').replaceAll('\n', '; ');

  /// Ngày ghi trong comment của ô tháng, dạng "25/12"; `null` nếu không có.
  late final String? dateNote = () {
    for (final note in cellNotes) {
      if (!note.startsWith('Ngày:')) continue;
      final m = RegExp(r'(\d{1,2})\s*[/,.-]\s*(\d{1,2})').firstMatch(note);
      if (m == null) continue;
      final day = int.parse(m.group(1)!);
      final month = int.parse(m.group(2)!);
      if (day >= 1 && day <= 31 && month >= 1 && month <= 12) {
        return '$day/$month';
      }
    }
    return null;
  }();

  Map<String, dynamic> toJson() => {
        'row': row,
        'code': code,
        if (month != null) 'month': month,
        if (cotton.isNotEmpty) 'cotton': cotton,
        if (spin.isNotEmpty) 'spin': spin,
        if (count.isNotEmpty) 'count': count,
        if (customer.isNotEmpty) 'customer': customer,
        if (tension.isNotEmpty) 'tension': tension,
        if (speed.isNotEmpty) 'speed': speed,
        if (remark.isNotEmpty) 'remark': remark,
        if (cellNotes.isNotEmpty) 'notes': cellNotes,
        'values': {for (final e in values.entries) '${e.key}': e.value},
      };

  factory ClearerTech.fromJson(Map<String, dynamic> json) {
    String text(String key) => (json[key] as String?) ?? '';
    return ClearerTech(
      row: (json['row'] as int?) ?? 0,
      code: text('code'),
      month: json['month'] as int?,
      cotton: text('cotton'),
      spin: text('spin'),
      count: text('count'),
      customer: text('customer'),
      tension: text('tension'),
      speed: text('speed'),
      remark: text('remark'),
      cellNotes: [
        for (final n in (json['notes'] as List?) ?? const []) '$n',
      ],
      values: {
        for (final e in ((json['values'] as Map?) ?? const {}).entries)
          int.parse('${e.key}'): '${e.value}',
      },
    );
  }
}

class ClearerSheet {
  final String name;
  final String sourceFile;
  final DateTime importedAt;
  final List<ClearerColumn> columns;
  final List<ClearerTech> items;

  ClearerSheet({
    required this.name,
    required this.sourceFile,
    required this.importedAt,
    required this.columns,
    required this.items,
  });

  /// Tháng và thứ tự thời gian của từng dòng. Excel được ghi thêm dần xuống dưới:
  /// - Đang tháng 12 mà các dòng dưới về tháng 1 là đã sang năm mới.
  /// - Ô tháng vượt xa các dòng xung quanh (công nghệ năm trước, gõ nhầm) được
  ///   tính theo các dòng đó thay vì nhảy lên đầu danh sách.
  late final Map<ClearerTech, ({int month, int order})> _timeline = () {
    const reach = 5;
    final result = Map<ClearerTech, ({int month, int order})>.identity();
    final yearStarts = _yearStarts(reach);
    for (var y = 0; y < yearStarts.length; y++) {
      final start = yearStarts[y];
      final end = y + 1 < yearStarts.length ? yearStarts[y + 1] : items.length;
      for (var i = start; i < end; i++) {
        final around = [
          for (var j = i - reach; j <= i + reach; j++)
            if (j != i && j >= start && j < end && items[j].month != null)
              items[j].month!,
        ];
        final own = items[i].month;
        final typical = around.isEmpty ? own ?? 1 : _median(around);
        final month = own == null || own - typical > 2 ? typical : own;
        result[items[i]] = (month: month, order: y * 12 + month);
      }
    }
    return result;
  }();

  /// Vị trí dòng đầu tiên của từng năm trong bảng.
  List<int> _yearStarts(int reach) {
    final starts = [0];
    for (var i = 1; i < items.length; i++) {
      if ((items[i].month ?? 12) > 2) continue;
      final before = [
        for (var j = i - 1; j >= starts.last && j >= i - reach; j--)
          if (items[j].month != null) items[j].month!,
      ];
      final after = [
        for (var j = i; j < items.length && j < i + reach; j++)
          if (items[j].month != null) items[j].month!,
      ];
      final endedYear = before.length < 3
          ? before.isNotEmpty && before.every((m) => m >= 11)
          : _median(before) >= 11;
      if (endedYear && _median(after) <= 2) starts.add(i);
    }
    return starts;
  }

  static int _median(List<int> values) =>
      ([...values]..sort())[values.length ~/ 2];

  int monthOf(ClearerTech tech) => _timeline[tech]?.month ?? tech.month ?? 1;

  int _orderOf(ClearerTech tech) => _timeline[tech]?.order ?? monthOf(tech);

  /// Đủ mọi dòng của Excel, mới nhất đứng đầu: theo tháng, rồi theo dòng ghi sau.
  late final List<ClearerTech> newestFirst = [...items]..sort((a, b) {
      final byMonth = _orderOf(b).compareTo(_orderOf(a));
      return byMonth != 0 ? byMonth : b.row.compareTo(a.row);
    });

  late final Map<String, List<ClearerTech>> _byCode = () {
    final result = <String, List<ClearerTech>>{};
    for (final t in newestFirst) {
      (result[t.normalizedCode] ??= []).add(t);
    }
    return result;
  }();

  /// Các dòng cùng mã hàng trong bảng này, mới nhất đứng đầu.
  List<ClearerTech> versionsOf(ClearerTech tech) =>
      _byCode[tech.normalizedCode] ?? [tech];

  /// Đã có dòng mới hơn cho cùng mã hàng.
  bool isOutdated(ClearerTech tech) => !identical(versionsOf(tech).first, tech);

  /// Tên tab gọn: bỏ năm ở đầu.
  String get shortName => displayName
      .replaceFirst(RegExp(r'^20\d\d\s+'), '')
      .replaceFirst('tổng hợp xưởng', 'XƯỞNG');

  /// Tên bảng dễ đọc hơn khi tên sheet viết bằng tiếng Trung.
  String get displayName => name
      .replaceAll(RegExp('络[菲非]'), ' LOEPFE ')
      .replaceAll('自络工艺汇总', ' tổng hợp ')
      .replaceAll('自络工艺', ' ')
      .replaceAll('一期', ' xưởng 1 ')
      .replaceAll('二期', ' xưởng 2 ')
      .replaceAll('年', ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

  /// Thông số của [tech] gom theo nhóm, bỏ các ô trống. Cột liền nhau cùng tên
  /// (như NSL1 % và NSL1 cm) nằm chung một dòng.
  List<({String group, List<(String name, List<String> values)> rows})>
      groupsOf(
    ClearerTech tech,
  ) {
    final result = <({String group, List<(String, List<String>)> rows})>[];
    ClearerColumn? previous;
    for (var i = 0; i < columns.length; i++) {
      final value = tech.values[i];
      if (value == null) continue;
      final column = columns[i];
      if (result.isEmpty || result.last.group != column.group) {
        result.add((group: column.group, rows: []));
        previous = null;
      }
      final rows = result.last.rows;
      if (previous != null && previous.name == column.name) {
        rows.last.$2.add(value);
      } else {
        rows.add((column.name, [value]));
      }
      previous = column;
    }
    return result;
  }

  Map<String, dynamic> toJson() => {
        'name': name,
        'sourceFile': sourceFile,
        'importedAt': importedAt.toIso8601String(),
        'columns': [for (final c in columns) c.toJson()],
        'items': [for (final t in items) t.toJson()],
      };

  factory ClearerSheet.fromJson(Map<String, dynamic> json) => ClearerSheet(
        name: (json['name'] as String?) ?? '',
        sourceFile: (json['sourceFile'] as String?) ?? '',
        importedAt: DateTime.tryParse((json['importedAt'] as String?) ?? '') ??
            DateTime(2000),
        columns: [
          for (final c in (json['columns'] as List?) ?? const [])
            ClearerColumn.fromJson(c as List),
        ],
        items: [
          for (final t in (json['items'] as List?) ?? const [])
            ClearerTech.fromJson(Map<String, dynamic>.from(t as Map)),
        ],
      );
}

/// Toàn bộ công nghệ nhập từ Excel.
class ClearerLibrary {
  final List<ClearerSheet> sheets;

  const ClearerLibrary([this.sheets = const []]);

  int get count => sheets.fold(0, (sum, s) => sum + s.items.length);

  /// Bảng trùng tên được thay bằng bản trong [incoming], các bảng khác giữ nguyên.
  ClearerLibrary withSheets(List<ClearerSheet> incoming) {
    final byName = {for (final s in sheets) s.name: s};
    for (final s in incoming) {
      byName[s.name] = s;
    }
    return ClearerLibrary(byName.values.toList());
  }

  Map<String, dynamic> toJson() => {
        'sheets': [for (final s in sheets) s.toJson()],
      };

  factory ClearerLibrary.fromJson(Map<String, dynamic> json) => ClearerLibrary([
        for (final s in (json['sheets'] as List?) ?? const [])
          ClearerSheet.fromJson(Map<String, dynamic>.from(s as Map)),
      ]);
}
