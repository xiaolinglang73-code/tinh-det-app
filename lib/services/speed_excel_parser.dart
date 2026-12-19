import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:excel/excel.dart';
import 'package:xml/xml.dart';

import '../models/speed_entry.dart';
import '../utils/vietnamese_search.dart';

/// Thông tin xem trước cực nhanh của từng sheet trong `.xlsx` mà chưa cần giải mã toàn bộ cell.
class ExcelSheetPreview {
  final String name;
  final String rawName;
  final String xmlPath;
  final bool isHiddenInExcel;
  final bool isLegacyHint;
  final int estimatedRows;

  const ExcelSheetPreview({
    required this.name,
    required this.rawName,
    required this.xmlPath,
    required this.isHiddenInExcel,
    required this.isLegacyHint,
    required this.estimatedRows,
  });
}

/// Một sheet đã được nhận diện từ file Excel tốc độ.
class ParsedSpeedSheet {
  final String name;
  final String bannerNote;
  final bool hasHeader;
  final bool isLegacyHint;
  final List<SpeedEntry> entries;

  const ParsedSpeedSheet({
    required this.name,
    required this.bannerNote,
    required this.hasHeader,
    required this.isLegacyHint,
    required this.entries,
  });

  SpeedSheetSummary toSummary() {
    return SpeedSheetSummary(
      name: name,
      bannerNote: bannerNote,
      rowCount: entries.length,
      hasHeader: hasHeader,
    );
  }
}

/// Kết quả đọc toàn bộ file Excel tốc độ (hỗ trợ nhiều sheet và bố cục khác nhau).
class ParsedSpeedWorkbook {
  final List<ParsedSpeedSheet> sheets;

  const ParsedSpeedWorkbook({required this.sheets});

  int get totalEntries =>
      sheets.fold<int>(0, (sum, sheet) => sum + sheet.entries.length);
}

enum _SpeedField {
  month,
  day,
  machine,
  group,
  fiberType,
  yarnCount,
  productCode,
  tension,
  speed,
  acceleration,
  minSpeed,
  note,
}

class _HeaderMatch {
  final int headerRowIndex;
  final Map<_SpeedField, int> columns;

  const _HeaderMatch({required this.headerRowIndex, required this.columns});
}

/// Trình đọc file `.xlsx` thành danh sách [SpeedEntry], xử lý:
/// - Header ở dòng 1 hoặc sau dòng ghi chú gộp ô (banner).
/// - Ô ngày/tháng bị gộp hoặc để trống cùng ngày (tự kế thừa từ dòng trên).
/// - Chuẩn hóa năm giữa các sheet để sắp xếp chính xác từ mới nhất đến cũ nhất.
/// - Sheet không có dòng tiêu đề nhưng đúng cấu trúc bảng tốc độ.
/// - Tự bỏ qua sheet chỉ chứa văn bản ghi chú rời rạc.
class SpeedExcelParser {
  SpeedExcelParser._();

  static final RegExp _datePattern = RegExp(
    r'(?:NGÀY|NGAY)?\s*(\d{1,2})\s*[/\-]\s*(\d{1,2})(?:\s*[/\-]\s*(\d{2,4}))?',
    caseSensitive: false,
  );

  static final RegExp _rowTagPattern = RegExp(r'<row\b');

  static const String _emptyWorksheetXml =
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">'
      '<sheetData/></worksheet>';

