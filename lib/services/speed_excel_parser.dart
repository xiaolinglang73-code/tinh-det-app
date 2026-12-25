import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:path/path.dart' as p;
import 'package:xml/xml_events.dart';

import '../models/clearer_tech.dart';
import '../models/speed_entry.dart';
import '../utils/vietnamese_search.dart';

part 'clearer_tech_parser.dart';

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

class _WorkbookSheetMeta {
  final String name;
  final String rawName;
  final String xmlPath;
  final bool isHidden;

  const _WorkbookSheetMeta({
    required this.name,
    required this.rawName,
    required this.xmlPath,
    required this.isHidden,
  });
}

class _WorkbookMeta {
  final bool date1904;
  final List<_WorkbookSheetMeta> sheets;

  const _WorkbookMeta({required this.date1904, required this.sheets});
}

class _ParsedCell {
  final String text;
  final DateTime? date;

  const _ParsedCell({required this.text, this.date});

  bool get isEmpty => text.isEmpty && date == null;
}

class _SparseRow {
  final int rowIndex; // 0-based
  final Map<int, _ParsedCell> cells;

  const _SparseRow({required this.rowIndex, required this.cells});
}

class _SheetParseState {
  final String sheetName;
  final DateTime importTime;
  final int defaultYear;

  final List<_SparseRow> buffer = [];
  bool layoutResolved = false;
  bool hasHeader = false;
  String bannerNote = '';
  Map<_SpeedField, int>? columnMap;
  Set<int>? neededCols;

  int currentYear;
  String lastMonth = '';
  String lastDay = '';
  String lastMachine = '';
  final List<SpeedEntry> entries = [];

  _SheetParseState({
    required this.sheetName,
    required this.importTime,
    required this.defaultYear,
  }) : currentYear = defaultYear;
}

/// Trình đọc file `.xlsx` trực tiếp từ luồng XML (streaming SAX qua `xml_events`),
/// không phụ thuộc `package:excel` nên:
/// - **Không giới hạn số dòng / số cột** (không bị lỗi `Reached Max (16384) or (XFD) columns value.`
///   khi file Excel có `<autoFilter ref="A1:XFD...">`, `<col max="16384">` hoặc định dạng tràn cột).
/// - **Tiết kiệm RAM tối đa**: không dựng DOM XML, bỏ qua cột thừa & các phần formatting/mergeCells,
///   không đóng gói lại ZIP trung gian khi chỉ chọn 1 vài sheet.
/// - Giữ nguyên đầy đủ logic nhận diện header, banner lưu ý, sheet không tiêu đề, kế thừa ngày/tháng/máy
///   và chuẩn hóa năm giữa các sheet để xếp mới nhất đến cũ nhất chính xác.
class SpeedExcelParser {
  SpeedExcelParser._();

  static const int _fmtGeneral = 0;
  static const int _fmtDate = 1;
  static const int _fmtTime = 2;

  static const int _headerScanRowLimit = 12;
  static const int _headerFallbackRowLimit = 25;
  static const int _headerlessSampleLimit = 20;
  static const int _yearScanRowLimit = 20;

  static final RegExp _datePattern = RegExp(
    r'(?:NGÀY|NGAY)?\s*(\d{1,2})\s*[/\-]\s*(\d{1,2})(?:\s*[/\-]\s*(\d{2,4}))?',
    caseSensitive: false,
  );
  static final RegExp _pureIntPattern = RegExp(r'^-?\d+$');
  static final RegExp _trailingZeroPattern = RegExp(r'0+$');
  static final RegExp _trailingDotPattern = RegExp(r'\.$');
  static final RegExp _whitespaceControlPattern = RegExp(r'[\r\n\t]+');
  static final RegExp _quotedLiteralPattern = RegExp(r'"[^"]*"');
  static final RegExp _bracketSectionPattern = RegExp(r'\[[^\]]*\]');
  static final RegExp _escapedCharPattern = RegExp(r'\\.');
  static final RegExp _letterPattern = RegExp(r'[A-Za-z]');
  static final RegExp _digitPattern = RegExp(r'\d');
  static final RegExp _groupRangePattern = RegExp(r'^\d{1,3}\s*-\s*\d{1,3}$');

  static const Set<int> _builtInDateFmtIds = {
    14, 15, 16, 17, 22,
    27, 28, 29, 30, 31, 32, 33, 34, 35, 36,
    50, 51, 52, 53, 54, 55, 56, 57, 58,
  };
  static const Set<int> _builtInTimeFmtIds = {
    18, 19, 20, 21, 45, 46, 47,
  };

  /// Quét nhanh danh sách sheet trong `.xlsx` (không giải mã cell) để hiển thị ngay
  /// số dòng ước lượng và nhận diện sheet đang ẩn (`state="hidden"`).
  static List<ExcelSheetPreview> inspectWorkbook(Uint8List bytes) {
    final archive = _decodeArchive(bytes);
    final meta = _loadWorkbookMeta(archive);
    final previews = <ExcelSheetPreview>[];

    for (final sheet in meta.sheets) {
      var estimatedRows = 0;
      if (sheet.xmlPath.isNotEmpty) {
        final wsFile = _findArchiveFile(archive, sheet.xmlPath);
        if (wsFile != null) {
          estimatedRows = _estimateRowCountFromBytes(_archiveBytes(wsFile));
          wsFile.clear();
        }
      }
      if (estimatedRows == 0) continue;

      previews.add(
        ExcelSheetPreview(
          name: sheet.name,
          rawName: sheet.rawName,
          xmlPath: sheet.xmlPath,
          isHiddenInExcel: sheet.isHidden,
          isLegacyHint: sheet.isHidden || _looksLikeLegacySheetName(sheet.name),
          estimatedRows: estimatedRows,
        ),
      );
    }

    return previews;
  }

