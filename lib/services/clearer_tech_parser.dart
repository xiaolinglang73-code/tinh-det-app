part of 'speed_excel_parser.dart';

typedef _TechCell = ({String text, bool isPercent});

/// Đọc file Excel tổng hợp công nghệ máy ống: tiêu đề nhiều tầng (nhóm / tên /
/// đơn vị), mỗi dòng là một mã hàng. Lấy cả các dòng đang bị lọc ẩn trong Excel.
class ClearerTechParser {
  ClearerTechParser._();

  static const int _headerScanRows = 15;

  static List<ClearerSheet> parse(
    Uint8List bytes, {
    required String sourceFile,
    DateTime? importedAt,
  }) {
    final archive = SpeedExcelParser._decodeArchive(bytes);
    final meta = SpeedExcelParser._loadWorkbookMeta(archive);
    final strings = SpeedExcelParser._loadSharedStrings(archive);
    final percentStyles = _loadPercentStyles(archive);
    final result = <ClearerSheet>[];

    for (final sheet in meta.sheets) {
      final file =
          SpeedExcelParser._findArchiveFile(archive, sheet.xmlPath);
      if (file == null) continue;
      final rows = _readRows(
        utf8.decode(SpeedExcelParser._archiveBytes(file), allowMalformed: true),
        strings,
        percentStyles,
      );
      final parsed = _parseSheet(
        name: sheet.name,
        rows: rows,
        comments: _loadComments(archive, sheet.xmlPath),
        sourceFile: sourceFile,
        importedAt: importedAt ?? DateTime.now(),
      );
      if (parsed != null) result.add(parsed);
    }
    return result;
  }

  /// File tổng hợp công nghệ: có tiêu đề 品种 cùng nhóm NSL hoặc 通道设定.
  /// Dùng để không đọc nhầm file này thành bảng tốc độ.
  static bool isTechWorkbook(Uint8List bytes) {
    final headers = SpeedExcelParser._loadSharedStrings(
      SpeedExcelParser._decodeArchive(bytes),
    ).map((s) => s.trim()).toSet();
    return headers.contains('品种') &&
        (headers.contains('NSL') || headers.contains('通道设定'));
  }

  // ---------------------------------------------------------------- bố cục

  static ClearerSheet? _parseSheet({
    required String name,
    required Map<int, Map<int, _TechCell>> rows,
    required Map<(int, int), String> comments,
    required String sourceFile,
    required DateTime importedAt,
  }) {
    final rowNumbers = rows.keys.toList()..sort();

    // Dòng tiêu đề trên cùng có cột mã hàng và ít nhất một nhóm thông số.
    int? headerRow;
    int? codeColumn;
    for (final r in rowNumbers.take(_headerScanRows)) {
      final cells = rows[r]!;
      final code = cells.entries
          .where((e) => _fieldOf(e.value.text) == _TechField.code)
          .firstOrNull;
      final hasSettings = cells.values.any(
        (c) => c.text == 'NSL' || c.text == '通道设定',
      );
      if (code != null && hasSettings) {
        headerRow = r;
        codeColumn = code.key;
        break;
      }
    }
    if (headerRow == null) return null;

    // Ô mã hàng gộp dọc nên các dòng tiêu đề phụ để trống cột này.
    final after = rowNumbers.where((r) => r > headerRow!);
    final firstData =
        after.where((r) => rows[r]!.containsKey(codeColumn)).firstOrNull;
    if (firstData == null) return null;
    final subHeaders = [
      for (final r in after)
        if (r < firstData) rows[r]!,
    ];
    final names = subHeaders.isEmpty ? const <int, _TechCell>{} : subHeaders[0];
    final units =
        subHeaders.length < 2 ? const <int, _TechCell>{} : subHeaders[1];
    final top = rows[headerRow]!;

    final lastColumn = [
      for (final r in rowNumbers)
        if (rows[r]!.isNotEmpty) rows[r]!.keys.reduce(math.max),
    ].reduce(math.max);

    final fields = <int, _TechField>{};
    final columns = <ClearerColumn>[];
    final columnIndex = <int, int>{};
    String group = '';
    String label = '';
    _TechField? field;
    for (var c = 0; c <= lastColumn; c++) {
      final topText = top[c]?.text;
      if (topText != null) {
        field = _fieldOf(topText);
        group = _translate(topText);
        label = '';
      } else if (field == _TechField.spin) {
        // Cột chỉ số nằm ngay sau "纺纱形式" thường không có tiêu đề.
        field = _TechField.count;
      } else if (field != null && field != _TechField.remark) {
        continue;
      }
      if (field != null) {
        fields[c] = field;
        continue;
      }
      if (group.isEmpty) continue;
      if (names[c] != null) label = _translate(names[c]!.text);
      var unit = units[c]?.text ?? '';
      final next = units[c + 1]?.text;
      if (unit.isEmpty &&
          names[c] != null &&
          names[c + 1] == null &&
          (next == 'cm' || next == 'm')) {
        unit = '%';
      }
      if (unit.length > 4) unit = '';
      columnIndex[c] = columns.length;
      columns.add(
        ClearerColumn(
          group: group,
          name: label.isEmpty ? group : label,
          unit: unit,
        ),
      );
    }

    final percentColumns = <int>{
      for (final r in after)
        for (final e in rows[r]!.entries)
          if (e.value.isPercent) e.key,
    };

    final commentsByRow = <int, Map<int, String>>{};
    for (final MapEntry(:key, :value) in comments.entries) {
      (commentsByRow[key.$1] ??= {})[key.$2] = value;
    }

    final items = <ClearerTech>[];
    for (final r in after) {
      if (r < firstData) continue;
      final item = _parseItem(
        row: r,
        cells: rows[r]!,
        fields: fields,
        columns: columns,
        columnIndex: columnIndex,
        percentColumns: percentColumns,
        comments: commentsByRow[r] ?? const {},
      );
      if (item != null) items.add(item);
    }
    if (items.isEmpty) return null;
    return ClearerSheet(
      name: name.trim(),
      sourceFile: sourceFile,
      importedAt: importedAt,
      columns: columns,
      items: items,
    );
  }