  /// Quét nhanh danh sách sheet trong `.xlsx` (không giải mã cell) để hiển thị ngay
  /// số dòng ước lượng và nhận diện sheet đang ẩn (`state="hidden"`).
  static List<ExcelSheetPreview> inspectWorkbook(Uint8List bytes) {
    final Archive archive;
    try {
      archive = ZipDecoder().decodeBytes(bytes);
    } catch (_) {
      throw UnsupportedError(
        'Excel format unsupported. Only .xlsx files are supported',
      );
    }

    final workbookFile = _findArchiveFile(archive, 'xl/workbook.xml');
    if (workbookFile == null) {
      throw UnsupportedError(
        'Excel format unsupported. Only .xlsx files are supported',
      );
    }

    final relsFile = _findArchiveFile(archive, 'xl/_rels/workbook.xml.rels');
    final relTargets = <String, String>{};
    if (relsFile != null) {
      final relsDoc = XmlDocument.parse(
        utf8.decode(_archiveBytes(relsFile), allowMalformed: true),
      );
      for (final rel in relsDoc.findAllElements('Relationship')) {
        final id = rel.getAttribute('Id') ?? '';
        final target = rel.getAttribute('Target') ?? '';
        if (id.isNotEmpty && target.isNotEmpty) {
          relTargets[id] = _normalizeXlTarget(target);
        }
      }
    }

    final wbDoc = XmlDocument.parse(
      utf8.decode(_archiveBytes(workbookFile), allowMalformed: true),
    );
    final previews = <ExcelSheetPreview>[];

    for (final sheetEl in wbDoc.findAllElements('sheet')) {
      final rawName = sheetEl.getAttribute('name') ?? '';
      final displayName = rawName.trim().isEmpty ? 'Sheet' : rawName.trim();
      final state = (sheetEl.getAttribute('state') ?? '').toLowerCase();
      final isHidden = state == 'hidden' || state == 'veryhidden';

      String? rId;
      for (final attr in sheetEl.attributes) {
        if (attr.name.local == 'id') {
          rId = attr.value;
          break;
        }
      }
      final xmlPath = (rId != null ? relTargets[rId] : null) ?? '';

      var estimatedRows = 0;
      if (xmlPath.isNotEmpty) {
        final wsFile = _findArchiveFile(archive, xmlPath);
        if (wsFile != null) {
          final wsText = utf8.decode(
            _archiveBytes(wsFile),
            allowMalformed: true,
          );
          estimatedRows = _estimateRowCountFromXml(wsText);
        }
      }

      if (estimatedRows == 0) continue;

      previews.add(
        ExcelSheetPreview(
          name: displayName,
          rawName: rawName,
          xmlPath: xmlPath,
          isHiddenInExcel: isHidden,
          isLegacyHint: isHidden || _looksLikeLegacySheetName(displayName),
          estimatedRows: estimatedRows,
        ),
      );
    }

    return previews;
  }

  /// Chỉ giải mã những sheet được chọn thay vì bung toàn bộ các sheet lịch sử lớn.
  static ParsedSpeedWorkbook parseSelectedSheets(
    Uint8List bytes, {
    required Set<String> selectedSheetNames,
    DateTime? timestamp,
  }) {
    if (selectedSheetNames.isEmpty) {
      return const ParsedSpeedWorkbook(sheets: []);
    }

    final previews = inspectWorkbook(bytes);
    if (previews.isEmpty) {
      return parseBytes(bytes, timestamp: timestamp);
    }

    final allSheetPaths = <String>{
      for (final p in previews)
        if (p.xmlPath.isNotEmpty) p.xmlPath.toLowerCase(),
    };
    final selectedPaths = <String>{
      for (final p in previews)
        if (p.xmlPath.isNotEmpty &&
            (selectedSheetNames.contains(p.name) ||
                selectedSheetNames.contains(p.rawName)))
          p.xmlPath.toLowerCase(),
    };

    if (selectedPaths.isEmpty) {
      return const ParsedSpeedWorkbook(sheets: []);
    }

    // Nếu người dùng chọn hết mọi sheet thì giải mã thẳng không cần tạo ZIP tạm.
    if (selectedPaths.length == allSheetPaths.length) {
      return parseBytes(bytes, timestamp: timestamp);
    }

    final archive = ZipDecoder().decodeBytes(bytes);
    final filtered = Archive();
    final emptyStub = utf8.encode(_emptyWorksheetXml);

    for (final file in archive.files) {
      if (!file.isFile) continue;
      final lowerName = file.name.toLowerCase();
      if (allSheetPaths.contains(lowerName) &&
          !selectedPaths.contains(lowerName)) {
        filtered.addFile(ArchiveFile(file.name, emptyStub.length, emptyStub));
      } else {
        final content = _archiveBytes(file);
        filtered.addFile(ArchiveFile(file.name, content.length, content));
      }
    }

    final encoded = ZipEncoder().encode(
      filtered,
      level: Deflate.NO_COMPRESSION,
    );
    if (encoded == null) {
      return parseBytes(bytes, timestamp: timestamp);
    }

    final workbook = parseBytes(
      Uint8List.fromList(encoded),
      timestamp: timestamp,
    );
    return ParsedSpeedWorkbook(
      sheets: workbook.sheets
          .where((s) => selectedSheetNames.contains(s.name))
          .toList(),
    );
  }