  /// Chỉ giải mã trực tiếp những sheet được chọn (streaming XML, không tạo ZIP tạm,
  /// không bị giới hạn 16384 cột / XFD hay giới hạn số dòng).
  static ParsedSpeedWorkbook parseSelectedSheets(
    Uint8List bytes, {
    required Set<String> selectedSheetNames,
    DateTime? timestamp,
  }) {
    if (selectedSheetNames.isEmpty) {
      return const ParsedSpeedWorkbook(sheets: []);
    }
    final archive = _decodeArchive(bytes);
    return _parseArchive(
      archive,
      selectedSheetNames: selectedSheetNames,
      timestamp: timestamp,
    );
  }

  /// Giải mã toàn bộ các sheet tốc độ hợp lệ trong file `.xlsx`.
  static ParsedSpeedWorkbook parseBytes(
    Uint8List bytes, {
    DateTime? timestamp,
  }) {
    final archive = _decodeArchive(bytes);
    return _parseArchive(
      archive,
      selectedSheetNames: null,
      timestamp: timestamp,
    );
  }

  static Archive _decodeArchive(Uint8List bytes) {
    final Archive archive;
    try {
      archive = ZipDecoder().decodeBytes(bytes);
    } catch (_) {
      throw UnsupportedError(
        'Excel format unsupported. Only .xlsx files are supported',
      );
    }
    if (_findArchiveFile(archive, 'xl/workbook.xml') == null) {
      throw UnsupportedError(
        'Excel format unsupported. Only .xlsx files are supported',
      );
    }
    return archive;
  }

  static ParsedSpeedWorkbook _parseArchive(
    Archive archive, {
    required Set<String>? selectedSheetNames,
    DateTime? timestamp,
  }) {
    final meta = _loadWorkbookMeta(archive);
    final importTime = timestamp ?? DateTime.now();

    final targetSheets = selectedSheetNames == null
        ? meta.sheets
        : meta.sheets
              .where(
                (s) =>
                    selectedSheetNames.contains(s.name) ||
                    selectedSheetNames.contains(s.rawName),
              )
              .toList(growable: false);

    if (targetSheets.isEmpty) {
      return const ParsedSpeedWorkbook(sheets: []);
    }

    final sharedStrings = _loadSharedStrings(archive);
    final styleKinds = _loadCellStyleKinds(archive);

    // Dò năm chuẩn từ các ô ngày thực trong 20 dòng đầu của các sheet
    // để các sheet chỉ ghi tháng/ngày (ví dụ 31/7 và 17/8) xếp chung thứ tự mới-cũ chính xác.
    final explicitYear = _inferWorkbookYear(
      archive: archive,
      sheets: targetSheets,
      styleKinds: styleKinds,
      date1904: meta.date1904,
    );

    List<ParsedSpeedSheet> parse(int year) => _parseSheets(
          archive: archive,
          sheets: targetSheets,
          sharedStrings: sharedStrings,
          styleKinds: styleKinds,
          date1904: meta.date1904,
          importTime: importTime,
          defaultYear: year,
        );

    var parsedSheets = parse(explicitYear ?? importTime.year);
    if (explicitYear == null) {
      // File không ghi năm mà có ngày ở tương lai: đó là file của năm trước
      // (ví dụ tháng 1 nhập lại bảng của cả năm cũ).
      final limit = importTime.add(const Duration(days: 45));
      final limitKey = limit.year * 10000 + limit.month * 100 + limit.day;
      final isLastYear = parsedSheets.any(
        (s) => s.entries.any((e) => e.dateSortKey > limitKey),
      );
      if (isLastYear) parsedSheets = parse(importTime.year - 1);
    }

    return ParsedSpeedWorkbook(sheets: parsedSheets);
  }

  static List<ParsedSpeedSheet> _parseSheets({
    required Archive archive,
    required List<_WorkbookSheetMeta> sheets,
    required List<String> sharedStrings,
    required Uint8List styleKinds,
    required bool date1904,
    required DateTime importTime,
    required int defaultYear,
  }) {
    final parsedSheets = <ParsedSpeedSheet>[];
    for (final sheetMeta in sheets) {
      if (sheetMeta.xmlPath.isEmpty) continue;
      final wsFile = _findArchiveFile(archive, sheetMeta.xmlPath);
      if (wsFile == null) continue;

      final wsXml = utf8.decode(_archiveBytes(wsFile), allowMalformed: true);
      wsFile.clear();

      final parsed = _parseWorksheetXml(
        wsXml: wsXml,
        sheetName: sheetMeta.name,
        sharedStrings: sharedStrings,
        styleKinds: styleKinds,
        date1904: date1904,
        importTime: importTime,
        defaultYear: defaultYear,
      );
      if (parsed != null && parsed.entries.isNotEmpty) {
        parsedSheets.add(parsed);
      }
    }
    return parsedSheets;
  }