  static ClearerTech? _parseItem({
    required int row,
    required Map<int, _TechCell> cells,
    required Map<int, _TechField> fields,
    required List<ClearerColumn> columns,
    required Map<int, int> columnIndex,
    required Set<int> percentColumns,
    required Map<int, String> comments,
  }) {
    final main = <_TechField, String>{};
    final values = <int, String>{};
    final notes = <String>[];

    for (final e in cells.entries) {
      final field = fields[e.key];
      if (field != null) {
        final previous = main[field];
        main[field] =
            previous == null ? e.value.text : '$previous\n${e.value.text}';
      } else {
        final index = columnIndex[e.key];
        if (index == null) continue;
        values[index] = _withUnit(
          e.value,
          columns[index].unit,
          isPercentColumn: percentColumns.contains(e.key),
        );
      }
    }

    String get(_TechField f) => main[f] ?? '';
    var code = get(_TechField.code).replaceAll(RegExp(r'\s+'), ' ');
    if (code.isEmpty) {
      // Vài dòng quên ghi mã hàng nhưng vẫn đủ thông số.
      code = [get(_TechField.cotton), get(_TechField.spin), get(_TechField.count)]
          .where((s) => s.isNotEmpty)
          .join(' ');
      if (values.length < 5 || code.isEmpty) return null;
      code = '$code (thiếu mã hàng)';
    }

    for (final MapEntry(:key, :value) in comments.entries) {
      final label = switch (fields[key]) {
        final f? => f.label,
        null => columnIndex[key] == null
            ? ''
            : columns[columnIndex[key]!].name,
      };
      notes.add(label.isEmpty ? value : '$label: $value');
    }

    return ClearerTech(
      row: row,
      code: code,
      month: int.tryParse(get(_TechField.month)),
      cotton: get(_TechField.cotton),
      spin: get(_TechField.spin),
      count: get(_TechField.count),
      customer: get(_TechField.customer),
      tension: get(_TechField.tension),
      speed: get(_TechField.speed),
      remark: get(_TechField.remark),
      cellNotes: notes,
      values: values,
    );
  }

  static String _withUnit(
    _TechCell cell,
    String unit, {
    required bool isPercentColumn,
  }) {
    final number = double.tryParse(cell.text);
    if (number == null || cell.isPercent || unit.isEmpty) return cell.text;
    if (unit != '%') return '${cell.text} $unit';
    // Ô quên định dạng % trong cột phần trăm: 0.16 nghĩa là 16%.
    if (isPercentColumn && number > 0 && number < 1) {
      return '${_number(number * 100)}%';
    }
    return '${cell.text}%';
  }

  // ---------------------------------------------------------------- đọc XML