  static ArchiveFile? _findArchiveFile(Archive archive, String path) {
    final target = path.toLowerCase();
    for (final file in archive.files) {
      if (file.isFile && file.name.toLowerCase() == target) {
        return file;
      }
    }
    return null;
  }

  static List<int> _archiveBytes(ArchiveFile file) {
    final content = file.content;
    if (content is List<int>) return content;
    return const <int>[];
  }

  static String _normalizeXlTarget(String rawTarget) {
    var clean = rawTarget.replaceAll('\\', '/').trim();
    if (clean.startsWith('/')) {
      clean = clean.substring(1);
    } else if (!clean.startsWith('xl/')) {
      clean = 'xl/$clean';
    }
    return clean;
  }

  static int _estimateRowCountFromXml(String wsXml) {
    // Ước lượng nhanh số dòng không trống trong XML sheet.
    return _rowTagPattern.allMatches(wsXml).length;
  }

  static ParsedSpeedWorkbook parseBytes(
    Uint8List bytes, {
    DateTime? timestamp,
  }) {
    final excel = Excel.decodeBytes(bytes);
    final importTime = timestamp ?? DateTime.now();
    final baseYear = _inferWorkbookYear(excel) ?? importTime.year;
    final parsedSheets = <ParsedSpeedSheet>[];

    for (final entry in excel.tables.entries) {
      final parsed = _parseSheet(entry.key, entry.value, importTime, baseYear);
      if (parsed != null && parsed.entries.isNotEmpty) {
        parsedSheets.add(parsed);
      }
    }

    return ParsedSpeedWorkbook(sheets: parsedSheets);
  }

  /// Dò năm chuẩn từ các ô ngày thực trong workbook để các sheet không ghi năm
  /// (ví dụ chỉ ghi tháng 7, ngày 31) vẫn xếp chung thứ tự mới-cũ chính xác.
  static int? _inferWorkbookYear(Excel excel) {
    for (final sheet in excel.tables.values) {
      final rowLimit = math.min(20, sheet.maxRows);
      final colLimit = math.min(6, sheet.maxColumns);
      for (var r = 0; r < rowLimit; r++) {
        final row = sheet.row(r);
        for (var c = 0; c < math.min(colLimit, row.length); c++) {
          final val = row[c]?.value;
          if (val is DateCellValue) return val.year;
          if (val is DateTimeCellValue) return val.year;
        }
      }
    }
    return null;
  }

  static ParsedSpeedSheet? _parseSheet(
    String rawSheetName,
    Sheet sheet,
    DateTime importTime,
    int defaultYear,
  ) {
    if (sheet.maxRows <= 0 || sheet.maxColumns <= 0) {
      return null;
    }

    final displayName = rawSheetName.trim().isEmpty
        ? 'Sheet'
        : rawSheetName.trim();
    final headerMatch = _findHeaderRow(sheet);
    final bool hasHeader = headerMatch != null;
    final Map<_SpeedField, int>? columnMap =
        headerMatch?.columns ?? _detectHeaderlessColumns(sheet);

    if (columnMap == null || columnMap.isEmpty) {
      return null;
    }

    final startRow = hasHeader ? headerMatch.headerRowIndex + 1 : 0;
    final bannerNote = hasHeader
        ? _extractBannerNote(sheet, headerMatch.headerRowIndex)
        : '';

    final entries = <SpeedEntry>[];
    var currentYear = defaultYear;
    String lastMonth = '';
    String lastDay = '';
    String lastMachine = '';

    for (var r = startRow; r < sheet.maxRows; r++) {
      final row = sheet.row(r);
      final parsedRow = _parseDataRow(
        row: row,
        rowIndex: r,
        sheetName: displayName,
        columns: columnMap,
        currentYear: currentYear,
        lastMonth: lastMonth,
        lastDay: lastDay,
        lastMachine: lastMachine,
        importTime: importTime,
      );

      if (parsedRow == null) continue;

      currentYear = parsedRow.year;
      if (parsedRow.month.isNotEmpty) lastMonth = parsedRow.month;
      if (parsedRow.day.isNotEmpty) lastDay = parsedRow.day;
      if (parsedRow.machine.isNotEmpty) lastMachine = parsedRow.machine;
      entries.add(parsedRow);
    }

    if (entries.isEmpty) return null;

    return ParsedSpeedSheet(
      name: displayName,
      bannerNote: bannerNote,
      hasHeader: hasHeader,
      isLegacyHint: _looksLikeLegacySheetName(displayName),
      entries: entries,
    );
  }