  static _WorkbookMeta _loadWorkbookMeta(Archive archive) {
    final workbookFile = _findArchiveFile(archive, 'xl/workbook.xml');
    if (workbookFile == null) {
      throw UnsupportedError(
        'Excel format unsupported. Only .xlsx files are supported',
      );
    }

    final relTargets = <String, String>{};
    final relsFile = _findArchiveFile(archive, 'xl/_rels/workbook.xml.rels');
    if (relsFile != null) {
      final relsXml = utf8.decode(_archiveBytes(relsFile), allowMalformed: true);
      relsFile.clear();
      for (final event in parseEvents(relsXml)) {
        if (event is XmlStartElementEvent &&
            event.localName == 'Relationship') {
          String id = '';
          String target = '';
          for (final attr in event.attributes) {
            final local = attr.localName;
            if (local == 'Id') {
              id = attr.value;
            } else if (local == 'Target') {
              target = attr.value;
            }
          }
          if (id.isNotEmpty && target.isNotEmpty) {
            relTargets[id] = _normalizeXlTarget(target);
          }
        }
      }
    }

    final wbXml = utf8.decode(_archiveBytes(workbookFile), allowMalformed: true);
    workbookFile.clear();

    var date1904 = false;
    final sheets = <_WorkbookSheetMeta>[];
    var fallbackIdx = 0;

    for (final event in parseEvents(wbXml)) {
      if (event is! XmlStartElementEvent) continue;
      final local = event.localName;
      if (local == 'workbookPr') {
        for (final attr in event.attributes) {
          if (attr.localName == 'date1904') {
            final v = attr.value.trim().toLowerCase();
            date1904 = v == '1' || v == 'true';
          }
        }
      } else if (local == 'sheet') {
        fallbackIdx++;
        String rawName = '';
        String state = '';
        String rId = '';
        for (final attr in event.attributes) {
          final attrLocal = attr.localName;
          if (attrLocal == 'name') {
            rawName = attr.value;
          } else if (attrLocal == 'state') {
            state = attr.value.toLowerCase();
          } else if (attrLocal == 'id') {
            rId = attr.value;
          }
        }
        final displayName = rawName.trim().isEmpty ? 'Sheet' : rawName.trim();
        final isHidden = state == 'hidden' || state == 'veryhidden';
        final xmlPath =
            (rId.isNotEmpty ? relTargets[rId] : null) ??
            'xl/worksheets/sheet$fallbackIdx.xml';
        sheets.add(
          _WorkbookSheetMeta(
            name: displayName,
            rawName: rawName,
            xmlPath: xmlPath,
            isHidden: isHidden,
          ),
        );
      }
    }

    return _WorkbookMeta(date1904: date1904, sheets: sheets);
  }

  static List<String> _loadSharedStrings(Archive archive) {
    final ssFile = _findArchiveFile(archive, 'xl/sharedStrings.xml');
    if (ssFile == null) return const [];

    final xmlText = utf8.decode(_archiveBytes(ssFile), allowMalformed: true);
    ssFile.clear();

    final strings = <String>[];
    var inSi = false;
    var inText = false;
    var phoneticDepth = 0;
    final buf = StringBuffer();

    for (final event in parseEvents(xmlText)) {
      if (event is XmlStartElementEvent) {
        final local = event.localName;
        if (local == 'si') {
          buf.clear();
          if (event.isSelfClosing) {
            strings.add('');
          } else {
            inSi = true;
          }
        } else if (inSi && local == 'rPh') {
          if (!event.isSelfClosing) phoneticDepth++;
        } else if (inSi && phoneticDepth == 0 && local == 't') {
          if (!event.isSelfClosing) inText = true;
        }
      } else if (event is XmlTextEvent) {
        if (inText && phoneticDepth == 0) {
          buf.write(event.value);
        }
      } else if (event is XmlCDATAEvent) {
        if (inText && phoneticDepth == 0) {
          buf.write(event.value);
        }
      } else if (event is XmlEndElementEvent) {
        final local = event.localName;
        if (local == 't' && inText) {
          inText = false;
        } else if (local == 'rPh' && phoneticDepth > 0) {
          phoneticDepth--;
        } else if (local == 'si' && inSi) {
          strings.add(buf.toString());
          inSi = false;
          inText = false;
          phoneticDepth = 0;
        }
      }
    }

    return strings;
  }

  static Uint8List _loadCellStyleKinds(Archive archive) {
    final stylesFile = _findArchiveFile(archive, 'xl/styles.xml');
    if (stylesFile == null) return Uint8List(0);

    final xmlText = utf8.decode(_archiveBytes(stylesFile), allowMalformed: true);
    stylesFile.clear();

    final customFormats = <int, String>{};
    final kinds = <int>[];
    var inCellXfs = false;

    for (final event in parseEvents(xmlText)) {
      if (event is XmlStartElementEvent) {
        final local = event.localName;
        if (local == 'numFmt') {
          int? id;
          String? code;
          for (final attr in event.attributes) {
            final attrLocal = attr.localName;
            if (attrLocal == 'numFmtId') {
              id = int.tryParse(attr.value);
            } else if (attrLocal == 'formatCode') {
              code = attr.value;
            }
          }
          if (id != null && code != null) {
            customFormats[id] = code;
          }
        } else if (local == 'cellXfs') {
          if (!event.isSelfClosing) inCellXfs = true;
        } else if (inCellXfs && local == 'xf') {
          var numFmtId = 0;
          for (final attr in event.attributes) {
            if (attr.localName == 'numFmtId') {
              numFmtId = int.tryParse(attr.value) ?? 0;
              break;
            }
          }
          kinds.add(_classifyNumFmt(numFmtId, customFormats));
        }
      } else if (event is XmlEndElementEvent && event.localName == 'cellXfs') {
        inCellXfs = false;
      }
    }

    return Uint8List.fromList(kinds);
  }