  static Map<int, Map<int, _TechCell>> _readRows(
    String xml,
    List<String> strings,
    Set<int> percentStyles,
  ) {
    final rows = <int, Map<int, _TechCell>>{};
    var row = 0;
    var column = -1;
    var type = '';
    var style = 0;
    var capture = false;
    final buffer = StringBuffer();

    for (final event in parseEvents(xml)) {
      if (event is XmlStartElementEvent) {
        switch (event.localName) {
          case 'row':
            row = int.tryParse(_attribute(event, 'r')) ?? row + 1;
            column = -1;
          case 'c':
            final ref = _attribute(event, 'r');
            column = ref.isEmpty
                ? column + 1
                : SpeedExcelParser._parseColumnIndex(ref);
            type = _attribute(event, 't');
            style = int.tryParse(_attribute(event, 's')) ?? 0;
            buffer.clear();
          case 'v' || 't':
            capture = !event.isSelfClosing;
        }
      } else if (event is XmlTextEvent) {
        if (capture) buffer.write(event.value);
      } else if (event is XmlCDATAEvent) {
        if (capture) buffer.write(event.value);
      } else if (event is XmlEndElementEvent) {
        switch (event.localName) {
          case 'v' || 't':
            capture = false;
          case 'c':
            final cell = _cell(
              buffer.toString(),
              type,
              strings,
              percentStyles.contains(style),
            );
            buffer.clear();
            if (cell != null) (rows[row] ??= {})[column] = cell;
          case 'sheetData':
            return rows;
        }
      }
    }
    return rows;
  }

  static _TechCell? _cell(
    String raw,
    String type,
    List<String> strings,
    bool percent,
  ) {
    var text = raw.trim();
    if (text.isEmpty || type == 'e') return null;
    if (type == 's') {
      final index = int.tryParse(text);
      if (index == null || index < 0 || index >= strings.length) return null;
      text = _tidy(strings[index]);
      return text.isEmpty ? null : (text: text, isPercent: false);
    }
    final number = type.isEmpty || type == 'n' ? double.tryParse(text) : null;
    if (number == null) {
      text = _tidy(text);
      return text.isEmpty ? null : (text: text, isPercent: false);
    }
    return (
      text: percent ? '${_number(number * 100)}%' : _number(number),
      isPercent: percent,
    );
  }

  /// Bỏ sai số nhị phân của Excel (2.2999999999999998 -> 2.3).
  static String _number(double value) {
    final text = value.toStringAsFixed(4);
    return text.contains('.')
        ? text.replaceFirst(RegExp(r'\.?0+$'), '')
        : text;
  }

  static String _tidy(String raw) => raw
      .replaceAll('\r', '')
      .split('\n')
      .map((l) => l.replaceAll(RegExp(r'[ \t\u00A0]+'), ' ').trim())
      .where((l) => l.isNotEmpty)
      .join('\n');

  static String _attribute(XmlStartElementEvent event, String name) {
    for (final a in event.attributes) {
      if (a.localName == name) return a.value;
    }
    return '';
  }

  static Set<int> _loadPercentStyles(Archive archive) {
    final file = SpeedExcelParser._findArchiveFile(archive, 'xl/styles.xml');
    if (file == null) return const {};
    final percentFormats = <int>{9, 10};
    final styles = <int>{};
    var inCellXfs = false;
    var index = 0;
    for (final event in parseEvents(
      utf8.decode(SpeedExcelParser._archiveBytes(file), allowMalformed: true),
    )) {
      if (event is XmlStartElementEvent) {
        if (event.localName == 'numFmt') {
          final id = int.tryParse(_attribute(event, 'numFmtId'));
          if (id != null && _attribute(event, 'formatCode').contains('%')) {
            percentFormats.add(id);
          }
        } else if (event.localName == 'cellXfs') {
          inCellXfs = !event.isSelfClosing;
        } else if (inCellXfs && event.localName == 'xf') {
          final id = int.tryParse(_attribute(event, 'numFmtId')) ?? 0;
          if (percentFormats.contains(id)) styles.add(index);
          index++;
        }
      } else if (event is XmlEndElementEvent && event.localName == 'cellXfs') {
        break;
      }
    }
    return styles;
  }