  static bool _looksLikeLegacySheetName(String sheetName) {
    final norm = VietnameseSearch.normalize(sheetName);
    final tokens = norm.split(' ').where((t) => t.isNotEmpty).toList();
    if (tokens.contains('cu') ||
        tokens.contains('old') ||
        tokens.contains('backup') ||
        tokens.contains('archive')) {
      return true;
    }
    return RegExp(r'^sheet\s*\d+$').hasMatch(norm);
  }

  static _HeaderMatch? _findHeaderRow(Sheet sheet) {
    final scanLimit = math.min(12, sheet.maxRows);
    _HeaderMatch? best;
    var bestScore = 0;

    for (var r = 0; r < scanLimit; r++) {
      final row = sheet.row(r);
      final cols = <_SpeedField, int>{};

      for (var c = 0; c < row.length; c++) {
        final text = _cellText(row[c]);
        if (text.isEmpty) continue;
        final field = _matchHeaderField(text);
        if (field != null && !cols.containsKey(field)) {
          cols[field] = c;
        }
      }

      final hasAnchor =
          cols.containsKey(_SpeedField.productCode) ||
          cols.containsKey(_SpeedField.speed);
      if (!hasAnchor || cols.length < 2) continue;

      var score = cols.length * 10;
      if (cols.containsKey(_SpeedField.productCode)) score += 20;
      if (cols.containsKey(_SpeedField.speed)) score += 20;
      if (cols.containsKey(_SpeedField.machine)) score += 10;

      if (score > bestScore) {
        bestScore = score;
        best = _HeaderMatch(headerRowIndex: r, columns: cols);
      }
    }

    return best;
  }

  static _SpeedField? _matchHeaderField(String rawHeader) {
    final norm = VietnameseSearch.normalize(rawHeader);
    if (norm.isEmpty) return null;

    if (norm == 'thang' || norm == 'month') return _SpeedField.month;
    if (norm == 'ngay' || norm == 'date' || norm == 'day') {
      return _SpeedField.day;
    }
    if (norm == 'may' || norm == 'so may' || norm == 'machine') {
      return _SpeedField.machine;
    }
    if (norm == 'nhom' || norm == 'group' || norm == 'nhom coc') {
      return _SpeedField.group;
    }
    if (norm == 'jc/c' ||
        norm == 'jcc' ||
        norm == 'loai soi' ||
        norm == 'chat lieu') {
      return _SpeedField.fiberType;
    }
    if (norm == 'chi so' || norm == 'chiso' || norm == 'ne' || norm == 'cs') {
      return _SpeedField.yarnCount;
    }
    if (norm == 'ma hang' ||
        norm == 'mahang' ||
        norm == 'ma vai' ||
        norm == 'ma') {
      return _SpeedField.productCode;
    }
    if (norm == 'suc cang' || norm == 'succang' || norm == 'tension') {
      return _SpeedField.tension;
    }
    if (norm.contains('toc do thap nhat') ||
        norm.contains('thap nhat') ||
        norm == 'min speed') {
      return _SpeedField.minSpeed;
    }
    if (norm == 'toc do' || norm == 'tocdo' || norm == 'speed') {
      return _SpeedField.speed;
    }
    if (norm == 'tang toc' || norm == 'tangtoc' || norm == 'accel') {
      return _SpeedField.acceleration;
    }
    if (norm == 'ghi chu' || norm == 'ghichu' || norm == 'note') {
      return _SpeedField.note;
    }
    return null;
  }

  static String _extractBannerNote(Sheet sheet, int headerRowIndex) {
    if (headerRowIndex <= 0) return '';
    final parts = <String>[];
    for (var r = 0; r < headerRowIndex; r++) {
      final row = sheet.row(r);
      for (final cell in row) {
        final text = _cellText(cell);
        if (text.isNotEmpty && !parts.contains(text)) {
          parts.add(text);
        }
      }
    }
    return parts.join(' • ');
  }