  static int _classifyNumFmt(int numFmtId, Map<int, String> customFormats) {
    if (_builtInDateFmtIds.contains(numFmtId)) return _fmtDate;
    if (_builtInTimeFmtIds.contains(numFmtId)) return _fmtTime;
    final code = customFormats[numFmtId];
    if (code == null || code.isEmpty) return _fmtGeneral;

    // Chỉ xét section đầu tiên (số dương/ngày), bỏ chữ trong ngoặc kép, [...] và ký tự thoát
    final firstSection = code.split(';').first;
    final stripped = firstSection
        .replaceAll(_quotedLiteralPattern, '')
        .replaceAll(_bracketSectionPattern, '')
        .replaceAll(_escapedCharPattern, '')
        .toLowerCase();

    if (stripped.contains('@')) return _fmtGeneral;
    final hasYearOrDay = stripped.contains('y') || stripped.contains('d');
    final hasHourOrSec =
        stripped.contains('h') ||
        stripped.contains('s') ||
        stripped.contains('am/pm') ||
        stripped.contains('a/p');
    if (hasYearOrDay) return _fmtDate;
    if (hasHourOrSec) return _fmtTime;
    if (stripped.contains('m') &&
        (stripped.contains('/') ||
            stripped.contains('-') ||
            stripped.contains(':'))) {
      return _fmtDate;
    }
    return _fmtGeneral;
  }

  static int? _inferWorkbookYear({
    required Archive archive,
    required List<_WorkbookSheetMeta> sheets,
    required Uint8List styleKinds,
    required bool date1904,
  }) {
    for (final sheetMeta in sheets) {
      if (sheetMeta.xmlPath.isEmpty) continue;
      final wsFile = _findArchiveFile(archive, sheetMeta.xmlPath);
      if (wsFile == null) continue;
      final wsXml = utf8.decode(_archiveBytes(wsFile), allowMalformed: true);
      final foundYear = _findFirstExplicitYearInSheet(
        wsXml: wsXml,
        styleKinds: styleKinds,
        date1904: date1904,
      );
      if (foundYear != null) return foundYear;
    }
    return null;
  }

  static int? _findFirstExplicitYearInSheet({
    required String wsXml,
    required Uint8List styleKinds,
    required bool date1904,
  }) {
    var inSheetData = false;
    var inRow = false;
    var rowNum = 0;
    var lastCol = -1;
    var inCell = false;
    var colIdx = 0;
    var cellType = '';
    var styleIdx = 0;
    var inVal = false;
    final valBuf = StringBuffer();

    for (final event in parseEvents(wsXml)) {
      if (event is XmlStartElementEvent) {
        final local = event.localName;
        if (!inSheetData) {
          if (local == 'sheetData' && !event.isSelfClosing) {
            inSheetData = true;
          }
          continue;
        }
        if (local == 'row') {
          rowNum++;
          for (final attr in event.attributes) {
            if (attr.localName == 'r') {
              rowNum = int.tryParse(attr.value) ?? rowNum;
              break;
            }
          }
          if (rowNum > _yearScanRowLimit) return null;
          lastCol = -1;
          inRow = !event.isSelfClosing;
        } else if (inRow && local == 'c') {
          String ref = '';
          cellType = '';
          styleIdx = 0;
          for (final attr in event.attributes) {
            final attrLocal = attr.localName;
            if (attrLocal == 'r') {
              ref = attr.value;
            } else if (attrLocal == 't') {
              cellType = attr.value;
            } else if (attrLocal == 's') {
              styleIdx = int.tryParse(attr.value) ?? 0;
            }
          }
          colIdx = ref.isNotEmpty ? _parseColumnIndex(ref) : (lastCol + 1);
          lastCol = colIdx;
          valBuf.clear();
          inCell = !event.isSelfClosing && colIdx < 6;
        } else if (inCell && local == 'v' && !event.isSelfClosing) {
          inVal = true;
        }
      } else if (event is XmlTextEvent) {
        if (inVal) valBuf.write(event.value);
      } else if (event is XmlCDATAEvent) {
        if (inVal) valBuf.write(event.value);
      } else if (event is XmlEndElementEvent) {
        final local = event.localName;
        if (local == 'v' && inVal) {
          inVal = false;
        } else if (local == 'c' && inCell) {
          final rawVal = valBuf.toString().trim();
          if (rawVal.isNotEmpty) {
            if (cellType == 'd') {
              final dt = DateTime.tryParse(rawVal);
              if (dt != null && dt.year >= 1900 && dt.year <= 2100) {
                return dt.year;
              }
            } else if (cellType.isEmpty || cellType == 'n') {
              if (styleIdx >= 0 &&
                  styleIdx < styleKinds.length &&
                  styleKinds[styleIdx] == _fmtDate) {
                final serial = double.tryParse(rawVal);
                if (serial != null) {
                  final dt = _excelSerialToDate(serial, date1904);
                  if (dt != null && dt.year >= 1900 && dt.year <= 2100) {
                    return dt.year;
                  }
                }
              }
            }
          }
          inCell = false;
        } else if (local == 'row') {
          inRow = false;
        } else if (local == 'sheetData') {
          return null;
        }
      }
    }
    return null;
  }