  /// Comment theo (dòng, cột). Bỏ tên người viết ở đầu như "Nguyen :".
  static Map<(int, int), String> _loadComments(
    Archive archive,
    String sheetPath,
  ) {
    final rels = SpeedExcelParser._findArchiveFile(
      archive,
      '${p.posix.dirname(sheetPath)}/_rels/${p.posix.basename(sheetPath)}.rels',
    );
    if (rels == null) return const {};
    String? target;
    for (final event in parseEvents(
      utf8.decode(SpeedExcelParser._archiveBytes(rels), allowMalformed: true),
    )) {
      if (event is XmlStartElementEvent &&
          _attribute(event, 'Type').endsWith('/comments')) {
        target = _attribute(event, 'Target');
      }
    }
    if (target == null) return const {};
    final path = target.startsWith('/')
        ? target.substring(1)
        : p.posix.normalize(p.posix.join(p.posix.dirname(sheetPath), target));
    final file = SpeedExcelParser._findArchiveFile(archive, path);
    if (file == null) return const {};

    final result = <(int, int), String>{};
    var ref = '';
    var inText = false;
    final buffer = StringBuffer();
    for (final event in parseEvents(
      utf8.decode(SpeedExcelParser._archiveBytes(file), allowMalformed: true),
    )) {
      if (event is XmlStartElementEvent) {
        if (event.localName == 'comment') {
          ref = _attribute(event, 'ref');
          buffer.clear();
        } else if (event.localName == 't') {
          inText = !event.isSelfClosing;
        }
      } else if (event is XmlTextEvent) {
        if (inText) buffer.write(event.value);
      } else if (event is XmlEndElementEvent) {
        if (event.localName == 't') {
          inText = false;
        } else if (event.localName == 'comment') {
          final text = _tidy(buffer.toString())
              .replaceFirst(RegExp(r'^[^\d\n:]{1,24}:\s*'), '')
              .trim();
          final row = int.tryParse(ref.replaceAll(RegExp(r'\D'), ''));
          if (text.isNotEmpty && row != null) {
            result[(row, SpeedExcelParser._parseColumnIndex(ref))] = text;
          }
        }
      }
    }
    return result;
  }

  // ---------------------------------------------------------------- tên cột

  static _TechField? _fieldOf(String header) {
    final key = header.replaceAll(RegExp(r'\s'), '').toLowerCase();
    for (final f in _TechField.values) {
      if (f.headers.contains(key)) return f;
    }
    return null;
  }

  static String _translate(String header) {
    final clean = header.replaceAll(RegExp(r'\s+'), ' ').trim();
    return _headerNames[clean] ?? clean;
  }

  static const Map<String, String> _headerNames = {
    'PF周期纱疵': 'PF - lỗi chu kỳ',
    '灵敏度': 'Độ nhạy',
    '周期个数': 'Số chu kỳ',
    '捻节': 'Mối nối (J)',
    'chiều dài': 'Chiều dài',
    'khóa': 'Khóa',
    'cụm': 'Mức cụm',
    'Chiều dài tối da': 'Chiều dài tối đa',
    '通道设定': 'Cài đặt kênh',
    '捻接': 'Mối nối',
    '错支': 'Sai chỉ số',
    '短错支': 'Sai chỉ số ngắn',
    '短疵群': 'Cụm lỗi ngắn',
    '长疵群': 'Cụm lỗi dài',
    '偏细疵群': 'Cụm lỗi mảnh',
    '分级': 'Phân cấp',
    '上切纱': 'Cắt sợi trên',
    '.+直径差': 'Đường kính +',
    '.直径差': 'Đường kính −',
    '.-直径差': 'Đường kính −',
    '错支长度': 'Chiều dài',
    '直径': 'Đường kính',
    '长度': 'Chiều dài',
    '临看长度': 'Chiều dài theo dõi',
    '疵点数': 'Số lỗi',
    '参考值': 'Tham chiếu',
    '.+极限': 'Giới hạn +',
    '.-极限': 'Giới hạn −',
    '通道分级设定': 'Phân cấp kênh',
    '捻接分级设定': 'Phân cấp mối nối',
    '异纤分级设定': 'Phân cấp xơ ngoại lai',
  };
}

enum _TechField {
  order('STT', {'序号', 'stt'}),
  month('Ngày', {'月份', 'tháng'}),
  cotton('Phối bông', {'配棉', 'phốibông'}),
  spin('Kiểu sợi', {'纺纱形式', 'kiểusợi'}),
  count('Chỉ số', {'支数', 'chỉsố'}),
  customer('Khách / máy', {'客户', '客户车号', 'kháchhàng'}),
  code('Mã hàng', {'品种', 'mãhàng'}),
  tension('Sức căng', {'张力', 'sứccăng'}),
  speed('Tốc độ', {'速度', 'tốcđộ'}),
  remark('Ghi chú', {'备注', 'ghichú'});

  final String label;
  final Set<String> headers;
  const _TechField(this.label, this.headers);
}