  /// Tự nhận diện vị trí cột cho sheet không có tiêu đề (như Sheet2).
  static Map<_SpeedField, int>? _detectHeaderlessColumns(Sheet sheet) {
    final sampleLimit = math.min(20, sheet.maxRows);
    final sampledRows = <List<String>>[];

    for (var r = 0; r < sampleLimit; r++) {
      final texts = sheet.row(r).map(_cellText).toList();
      final nonEmptyCount = texts.where((t) => t.isNotEmpty).length;
      if (nonEmptyCount >= 3) {
        sampledRows.add(texts);
      }
    }

    if (sampledRows.length < 2) {
      return null;
    }

    final maxCols = sampledRows.fold<int>(
      0,
      (prev, r) => math.max(prev, r.length),
    );
    if (maxCols < 3) return null;

    int? productCol;
    int? speedCol;
    int? groupCol;
    int? machineCol;
    int? tensionCol;
    int? accelCol;
    int? minSpeedCol;
    int? monthCol;
    int? dayCol;

    var bestProductHits = 0;
    var bestGroupHits = 0;

    for (var c = 0; c < maxCols; c++) {
      var productHits = 0;
      var groupHits = 0;
      for (final row in sampledRows) {
        if (c >= row.length) continue;
        final val = row[c];
        if (val.isEmpty) continue;
        if (_looksLikeProductCode(val)) productHits++;
        if (_looksLikeGroupRange(val)) groupHits++;
      }
      if (productHits > bestProductHits) {
        bestProductHits = productHits;
        productCol = c;
      }
      if (groupHits > bestGroupHits) {
        bestGroupHits = groupHits;
        groupCol = c;
      }
    }

    if (productCol == null || bestProductHits < 2) {
      return null;
    }

    var bestSpeedHits = 0;
    for (var c = 0; c < maxCols; c++) {
      if (c == productCol || c == groupCol) continue;
      if (productCol > c && bestProductHits > 0) continue;
      var speedHits = 0;
      for (final row in sampledRows) {
        if (c >= row.length) continue;
        if (_looksLikeSpeedValue(row[c])) speedHits++;
      }
      if (speedHits > bestSpeedHits) {
        bestSpeedHits = speedHits;
        speedCol = c;
      }
    }

    if (speedCol == null || bestSpeedHits < 2) {
      return null;
    }

    if (groupCol != null && groupCol > 0) {
      if (_columnMatches(sampledRows, groupCol - 1, _looksLikeMachineInt)) {
        machineCol = groupCol - 1;
      }
    }
    if (machineCol == null) {
      for (var c = 0; c < productCol; c++) {
        if (c == groupCol) continue;
        if (_columnMatches(sampledRows, c, _looksLikeMachineInt) &&
            c >= 1 &&
            sampledRows.any((r) => c < r.length && r[c].isNotEmpty)) {
          machineCol = c;
        }
      }
    }

    if (maxCols > 2 &&
        machineCol != 0 &&
        _columnMatches(sampledRows, 0, _looksLikeMonthInt, minHits: 1)) {
      monthCol = 0;
    }
    if (maxCols > 2 &&
        machineCol != 1 &&
        _columnMatches(sampledRows, 1, _looksLikeDayInt, minHits: 1)) {
      dayCol = 1;
    }

    if (speedCol - productCol == 2) {
      tensionCol = productCol + 1;
    } else {
      for (var c = productCol + 1; c < speedCol; c++) {
        if (sampledRows.any((r) => c < r.length && r[c].isNotEmpty)) {
          tensionCol = c;
          break;
        }
      }
    }

    if (speedCol + 1 < maxCols &&
        sampledRows.any(
          (r) => speedCol! + 1 < r.length && r[speedCol + 1].isNotEmpty,
        )) {
      accelCol = speedCol + 1;
    }
    if (speedCol + 2 < maxCols &&
        sampledRows.any(
          (r) => speedCol! + 2 < r.length && r[speedCol + 2].isNotEmpty,
        )) {
      minSpeedCol = speedCol + 2;
    }

    return <_SpeedField, int>{
      if (monthCol != null) _SpeedField.month: monthCol,
      if (dayCol != null) _SpeedField.day: dayCol,
      if (machineCol != null) _SpeedField.machine: machineCol,
      if (groupCol != null) _SpeedField.group: groupCol,
      _SpeedField.productCode: productCol,
      if (tensionCol != null) _SpeedField.tension: tensionCol,
      _SpeedField.speed: speedCol,
      if (accelCol != null) _SpeedField.acceleration: accelCol,
      if (minSpeedCol != null) _SpeedField.minSpeed: minSpeedCol,
    };
  }