  static ParsedSpeedSheet? _parseWorksheetXml({
    required String wsXml,
    required String sheetName,
    required List<String> sharedStrings,
    required Uint8List styleKinds,
    required bool date1904,
    required DateTime importTime,
    required int defaultYear,
  }) {
    final state = _SheetParseState(
      sheetName: sheetName,
      importTime: importTime,
      defaultYear: defaultYear,
    );

    var inSheetData = false;
    var inRow = false;
    var rowNum = 0;
    var currentRowIndex = 0;
    var lastCol = -1;
    var rowCells = <int, _ParsedCell>{};

    var inCell = false;
    var skipCell = false;
    var colIdx = 0;
    var cellType = '';
    var styleIdx = 0;
    var inVal = false;
    var inInlineText = false;
    var inInlineStr = false;
    var phoneticDepth = 0;
    final valBuf = StringBuffer();
    final inlineBuf = StringBuffer();

    void flushRow() {
      if (rowCells.isEmpty) return;

      if (!state.layoutResolved) {
        state.buffer.add(
          _SparseRow(rowIndex: currentRowIndex, cells: rowCells),
        );
        rowCells = <int, _ParsedCell>{};

        // Thử nhận diện dòng tiêu đề sớm (ngay khi qua dòng 12) để streaming ngay phần còn lại
        if (currentRowIndex >= _headerScanRowLimit - 1) {
          final earlyHeader = _findHeaderRowFromSparse(
            state.buffer,
            maxRowIndex: _headerScanRowLimit,
          );
          if (earlyHeader != null) {
            _activateHeaderLayout(state, earlyHeader);
            return;
          }
        }
        // Nếu đã qua 25 dòng không trống mà vẫn chưa thấy tiêu đề, chốt bố cục
        if (state.buffer.length >= _headerFallbackRowLimit) {
          _resolveFallbackLayout(state);
        }
      } else {
        _consumeDataRow(state, currentRowIndex, rowCells);
        rowCells.clear();
      }
    }

    for (final event in parseEvents(wsXml)) {
      if (event is XmlStartElementEvent) {
        final local = event.localName;
        if (!inSheetData) {
          if (local == 'sheetData' && !event.isSelfClosing) {
            inSheetData = true;
          }
          continue;
        }

        if (local == 'row') {
          rowNum++;
          for (final attr in event.attributes) {
            if (attr.localName == 'r') {
              rowNum = int.tryParse(attr.value) ?? rowNum;
              break;
            }
          }
          currentRowIndex = math.max(0, rowNum - 1);
          lastCol = -1;
          inRow = !event.isSelfClosing;
        } else if (inRow && local == 'c') {
          String ref = '';
          cellType = '';
          styleIdx = 0;
          for (final attr in event.attributes) {
            final attrLocal = attr.localName;
            if (attrLocal == 'r') {
              ref = attr.value;
            } else if (attrLocal == 't') {
              cellType = attr.value;
            } else if (attrLocal == 's') {
              styleIdx = int.tryParse(attr.value) ?? 0;
            }
          }
          colIdx = ref.isNotEmpty ? _parseColumnIndex(ref) : (lastCol + 1);
          lastCol = colIdx;

          if (event.isSelfClosing) {
            inCell = false;
            continue;
          }

          final needed = state.neededCols;
          skipCell = needed != null && !needed.contains(colIdx);
          inCell = true;
          if (!skipCell) {
            valBuf.clear();
            inlineBuf.clear();
          }
          inVal = false;
          inInlineStr = false;
          inInlineText = false;
          phoneticDepth = 0;
        } else if (inCell && !skipCell) {
          if (local == 'v' && !event.isSelfClosing) {
            inVal = true;
          } else if (local == 'is' && !event.isSelfClosing) {
            inInlineStr = true;
          } else if (inInlineStr && local == 'rPh' && !event.isSelfClosing) {
            phoneticDepth++;
          } else if (inInlineStr &&
              phoneticDepth == 0 &&
              local == 't' &&
              !event.isSelfClosing) {
            inInlineText = true;
          }
        }
      } else if (event is XmlTextEvent) {
        if (!skipCell) {
          if (inVal) {
            valBuf.write(event.value);
          } else if (inInlineText && phoneticDepth == 0) {
            inlineBuf.write(event.value);
          }
        }
      } else if (event is XmlCDATAEvent) {
        if (!skipCell) {
          if (inVal) {
            valBuf.write(event.value);
          } else if (inInlineText && phoneticDepth == 0) {
            inlineBuf.write(event.value);
          }
        }
      } else if (event is XmlEndElementEvent) {
        final local = event.localName;
        if (local == 'v' && inVal) {
          inVal = false;
        } else if (local == 't' && inInlineText) {
          inInlineText = false;
        } else if (local == 'rPh' && phoneticDepth > 0) {
          phoneticDepth--;
        } else if (local == 'is' && inInlineStr) {
          inInlineStr = false;
        } else if (local == 'c' && inCell) {
          if (!skipCell) {
            final parsedCell = _decodeCell(
              cellType: cellType,
              styleIdx: styleIdx,
              rawVal: valBuf.toString(),
              inlineText: inlineBuf.toString(),
              sharedStrings: sharedStrings,
              styleKinds: styleKinds,
              date1904: date1904,
            );
            if (!parsedCell.isEmpty) {
              rowCells[colIdx] = parsedCell;
            }
          }
          inCell = false;
          skipCell = false;
        } else if (local == 'row' && inRow) {
          flushRow();
          inRow = false;
        } else if (local == 'sheetData' && inSheetData) {
          // Dừng ngay khi hết <sheetData> để bỏ qua autoFilter / mergeCells / XFD metadata
          break;
        }
      }
    }

    if (!state.layoutResolved && state.buffer.isNotEmpty) {
      _resolveFallbackLayout(state);
    }

    if (state.entries.isEmpty) return null;

    return ParsedSpeedSheet(
      name: sheetName,
      bannerNote: state.bannerNote,
      hasHeader: state.hasHeader,
      isLegacyHint: _looksLikeLegacySheetName(sheetName),
      entries: SpeedEntry.withImportIds(state.entries),
    );
  }

