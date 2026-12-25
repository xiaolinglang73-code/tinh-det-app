import '../utils/vietnamese_search.dart';

/// Một dòng thông số tốc độ của mã hàng trên máy dệt.
class SpeedEntry {
  final String id;
  final String sheetName;
  final int year;
  final String month;
  final String day;
  final int rowOrder;
  final String machine;
  final String group;
  final String fiberType;
  final String yarnCount;
  final String productCode;
  final String tension;
  final String speed;
  final String acceleration;
  final String minSpeed;
  final String note;
  final DateTime updatedAt;

  /// Dòng Excel đã được sửa tay: nhập lại file không được ghi đè.
  final bool isEdited;

  SpeedEntry({
    required this.id,
    required this.sheetName,
    this.year = 0,
    this.month = '',
    this.day = '',
    this.rowOrder = 0,
    this.machine = '',
    this.group = '',
    this.fiberType = '',
    this.yarnCount = '',
    this.productCode = '',
    this.tension = '',
    this.speed = '',
    this.acceleration = '',
    this.minSpeed = '',
    this.note = '',
    required this.updatedAt,
    this.isEdited = false,
  });

  static final RegExp _punctuationRegex = RegExp(r'[\s\-_/.,()]+');

  late final int? machineInt = int.tryParse(machine.trim());

  late final int? speedInt = _parseSpeedInt(speed);

  late final String formattedMachine = _buildFormattedMachine(machine);

  late final String dateLabel = _buildDateLabel(month, day);

  /// Khóa số YYYYMMDD dùng để sắp xếp nhanh từ mới nhất đến cũ nhất.
  late final int dateSortKey = computeDateSortKey(
    year: year,
    month: month,
    day: day,
  );

  late final String searchableText = [
    productCode,
    machine,
    formattedMachine,
    group,
    fiberType,
    yarnCount,
    speed,
    tension,
    acceleration,
    minSpeed,
    sheetName,
    note,
    dateLabel,
  ].where((part) => part.trim().isNotEmpty).join(' ');

  late final String normalizedSearch = VietnameseSearch.normalize(
    searchableText,
  );

  late final String compactSearch = normalizedSearch.replaceAll(
    _punctuationRegex,
    '',
  );

  /// Dòng do người dùng tự thêm hoặc đã sửa, không có trong file Excel.
  bool get isManual => isEdited || id.startsWith('manual_');

  /// Tính sẵn phần tốn thời gian ở isolate để lần gõ tìm đầu tiên không khựng.
  void warmUp() {
    compactSearch;
    dateSortKey;
  }

  static int? _parseSpeedInt(String rawSpeed) {
    final clean = rawSpeed.trim().replaceAll(',', '.');
    final asInt = int.tryParse(clean);
    if (asInt != null) return asInt;
    final asDouble = double.tryParse(clean);
    return asDouble?.round();
  }

  static String _buildFormattedMachine(String rawMachine) {
    final m = rawMachine.trim();
    if (m.isEmpty) return '';
    if (RegExp(r'^\d+$').hasMatch(m)) {
      return 'Máy $m';
    }
    if (m.toLowerCase().startsWith('máy') ||
        m.toLowerCase().startsWith('may')) {
      return m;
    }
    return 'Máy $m';
  }

  static String _buildDateLabel(String rawMonth, String rawDay) {
    final d = rawDay.trim();
    final m = rawMonth.trim();
    if (d.isEmpty && m.isEmpty) return '';
    if (d.contains('/') || d.contains('-')) return d;
    if (d.isNotEmpty && m.isNotEmpty) return '$d/$m';
    if (d.isNotEmpty) return d;
    return 'Th$m';
  }

  /// Tách câu truy vấn thành token chuẩn hóa một lần trước khi lọc hàng loạt.
  static ({List<String> tokens, List<String> compactTokens}) prepareQuery(
    String query,
  ) {
    final qNorm = VietnameseSearch.normalize(query);
    if (qNorm.isEmpty) {
      return (tokens: const [], compactTokens: const []);
    }
    final tokens = qNorm
        .split(' ')
        .where((t) => t.isNotEmpty)
        .toList(growable: false);
    final compactTokens = tokens
        .map((t) => t.replaceAll(_punctuationRegex, ''))
        .toList(growable: false);
    return (tokens: tokens, compactTokens: compactTokens);
  }

  /// Kiểm tra khớp truy vấn đã chuẩn hóa trước — O(1) không cấp phát chuỗi mới.
  bool matchesPreparedQuery(
    List<String> tokens,
    List<String> compactTokens,
  ) {
    if (tokens.isEmpty) return true;
    for (var i = 0; i < tokens.length; i++) {
      final token = tokens[i];
      final compact = compactTokens[i];
      final matchesRaw = normalizedSearch.contains(token);
      final matchesCompact =
          compact.isNotEmpty && compactSearch.contains(compact);
      if (!matchesRaw && !matchesCompact) {
        return false;
      }
    }
    return true;
  }

  bool matchesQuery(String query) {
    final prepared = prepareQuery(query);
    return matchesPreparedQuery(prepared.tokens, prepared.compactTokens);
  }