  static bool _columnMatches(
    List<List<String>> rows,
    int col,
    bool Function(String) predicate, {
    int minHits = 2,
  }) {
    var hits = 0;
    for (final row in rows) {
      if (col >= row.length) continue;
      if (row[col].isEmpty) continue;
      if (!predicate(row[col])) return false;
      hits++;
    }
    return hits >= minHits;
  }

  static bool _looksLikeProductCode(String s) {
    final trimmed = s.trim();
    if (trimmed.length < 4) return false;
    if (trimmed.split(' ').length > 3) return false;
    final hasLetter = RegExp(r'[A-Za-z]').hasMatch(trimmed);
    final hasDigit = RegExp(r'\d').hasMatch(trimmed);
    return hasLetter && hasDigit;
  }

  static bool _looksLikeGroupRange(String s) {
    return RegExp(r'^\d{1,3}\s*-\s*\d{1,3}$').hasMatch(s.trim());
  }

  static bool _looksLikeSpeedValue(String s) {
    final numVal = int.tryParse(s.trim());
    return numVal != null && numVal >= 400 && numVal <= 3000;
  }

  static bool _looksLikeMachineInt(String s) {
    final numVal = int.tryParse(s.trim());
    return numVal != null && numVal >= 0 && numVal <= 200;
  }

  static bool _looksLikeMonthInt(String s) {
    final numVal = int.tryParse(s.trim());
    return numVal != null && numVal >= 1 && numVal <= 12;
  }

  static bool _looksLikeDayInt(String s) {
    final numVal = int.tryParse(s.trim());
    return numVal != null && numVal >= 1 && numVal <= 31;
  }

  static SpeedEntry? _parseDataRow({
    required List<Data?> row,
    required int rowIndex,
    required String sheetName,
    required Map<_SpeedField, int> columns,
    required int currentYear,
    required String lastMonth,
    required String lastDay,
    required String lastMachine,
    required DateTime importTime,
  }) {
    String readCol(_SpeedField field) {
      final idx = columns[field];
      if (idx == null || idx < 0 || idx >= row.length) return '';
      return _cellText(row[idx]);
    }

    Data? rawCol(_SpeedField field) {
      final idx = columns[field];
      if (idx == null || idx < 0 || idx >= row.length) return null;
      return row[idx];
    }

    final productCode = readCol(_SpeedField.productCode);
    final speed = readCol(_SpeedField.speed);
    final machineRaw = readCol(_SpeedField.machine);
    final group = readCol(_SpeedField.group);

    if (productCode.isEmpty && speed.isEmpty) {
      return null;
    }

    final codeNorm = VietnameseSearch.normalize(productCode);
    final speedNorm = VietnameseSearch.normalize(speed);
    if (codeNorm == 'ma hang' && speedNorm == 'toc do') {
      return null;
    }

    final parsedDate = _parseDatePair(
      rawCol(_SpeedField.month)?.value,
      rawCol(_SpeedField.day)?.value,
    );

    final effectiveMonth = parsedDate.month.isNotEmpty
        ? parsedDate.month
        : lastMonth;
    final effectiveDay = parsedDate.day.isNotEmpty ? parsedDate.day : lastDay;
    final effectiveMachine = machineRaw.isNotEmpty ? machineRaw : lastMachine;

    var resolvedYear = parsedDate.year ?? currentYear;
    if (parsedDate.year == null) {
      final prevM = int.tryParse(lastMonth.trim());
      final curM = int.tryParse(effectiveMonth.trim());
      if (prevM != null && curM != null && prevM >= 11 && curM <= 2) {
        resolvedYear = currentYear + 1;
      }
    }

    return SpeedEntry(
      id: '${sheetName}_${rowIndex}_${productCode}_$effectiveMachine',
      sheetName: sheetName,
      year: resolvedYear,
      month: effectiveMonth,
      day: effectiveDay,
      rowOrder: rowIndex + 1,
      machine: effectiveMachine,
      group: group,
      fiberType: readCol(_SpeedField.fiberType),
      yarnCount: readCol(_SpeedField.yarnCount),
      productCode: productCode,
      tension: readCol(_SpeedField.tension),
      speed: speed,
      acceleration: readCol(_SpeedField.acceleration),
      minSpeed: readCol(_SpeedField.minSpeed),
      note: readCol(_SpeedField.note),
      updatedAt: importTime,
    );
  }