  static void _activateHeaderLayout(
    _SheetParseState state,
    _HeaderMatch header,
  ) {
    state.layoutResolved = true;
    state.hasHeader = true;
    state.columnMap = header.columns;
    state.neededCols = header.columns.values.toSet();
    state.bannerNote = _extractBannerNoteSparse(
      state.buffer,
      header.headerRowIndex,
    );

    final buffered = List<_SparseRow>.from(state.buffer);
    state.buffer.clear();

    for (final row in buffered) {
      if (row.rowIndex > header.headerRowIndex) {
        _consumeDataRow(state, row.rowIndex, row.cells);
      }
    }
  }

  static void _resolveFallbackLayout(_SheetParseState state) {
    final header = _findHeaderRowFromSparse(
      state.buffer,
      maxRowIndex: _headerFallbackRowLimit,
    );
    if (header != null) {
      _activateHeaderLayout(state, header);
      return;
    }

    final headerless = _detectHeaderlessColumnsFromSparse(state.buffer);
    state.layoutResolved = true;
    state.hasHeader = false;
    state.columnMap = headerless;
    state.neededCols = headerless?.values.toSet() ?? const <int>{};

    final buffered = List<_SparseRow>.from(state.buffer);
    state.buffer.clear();

    if (headerless == null || headerless.isEmpty) {
      return;
    }

    for (final row in buffered) {
      _consumeDataRow(state, row.rowIndex, row.cells);
    }
  }

  static void _consumeDataRow(
    _SheetParseState state,
    int rowIndex,
    Map<int, _ParsedCell> cells,
  ) {
    final columns = state.columnMap;
    if (columns == null || columns.isEmpty) return;

    final parsed = _parseDataRowSparse(
      cells: cells,
      rowIndex: rowIndex,
      sheetName: state.sheetName,
      columns: columns,
      currentYear: state.currentYear,
      defaultYear: state.defaultYear,
      lastMonth: state.lastMonth,
      lastDay: state.lastDay,
      lastMachine: state.lastMachine,
      importTime: state.importTime,
    );
    if (parsed == null) return;

    state.currentYear = parsed.year;
    if (parsed.month.isNotEmpty) state.lastMonth = parsed.month;
    if (parsed.day.isNotEmpty) state.lastDay = parsed.day;
    if (parsed.machine.isNotEmpty) state.lastMachine = parsed.machine;
    state.entries.add(parsed);
  }

  static _ParsedCell _decodeCell({
    required String cellType,
    required int styleIdx,
    required String rawVal,
    required String inlineText,
    required List<String> sharedStrings,
    required Uint8List styleKinds,
    required bool date1904,
  }) {
    if (cellType == 'inlineStr') {
      final clean = _cleanText(inlineText);
      return _ParsedCell(text: clean);
    }

    final trimmed = rawVal.trim();
    if (trimmed.isEmpty) return const _ParsedCell(text: '');

    switch (cellType) {
      case 's':
        final idx = int.tryParse(trimmed);
        if (idx == null || idx < 0 || idx >= sharedStrings.length) {
          return const _ParsedCell(text: '');
        }
        return _ParsedCell(text: _cleanText(sharedStrings[idx]));
      case 'str':
        return _ParsedCell(text: _cleanText(trimmed));
      case 'b':
        return _ParsedCell(
          text: (trimmed == '1' || trimmed.toLowerCase() == 'true')
              ? 'Có'
              : 'Không',
        );
      case 'e':
        return const _ParsedCell(text: '');
      case 'd':
        final dt = DateTime.tryParse(trimmed);
        if (dt != null) {
          return _ParsedCell(text: _formatDate(dt), date: dt);
        }
        return _ParsedCell(text: _cleanText(trimmed));
      default:
        final kind =
            (styleIdx >= 0 && styleIdx < styleKinds.length)
                ? styleKinds[styleIdx]
                : _fmtGeneral;
        if (kind == _fmtDate) {
          final serial = double.tryParse(trimmed);
          if (serial != null) {
            final dt = _excelSerialToDate(serial, date1904);
            if (dt != null) {
              return _ParsedCell(text: _formatDate(dt), date: dt);
            }
          }
        } else if (kind == _fmtTime) {
          final serial = double.tryParse(trimmed);
          if (serial != null) {
            return _ParsedCell(text: _excelSerialToTime(serial));
          }
        }
        return _ParsedCell(text: _formatNumberRaw(trimmed));
    }
  }

  static DateTime? _excelSerialToDate(double serial, bool date1904) {
    if (serial.isNaN || serial.isInfinite || serial < 0 || serial > 2958465) {
      return null;
    }
    final wholeDays = serial.floor();
    final seconds = ((serial - wholeDays) * 86400.0).round();

    if (date1904) {
      return DateTime.utc(1904, 1, 1).add(
        Duration(days: wholeDays, seconds: seconds),
      );
    }
    if (wholeDays == 0) {
      return null;
    }
    if (wholeDays < 60) {
      return DateTime.utc(1899, 12, 31).add(
        Duration(days: wholeDays, seconds: seconds),
      );
    }
    if (wholeDays == 60) {
      return DateTime.utc(1900, 2, 28).add(Duration(seconds: seconds));
    }
    // Bù lỗi năm nhuận giả 1900-02-29 của Excel
    return DateTime.utc(1899, 12, 30).add(
      Duration(days: wholeDays, seconds: seconds),
    );
  }