  static const String _importIdPrefix = 'xl2|';

  /// Khóa nhận diện dòng Excel theo nội dung (sheet, ngày, máy, nhóm, mã hàng),
  /// không phụ thuộc vị trí dòng trong file.
  String get _importKeyBase {
    final date = dateSortKey % 10000 == 0 ? 0 : dateSortKey;
    return '$_importIdPrefix${[
      sheetName.trim(),
      date,
      machine.trim().toUpperCase(),
      group.trim().toUpperCase(),
      productCode.trim().toUpperCase(),
    ].join('|')}';
  }

  /// Dòng nhập từ Excel bằng bản cũ có id dạng `sheet_dòng_mã_máy`.
  bool get _hasLegacyImportId =>
      id.startsWith('${sheetName}_${rowOrder - 1}_');

  /// Gán id theo nội dung cho dòng vừa đọc từ Excel và dòng do bản cũ nhập.
  /// Các dòng giống hệt nhau được đánh số thứ tự để không đè lên nhau.
  static List<SpeedEntry> withImportIds(List<SpeedEntry> entries) {
    final used = <String>{
      for (final e in entries)
        if (e.id.startsWith(_importIdPrefix)) e.id,
    };
    final counts = <String, int>{};
    return [
      for (final e in entries)
        if (e._hasLegacyImportId)
          e.copyWith(id: _nextImportId(e._importKeyBase, used, counts))
        else
          e,
    ];
  }

  static String _nextImportId(
    String base,
    Set<String> used,
    Map<String, int> counts,
  ) {
    var n = (counts[base] ?? 0) + 1;
    while (!used.add('$base|$n')) {
      n++;
    }
    counts[base] = n;
    return '$base|$n';
  }

  /// So nội dung, bỏ qua thời điểm sửa và dấu đã sửa tay.
  bool hasSameContentAs(SpeedEntry other) {
    Map<String, dynamic> content(SpeedEntry e) => e.toJson()
      ..remove('updatedAt')
      ..remove('isEdited');
    final a = content(this);
    final b = content(other);
    return a.keys.every((k) => a[k] == b[k]);
  }

  /// Gộp [incoming] vào [existing]. Dòng có ở cả hai nơi thì lấy bản mới, trừ khi
  /// [keepExisting] trả về `true` (mặc định: dòng đã sửa tay).
  static List<SpeedEntry> merge(
    List<SpeedEntry> existing,
    List<SpeedEntry> incoming, {
    bool Function(SpeedEntry current, SpeedEntry incoming)? keepExisting,
  }) {
    final result = <String, SpeedEntry>{
      for (final e in withImportIds(existing)) e.id: e,
    };
    for (final e in withImportIds(incoming)) {
      final current = result[e.id];
      final keep = current != null &&
          (keepExisting?.call(current, e) ?? current.isEdited);
      if (!keep) result[e.id] = e;
    }
    return result.values.toList();
  }

  /// So sánh hai bản ghi theo thứ tự **mới nhất đến cũ nhất**.
  static int compareNewestFirst(SpeedEntry a, SpeedEntry b) {
    final dateCmp = b.dateSortKey.compareTo(a.dateSortKey);
    if (dateCmp != 0) return dateCmp;
    final updatedCmp = b.updatedAt.compareTo(a.updatedAt);
    if (updatedCmp != 0) return updatedCmp;
    return b.rowOrder.compareTo(a.rowOrder);
  }

  static int computeDateSortKey({
    int year = 0,
    required String month,
    required String day,
  }) {
    var m = int.tryParse(month.trim()) ?? 0;
    var d = 0;
    var y = year;

    final cleanDay = day.trim();
    if (cleanDay.contains('/') || cleanDay.contains('-')) {
      final parts = cleanDay.split(RegExp(r'[/\-]'));
      if (parts.isNotEmpty) {
        d = int.tryParse(parts[0].replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
      }
      if (parts.length >= 2 && m == 0) {
        m = int.tryParse(parts[1].replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
      }
      if (parts.length >= 3 && y == 0) {
        y = int.tryParse(parts[2].replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
      }
    } else {
      d = int.tryParse(cleanDay.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
    }

    if (y == 0 && m == 0 && d == 0) return 0;
    return (y * 10000) + (m * 100) + d;
  }

  SpeedEntry copyWith({
    String? id,
    String? sheetName,
    int? year,
    String? month,
    String? day,
    int? rowOrder,
    String? machine,
    String? group,
    String? fiberType,
    String? yarnCount,
    String? productCode,
    String? tension,
    String? speed,
    String? acceleration,
    String? minSpeed,
    String? note,
    DateTime? updatedAt,
    bool? isEdited,
  }) {
    return SpeedEntry(
      id: id ?? this.id,
      sheetName: sheetName ?? this.sheetName,
      year: year ?? this.year,
      month: month ?? this.month,
      day: day ?? this.day,
      rowOrder: rowOrder ?? this.rowOrder,
      machine: machine ?? this.machine,
      group: group ?? this.group,
      fiberType: fiberType ?? this.fiberType,
      yarnCount: yarnCount ?? this.yarnCount,
      productCode: productCode ?? this.productCode,
      tension: tension ?? this.tension,
      speed: speed ?? this.speed,
      acceleration: acceleration ?? this.acceleration,
      minSpeed: minSpeed ?? this.minSpeed,
      note: note ?? this.note,
      updatedAt: updatedAt ?? this.updatedAt,
      isEdited: isEdited ?? this.isEdited,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'sheetName': sheetName,
      'year': year,
      'month': month,
      'day': day,
      'rowOrder': rowOrder,
      'machine': machine,
      'group': group,
      'fiberType': fiberType,
      'yarnCount': yarnCount,
      'productCode': productCode,
      'tension': tension,
      'speed': speed,
      'acceleration': acceleration,
      'minSpeed': minSpeed,
      'note': note,
      if (isEdited) 'isEdited': true,
      'updatedAt': updatedAt.toIso8601String(),
    };
  }

  factory SpeedEntry.fromJson(Map<String, dynamic> json) {
    return SpeedEntry(
      id: (json['id'] as String?) ?? '',
      sheetName: (json['sheetName'] as String?) ?? '',
      year: (json['year'] as int?) ?? 0,
      month: (json['month'] as String?) ?? '',
      day: (json['day'] as String?) ?? '',
      rowOrder: (json['rowOrder'] as int?) ?? 0,
      machine: (json['machine'] as String?) ?? '',
      group: (json['group'] as String?) ?? '',
      fiberType: (json['fiberType'] as String?) ?? '',
      yarnCount: (json['yarnCount'] as String?) ?? '',
      productCode: (json['productCode'] as String?) ?? '',
      tension: (json['tension'] as String?) ?? '',
      speed: (json['speed'] as String?) ?? '',
      acceleration: (json['acceleration'] as String?) ?? '',
      minSpeed: (json['minSpeed'] as String?) ?? '',
      note: (json['note'] as String?) ?? '',
      isEdited: json['isEdited'] == true,
      updatedAt:
          DateTime.tryParse((json['updatedAt'] as String?) ?? '') ??
          DateTime.now(),
    );
  }
}

/// Thông tin tóm tắt của một sheet trong bảng tốc độ đã lưu.
class SpeedSheetSummary {
  final String name;
  final String bannerNote;
  final int rowCount;
  final bool hasHeader;

  const SpeedSheetSummary({
    required this.name,
    this.bannerNote = '',
    this.rowCount = 0,
    this.hasHeader = true,
  });

  Map<String, dynamic> toJson() {
    return {
      'name': name,
      'bannerNote': bannerNote,
      'rowCount': rowCount,
      'hasHeader': hasHeader,
    };
  }

  factory SpeedSheetSummary.fromJson(Map<String, dynamic> json) {
    return SpeedSheetSummary(
      name: (json['name'] as String?) ?? '',
      bannerNote: (json['bannerNote'] as String?) ?? '',
      rowCount: (json['rowCount'] as int?) ?? 0,
      hasHeader: (json['hasHeader'] as bool?) ?? true,
    );
  }
}

/// Toàn bộ dữ liệu bảng tốc độ đang lưu offline trong ứng dụng.
class SpeedDataset {
  final String sourceFileName;
  final DateTime? importedAt;
  final List<SpeedSheetSummary> sheets;
  final List<SpeedEntry> entries;

  const SpeedDataset({
    this.sourceFileName = '',
    this.importedAt,
    this.sheets = const [],
    this.entries = const [],
  });

  bool get isEmpty => entries.isEmpty;

  SpeedDataset copyWith({
    String? sourceFileName,
    DateTime? importedAt,
    List<SpeedSheetSummary>? sheets,
    List<SpeedEntry>? entries,
  }) {
    return SpeedDataset(
      sourceFileName: sourceFileName ?? this.sourceFileName,
      importedAt: importedAt ?? this.importedAt,
      sheets: sheets ?? this.sheets,
      entries: entries ?? this.entries,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'sourceFileName': sourceFileName,
      'importedAt': importedAt?.toIso8601String(),
      'sheets': sheets.map((s) => s.toJson()).toList(),
      'entries': entries.map((e) => e.toJson()).toList(),
    };
  }

  factory SpeedDataset.fromJson(Map<String, dynamic> json) {
    final rawSheets = json['sheets'];
    final rawEntries = json['entries'];
    return SpeedDataset(
      sourceFileName: (json['sourceFileName'] as String?) ?? '',
      importedAt: DateTime.tryParse((json['importedAt'] as String?) ?? ''),
      sheets: rawSheets is List
          ? rawSheets
                .whereType<Map<String, dynamic>>()
                .map(SpeedSheetSummary.fromJson)
                .toList()
          : const [],
      entries: rawEntries is List
          ? rawEntries
                .whereType<Map<String, dynamic>>()
                .map(SpeedEntry.fromJson)
                .where((e) => e.productCode.isNotEmpty || e.speed.isNotEmpty)
                .toList()
          : const [],
    );
  }
}