  static ({int? year, String month, String day}) _parseDatePair(
    CellValue? monthVal,
    CellValue? dayVal,
  ) {
    final fromDay = _extractDateFromCell(dayVal);
    if (fromDay != null) {
      return fromDay;
    }

    final fromMonth = _extractDateFromCell(monthVal);
    if (fromMonth != null) {
      return fromMonth;
    }

    final mText = _cellValueToText(monthVal);
    final dText = _cellValueToText(dayVal);

    return (year: null, month: mText, day: dText);
  }

  static ({int? year, String month, String day})? _extractDateFromCell(
    CellValue? value,
  ) {
    if (value == null) return null;

    if (value is DateCellValue) {
      return (
        year: value.year,
        month: '${value.month}',
        day: '${_twoDigits(value.day)}/${_twoDigits(value.month)}',
      );
    }
    if (value is DateTimeCellValue) {
      return (
        year: value.year,
        month: '${value.month}',
        day: '${_twoDigits(value.day)}/${_twoDigits(value.month)}',
      );
    }

    final text = _cellValueToText(value);
    if (text.isEmpty) return null;

    final match = _datePattern.firstMatch(text);
    if (match != null) {
      final first = int.tryParse(match.group(1) ?? '');
      final second = int.tryParse(match.group(2) ?? '');
      final yearRaw = match.group(3);
      int? parsedYear;
      if (yearRaw != null && yearRaw.isNotEmpty) {
        final y = int.tryParse(yearRaw);
        if (y != null) {
          parsedYear = y < 100 ? 2000 + y : y;
        }
      }
      if (first != null && second != null) {
        final int dayNum;
        final int monthNum;
        if (second > 12 && first >= 1 && first <= 12) {
          dayNum = second;
          monthNum = first;
        } else {
          dayNum = first;
          monthNum = second;
        }
        if (monthNum >= 1 && monthNum <= 12 && dayNum >= 1 && dayNum <= 31) {
          return (
            year: parsedYear,
            month: '$monthNum',
            day: '${_twoDigits(dayNum)}/${_twoDigits(monthNum)}',
          );
        }
      }
    }

    return null;
  }

  static String _cellText(Data? data) {
    if (data == null) return '';
    return _cellValueToText(data.value);
  }

  static String _cellValueToText(CellValue? value) {
    if (value == null) return '';

    switch (value) {
      case TextCellValue():
        return _cleanText(value.value.toString());
      case IntCellValue():
        return value.value.toString();
      case DoubleCellValue():
        final d = value.value;
        if ((d - d.roundToDouble()).abs() < 1e-9) {
          return d.round().toString();
        }
        return d
            .toStringAsFixed(4)
            .replaceFirst(RegExp(r'0+$'), '')
            .replaceFirst(RegExp(r'\.$'), '');
      case DateCellValue():
        return '${_twoDigits(value.day)}/${_twoDigits(value.month)}/${value.year}';
      case DateTimeCellValue():
        return '${_twoDigits(value.day)}/${_twoDigits(value.month)}/${value.year}';
      case TimeCellValue():
        return '${_twoDigits(value.hour)}:${_twoDigits(value.minute)}';
      case BoolCellValue():
        return value.value ? 'Có' : 'Không';
      case FormulaCellValue():
        return _cleanText(value.formula);
    }
  }

  static String _cleanText(String raw) {
    return raw.replaceAll(RegExp(r'[\r\n\t]+'), ' ').trim();
  }

  static String _twoDigits(int value) => value < 10 ? '0$value' : '$value';
}