  static String _excelSerialToTime(double serial) {
    final frac = serial - serial.floor();
    final totalMinutes = (frac * 24 * 60).round() % (24 * 60);
    final hour = totalMinutes ~/ 60;
    final minute = totalMinutes % 60;
    return '${_twoDigits(hour)}:${_twoDigits(minute)}';
  }

  static String _formatDate(DateTime dt) =>
      '${_twoDigits(dt.day)}/${_twoDigits(dt.month)}/${dt.year}';

  static String _formatNumberRaw(String trimmed) {
    if (_pureIntPattern.hasMatch(trimmed)) {
      return trimmed;
    }
    final d = double.tryParse(trimmed);
    if (d == null || d.isNaN || d.isInfinite) {
      return _cleanText(trimmed);
    }
    if ((d - d.roundToDouble()).abs() < 1e-9 && d.abs() < 1e15) {
      return d.round().toString();
    }
    final fixed = d
        .toStringAsFixed(4)
        .replaceFirst(_trailingZeroPattern, '')
        .replaceFirst(_trailingDotPattern, '');
    return fixed == '-0' ? '0' : fixed;
  }

  /// Chuyển ký hiệu cột Excel (`A`, `Z`, `AA`, `XFD`, `XFE`, ...) sang chỉ số 0-based
  /// **không giới hạn 16384 cột**.
  static int _parseColumnIndex(String cellRef) {
    var col = 0;
    for (var i = 0; i < cellRef.length; i++) {
      var code = cellRef.codeUnitAt(i);
      if (code >= 97 && code <= 122) {
        code -= 32; // a-z -> A-Z
      }
      if (code < 65 || code > 90) {
        break;
      }
      col = col * 26 + (code - 64);
    }
    return col > 0 ? col - 1 : 0;
  }

  /// Đếm nhanh số thẻ `<row` (kể cả có prefix namespace `<x:row`) trực tiếp trên bytes UTF-8
  /// để không phải cấp phát thêm chuỗi lớn khi file có hàng trăm nghìn dòng.
  static int _estimateRowCountFromBytes(List<int> bytes) {
    var count = 0;
    final len = bytes.length;
    for (var i = 0; i < len - 4; i++) {
      if (bytes[i] != 60) continue; // '<'
      final first = bytes[i + 1];
      if (first == 47 || first == 33 || first == 63) continue; // '/', '!', '?'
      var j = i + 1;
      var sawColon = false;
      // Bỏ qua prefix namespace tùy chọn dạng x:row
      while (j < len - 3 && j - i < 16) {
        final b = bytes[j];
        if (b == 58) {
          // ':'
          j++;
          sawColon = true;
          break;
        }
        if (b == 32 || b == 9 || b == 10 || b == 13 || b == 62 || b == 47) {
          break;
        }
        j++;
      }
      if (!sawColon) {
        j = i + 1;
      }
      if (j + 3 < len &&
          bytes[j] == 114 && // 'r'
          bytes[j + 1] == 111 && // 'o'
          bytes[j + 2] == 119) {
        // 'w'
        final next = bytes[j + 3];
        if (next == 32 ||
            next == 9 ||
            next == 10 ||
            next == 13 ||
            next == 62 || // '>'
            next == 47) {
          // '/'
          count++;
        }
      }
    }
    return count;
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

  static _HeaderMatch? _findHeaderRowFromSparse(
    List<_SparseRow> rows, {
    required int maxRowIndex,
  }) {
    _HeaderMatch? best;
    var bestScore = 0;

    for (final row in rows) {
      if (row.rowIndex >= maxRowIndex) break;
      final cols = <_SpeedField, int>{};

      final sortedCols = row.cells.keys.toList()..sort();
      for (final col in sortedCols) {
        final text = row.cells[col]!.text;
        if (text.isEmpty) continue;
        final field = _matchHeaderField(text);
        if (field != null && !cols.containsKey(field)) {
          cols[field] = col;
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
        best = _HeaderMatch(headerRowIndex: row.rowIndex, columns: cols);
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

  static String _extractBannerNoteSparse(
    List<_SparseRow> rows,
    int headerRowIndex,
  ) {
    if (headerRowIndex <= 0) return '';
    final parts = <String>[];
    for (final row in rows) {
      if (row.rowIndex >= headerRowIndex) break;
      final sortedCols = row.cells.keys.toList()..sort();
      for (final col in sortedCols) {
        final text = row.cells[col]!.text;
        if (text.isNotEmpty && !parts.contains(text)) {
          parts.add(text);
        }
      }
    }
    return parts.join(' • ');
  }

  /// Tự nhận diện vị trí cột trên tập thưa cho sheet không có tiêu đề (như Sheet2),
  /// chỉ duyệt các cột thực sự có dữ liệu (an toàn kể cả khi có ô rác ở cột XFD).
  static Map<_SpeedField, int>? _detectHeaderlessColumnsFromSparse(
    List<_SparseRow> rows,
  ) {
    final sampledRows = <_SparseRow>[];
    for (final row in rows) {
      if (row.rowIndex >= _headerlessSampleLimit &&
          sampledRows.length >= _headerlessSampleLimit) {
        break;
      }
      final nonEmptyCount = row.cells.values
          .where((c) => c.text.isNotEmpty)
          .length;
      if (nonEmptyCount >= 3) {
        sampledRows.add(row);
        if (sampledRows.length >= _headerlessSampleLimit) break;
      }
    }

    if (sampledRows.length < 2) {
      return null;
    }

    final presentColsSet = <int>{};
    for (final row in sampledRows) {
      for (final entry in row.cells.entries) {
        if (entry.value.text.isNotEmpty) {
          presentColsSet.add(entry.key);
        }
      }
    }
    final presentCols = presentColsSet.toList()..sort();
    if (presentCols.length < 3) return null;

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

    for (final c in presentCols) {
      var productHits = 0;
      var groupHits = 0;
      for (final row in sampledRows) {
        final val = row.cells[c]?.text ?? '';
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
    for (final c in presentCols) {
      if (c == productCol || c == groupCol) continue;
      if (c < productCol) continue;
      var speedHits = 0;
      for (final row in sampledRows) {
        if (_looksLikeSpeedValue(row.cells[c]?.text ?? '')) speedHits++;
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
      if (_columnMatchesSparse(
        sampledRows,
        groupCol - 1,
        _looksLikeMachineInt,
      )) {
        machineCol = groupCol - 1;
      }
    }
    if (machineCol == null) {
      for (final c in presentCols) {
        if (c >= productCol) break;
        if (c == groupCol) continue;
        if (_columnMatchesSparse(sampledRows, c, _looksLikeMachineInt) &&
            c >= 1 &&
            sampledRows.any((r) => (r.cells[c]?.text ?? '').isNotEmpty)) {
          machineCol = c;
        }
      }
    }

    if (presentCols.last > 1 &&
        machineCol != 0 &&
        _columnMatchesSparse(
          sampledRows,
          0,
          _looksLikeMonthInt,
          minHits: 1,
        )) {
      monthCol = 0;
    }
    if (presentCols.last > 1 &&
        machineCol != 1 &&
        _columnMatchesSparse(sampledRows, 1, _looksLikeDayInt, minHits: 1)) {
      dayCol = 1;
    }

    if (speedCol - productCol == 2) {
      tensionCol = productCol + 1;
    } else {
      for (final c in presentCols) {
        if (c > productCol && c < speedCol) {
          tensionCol = c;
          break;
        }
      }
    }

    if (sampledRows.any((r) => (r.cells[speedCol! + 1]?.text ?? '').isNotEmpty)) {
      accelCol = speedCol + 1;
    }
    if (sampledRows.any((r) => (r.cells[speedCol! + 2]?.text ?? '').isNotEmpty)) {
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

  static bool _columnMatchesSparse(
    List<_SparseRow> rows,
    int col,
    bool Function(String) predicate, {
    int minHits = 2,
  }) {
    var hits = 0;
    for (final row in rows) {
      final text = row.cells[col]?.text ?? '';
      if (text.isEmpty) continue;
      if (!predicate(text)) return false;
      hits++;
    }
    return hits >= minHits;
  }

  static bool _looksLikeProductCode(String s) {
    final trimmed = s.trim();
    if (trimmed.length < 4) return false;
    if (trimmed.split(' ').length > 3) return false;
    return _letterPattern.hasMatch(trimmed) && _digitPattern.hasMatch(trimmed);
  }

  static bool _looksLikeGroupRange(String s) =>
      _groupRangePattern.hasMatch(s.trim());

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

  static SpeedEntry? _parseDataRowSparse({
    required Map<int, _ParsedCell> cells,
    required int rowIndex,
    required String sheetName,
    required Map<_SpeedField, int> columns,
    required int currentYear,
    required int defaultYear,
    required String lastMonth,
    required String lastDay,
    required String lastMachine,
    required DateTime importTime,
  }) {
    _ParsedCell? rawCol(_SpeedField field) {
      final idx = columns[field];
      if (idx == null) return null;
      return cells[idx];
    }

    String readCol(_SpeedField field) => rawCol(field)?.text ?? '';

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

    final parsedDate = _parseDatePairSparse(
      rawCol(_SpeedField.month),
      rawCol(_SpeedField.day),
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
      } else if (prevM != null &&
          curM != null &&
          prevM <= 2 &&
          curM >= 11 &&
          currentYear > defaultYear) {
        // Dòng tháng 12 ghi bổ sung sau khi đã sang năm mới.
        resolvedYear = currentYear - 1;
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

  static ({int? year, String month, String day}) _parseDatePairSparse(
    _ParsedCell? monthCell,
    _ParsedCell? dayCell,
  ) {
    final fromDay = _extractDateFromCell(dayCell);
    if (fromDay != null) {
      return fromDay;
    }
    final fromMonth = _extractDateFromCell(monthCell);
    if (fromMonth != null) {
      return fromMonth;
    }
    return (
      year: null,
      month: monthCell?.text ?? '',
      day: dayCell?.text ?? '',
    );
  }

  static ({int? year, String month, String day})? _extractDateFromCell(
    _ParsedCell? cell,
  ) {
    if (cell == null) return null;

    final dt = cell.date;
    if (dt != null) {
      return (
        year: dt.year,
        month: '${dt.month}',
        day: '${_twoDigits(dt.day)}/${_twoDigits(dt.month)}',
      );
    }

    final text = cell.text;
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
    while (clean.startsWith('/')) {
      clean = clean.substring(1);
    }
    while (clean.startsWith('../')) {
      clean = clean.substring(3);
    }
    if (!clean.startsWith('xl/')) {
      clean = 'xl/$clean';
    }
    return clean;
  }

  static String _cleanText(String raw) {
    return raw.replaceAll(_whitespaceControlPattern, ' ').trim();
  }

  static String _twoDigits(int value) => value < 10 ? '0$value' : '$value';
}
