import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:det_app/models/speed_entry.dart';
import 'package:det_app/services/speed_excel_parser.dart';
import 'package:det_app/services/speed_storage.dart';
import 'package:excel/excel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xml/xml.dart';

void _setRow(Sheet sheet, int rowIndex, List<CellValue?> values) {
  for (var col = 0; col < values.length; col++) {
    final val = values[col];
    if (val == null) continue;
    sheet.updateCell(
      CellIndex.indexByColumnRow(columnIndex: col, rowIndex: rowIndex),
      val,
    );
  }
}

Uint8List _buildSampleWorkbookBytes() {
  final excel = Excel.createExcel();
  final defaultSheet = excel.getDefaultSheet();

  // Sheet 1: Header ở dòng 1 (index 0) giống sheet "tốc độ"
  final mainSheet = excel['tốc độ'];
  _setRow(mainSheet, 0, [
    TextCellValue('tháng'),
    TextCellValue('ngày '),
    TextCellValue('máy'),
    TextCellValue('nhóm'),
    TextCellValue('JC/C'),
    TextCellValue('chỉ số'),
    TextCellValue('mã hàng '),
    TextCellValue('sức căng '),
    TextCellValue('tốc độ'),
    TextCellValue('tăng tốc'),
    TextCellValue('tốc độ thấp nhất'),
  ]);
  _setRow(mainSheet, 1, [
    const IntCellValue(7),
    const IntCellValue(31),
    const IntCellValue(1),
    TextCellValue('1-12'),
    TextCellValue('C'),
    const IntCellValue(15),
    TextCellValue('D86CCCS15-430-TS'),
    const DoubleCellValue(18.5),
    const IntCellValue(1300),
    TextCellValue('10s-12s-15s'),
    null,
  ]);
  // Dòng dưới để trống tháng (ô gộp dọc) và đổi máy -> kế thừa tháng 7
  _setRow(mainSheet, 2, [
    null,
    const IntCellValue(31),
    const IntCellValue(2),
    TextCellValue('5-40'),
    TextCellValue('JC'),
    const IntCellValue(50),
    TextCellValue('A55/F66JC50-CFA2-B'),
    TextCellValue('45*50'),
    const IntCellValue(1450),
    const IntCellValue(100),
    const IntCellValue(80),
  ]);

  // Sheet 2: Có dòng banner lưu ý ở index 0, header thực ở index 1 (giống "TÔC ĐÔ DABAN")
  final dabanSheet = excel['TÔC ĐÔ DABAN '];
  _setRow(dabanSheet, 0, [
    null,
    TextCellValue(
      'NHỮNG MÃ NÀO CHƯA NHẬP THÌ SỢI (CSR SỢI ĐÔI) TỐC ĐỘ ĐIỀU 1350',
    ),
  ]);
  _setRow(dabanSheet, 1, [
    TextCellValue('tháng'),
    TextCellValue('ngày'),
    TextCellValue('MÁY'),
    TextCellValue('JC/C'),
    TextCellValue('CHỈ SỐ'),
    TextCellValue('mã hàng'),
    TextCellValue('tốc độ'),
  ]);
  _setRow(dabanSheet, 2, [
    const DateCellValue(year: 2026, month: 4, day: 20),
    const DateCellValue(year: 2026, month: 4, day: 20),
    const IntCellValue(3),
    null,
    null,
    TextCellValue('D86CSR10-T'),
    const IntCellValue(1350),
  ]);
  // Dòng kế tiếp trống ngày -> kế thừa 20/04
  _setRow(dabanSheet, 3, [
    null,
    null,
    const IntCellValue(1),
    null,
    null,
    TextCellValue('D83CC6SB-DP114A-T'),
    const IntCellValue(1300),
  ]);
  _setRow(dabanSheet, 4, [
    TextCellValue('NGÀY 21/04'),
    TextCellValue('NGÀY 21/04'),
    const IntCellValue(26),
    TextCellValue('C'),
    const DoubleCellValue(7.5),
    TextCellValue('D83STCC7.5-500-T'),
    const IntCellValue(1350),
  ]);

  // Sheet 3: Không có dòng header, bắt đầu thẳng bằng dữ liệu (giống "Sheet2")
  final headerlessSheet = excel['Sheet2'];
  _setRow(headerlessSheet, 0, [
    const IntCellValue(8),
    const IntCellValue(17),
    const IntCellValue(1),
    TextCellValue('1-24'),
    null,
    null,
    TextCellValue('D83CCSR10SB-VP02A-380-TS'),
    const DoubleCellValue(32.8),
    const IntCellValue(1350),
    TextCellValue('10s-12s-15s'),
  ]);
  _setRow(headerlessSheet, 1, [
    null,
    const IntCellValue(17),
    const IntCellValue(2),
    TextCellValue('29-72'),
    null,
    null,
    TextCellValue('F66JC50-CFA0-SKB'),
    TextCellValue('45*50'),
    const IntCellValue(1450),
    const IntCellValue(100),
    const IntCellValue(80),
  ]);

  // Sheet 4: Ghi chú văn bản thuần (bị bỏ qua không nhận nhầm thành bảng tốc độ)
  final noteSheet = excel['Ghi chú bảo trì'];
  _setRow(noteSheet, 0, [TextCellValue('Đầu tháng 4 hư màn hình trên máy 6')]);
  _setRow(noteSheet, 1, [TextCellValue('Cuối tháng 5 hư thêm màn hình máy 12')]);

  // Sheet 5: Sheet cũ
  final oldSheet = excel['TDHANG NGÀY cũ'];
  _setRow(oldSheet, 0, [
    TextCellValue('máy'),
    TextCellValue('mã hàng'),
    TextCellValue('tốc độ'),
  ]);
  _setRow(oldSheet, 1, [
    const IntCellValue(0),
    TextCellValue('D77CCSR7SB-X110B-TS'),
    const IntCellValue(1100),
  ]);

  if (defaultSheet != null && defaultSheet == 'Sheet1') {
    excel.delete(defaultSheet);
  }

  return Uint8List.fromList(excel.encode()!);
}

void main() {
  test('SpeedExcelParser nhận diện đầy đủ các dạng sheet tốc độ và bỏ qua sheet văn bản', () {
    final bytes = _buildSampleWorkbookBytes();
    final workbook = SpeedExcelParser.parseBytes(bytes);

    expect(
      workbook.sheets.map((s) => s.name).toList(),
      containsAll(['tốc độ', 'TÔC ĐÔ DABAN', 'Sheet2', 'TDHANG NGÀY cũ']),
    );
    expect(
      workbook.sheets.any((s) => s.name == 'Ghi chú bảo trì'),
      isFalse,
    );

    final main = workbook.sheets.firstWhere((s) => s.name == 'tốc độ');
    expect(main.entries.length, 2);
    expect(main.entries[0].dateLabel, '31/7');
    expect(main.entries[0].fiberType, 'C');
    expect(main.entries[0].yarnCount, '15');
    expect(main.entries[0].tension, '18.5');
    expect(main.entries[0].speed, '1300');
    // Kế thừa tháng 7 khi ô tháng để trống
    expect(main.entries[1].dateLabel, '31/7');
    expect(main.entries[1].machine, '2');
    expect(main.entries[1].minSpeed, '80');

    final daban = workbook.sheets.firstWhere((s) => s.name == 'TÔC ĐÔ DABAN');
    expect(daban.bannerNote, contains('CSR SỢI ĐÔI'));
    expect(daban.entries.length, 3);
    expect(daban.entries[0].dateLabel, '20/04');
    // Kế thừa 20/04 khi dòng dưới trống cả tháng & ngày
    expect(daban.entries[1].dateLabel, '20/04');
    expect(daban.entries[1].machine, '1');
    expect(daban.entries[2].dateLabel, '21/04');
    expect(daban.entries[2].yarnCount, '7.5');

    final headerless = workbook.sheets.firstWhere((s) => s.name == 'Sheet2');
    expect(headerless.hasHeader, isFalse);
    expect(headerless.isLegacyHint, isTrue);
    expect(headerless.entries.length, 2);
    expect(headerless.entries[0].productCode, 'D83CCSR10SB-VP02A-380-TS');
    expect(headerless.entries[0].speed, '1350');
    expect(headerless.entries[0].group, '1-24');
    expect(headerless.entries[1].minSpeed, '80');

    final legacy = workbook.sheets.firstWhere((s) => s.name == 'TDHANG NGÀY cũ');
    expect(legacy.isLegacyHint, isTrue);
  });

  test('SpeedEntry tìm kiếm không dấu, bỏ dấu gạch nối và serialize JSON chuẩn', () {
    final now = DateTime(2026, 8, 17, 9, 30);
    final entry = SpeedEntry(
      id: 'row_1',
      sheetName: 'tốc độ',
      month: '7',
      day: '31',
      machine: '26',
      group: '37-48',
      fiberType: 'CSR',
      yarnCount: '10',
      productCode: 'D83CCSR10SB-VP02A-380-TS',
      tension: '26.6',
      speed: '1350',
      acceleration: '10s-12s-15s',
      minSpeed: '80',
      updatedAt: now,
    );

    expect(entry.matchesQuery('vp02a'), isTrue);
    expect(entry.matchesQuery('may 26 1350'), isTrue);
    expect(entry.matchesQuery('d83ccsr10sbvp02a'), isTrue);
    expect(entry.matchesQuery('jc50'), isFalse);

    final dataset = SpeedDataset(
      sourceFileName: 'toc_do.xlsx',
      importedAt: now,
      sheets: const [
        SpeedSheetSummary(name: 'tốc độ', rowCount: 1),
      ],
      entries: [entry],
    );

    final restored = SpeedDataset.fromJson(dataset.toJson());
    expect(restored.sourceFileName, 'toc_do.xlsx');
    expect(restored.entries.length, 1);
    expect(restored.entries.first.productCode, 'D83CCSR10SB-VP02A-380-TS');
    expect(restored.entries.first.dateLabel, '31/7');
  });

  test('SpeedStorage lưu, đọc, cập nhật và xóa dòng offline ra file JSON', () async {
    final tempDir = Directory.systemTemp.createTempSync('speed_storage_unit_');
    SpeedStorage.instance.setBaseDirForTest(tempDir);
    addTearDown(() {
      SpeedStorage.instance.setBaseDirForTest(null);
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
    });

    final empty = await SpeedStorage.instance.loadDataset();
    expect(empty.entries, isEmpty);

    final now = DateTime(2026, 8, 17);
    final e1 = SpeedEntry(
      id: 'id_1',
      sheetName: 'tốc độ',
      machine: '3',
      productCode: 'D86CSR10-T',
      speed: '1350',
      updatedAt: now,
    );
    await SpeedStorage.instance.saveDataset(
      SpeedDataset(
        sourceFileName: 'test.xlsx',
        importedAt: now,
        sheets: const [SpeedSheetSummary(name: 'tốc độ', rowCount: 1)],
        entries: [e1],
      ),
    );

    final loaded = await SpeedStorage.instance.loadDataset();
    expect(loaded.sourceFileName, 'test.xlsx');
    expect(loaded.entries.length, 1);
    expect(loaded.entries.first.speed, '1350');

    final e2 = SpeedEntry(
      id: 'id_2',
      sheetName: 'tốc độ',
      machine: '5',
      productCode: 'A55JC50-T',
      speed: '1450',
      updatedAt: now,
    );
    final afterUpsert = await SpeedStorage.instance.upsertEntry(e2);
    expect(afterUpsert.entries.length, 2);

    final afterDelete = await SpeedStorage.instance.deleteEntry('id_1');
    expect(afterDelete.entries.length, 1);
    expect(afterDelete.entries.first.id, 'id_2');

    final afterClear = await SpeedStorage.instance.clearAll();
    expect(afterClear.entries, isEmpty);
  });

  test('Sắp xếp mới nhất đến cũ nhất và tìm kiếm nhanh trên 10.000 dòng', () {
    final wb = SpeedExcelParser.parseBytes(_buildSampleWorkbookBytes());
    final allEntries = wb.sheets.expand((s) => s.entries).toList()
      ..sort(SpeedEntry.compareNewestFirst);

    // 17/8 (Sheet2) > 31/7 (tốc độ) > 21/04 > 20/04 (TÔC ĐÔ DABAN) đều chung năm 2026
    expect(allEntries.first.dateLabel, '17/8');
    expect(
      allEntries.map((e) => e.dateSortKey).toList(),
      orderedEquals(
        (allEntries.map((e) => e.dateSortKey).toList()
          ..sort((a, b) => b.compareTo(a))),
      ),
    );

    final baseTime = DateTime(2026, 8, 1);
    final largeList = List<SpeedEntry>.generate(10000, (i) {
      final day = (i % 28) + 1;
      final month = ((i ~/ 28) % 8) + 1;
      return SpeedEntry(
        id: 'bulk_$i',
        sheetName: 'tốc độ',
        year: 2026,
        month: '$month',
        day: '$day',
        rowOrder: i + 1,
        machine: '${(i % 27) + 1}',
        fiberType: i.isEven ? 'CSR' : 'JC',
        productCode: 'D86TEST-$i-VP02A',
        speed: i.isEven ? '1350' : '1400',
        updatedAt: baseTime,
      );
    });

    final sw = Stopwatch()..start();
    largeList.sort(SpeedEntry.compareNewestFirst);
    final prepared = SpeedEntry.prepareQuery('csr 1350 999');
    final hits = largeList
        .where(
          (e) => e.matchesPreparedQuery(
            prepared.tokens,
            prepared.compactTokens,
          ),
        )
        .toList();
    sw.stop();

    expect(largeList.first.dateLabel, '28/8');
    expect(hits, isNotEmpty);
    expect(hits.first.dateSortKey >= hits.last.dateSortKey, isTrue);
    // Máy CI chạy nhiều file test song song nên thời gian dao động lớn;
    // ngưỡng này chỉ để bắt trường hợp chậm bất thường, không phải đo hiệu năng.
    expect(
      sw.elapsedMilliseconds,
      lessThan(15000),
      reason: 'Sắp xếp + tìm kiếm 10.000 dòng mất ${sw.elapsedMilliseconds} ms',
    );
  });

  test('inspectWorkbook nhận diện sheet ẩn XML và parseSelectedSheets chỉ giải mã sheet được chọn',
      () {
    final rawBytes = _buildSampleWorkbookBytes();
    final archive = ZipDecoder().decodeBytes(rawBytes);
    final patched = Archive();

    for (final file in archive.files) {
      if (!file.isFile) continue;
      if (file.name == 'xl/workbook.xml') {
        final doc = XmlDocument.parse(utf8.decode(file.content as List<int>));
        for (final el in doc.findAllElements('sheet')) {
          if (el.getAttribute('name') == 'TDHANG NGÀY cũ') {
            el.setAttribute('state', 'hidden');
          }
        }
        final xmlBytes = utf8.encode(doc.toXmlString());
        patched.addFile(ArchiveFile(file.name, xmlBytes.length, xmlBytes));
      } else {
        final content = file.content as List<int>;
        patched.addFile(ArchiveFile(file.name, content.length, content));
      }
    }

    final patchedBytes = Uint8List.fromList(ZipEncoder().encode(patched)!);
    final previews = SpeedExcelParser.inspectWorkbook(patchedBytes);

    final hiddenPreview = previews.firstWhere(
      (p) => p.name == 'TDHANG NGÀY cũ',
    );
    expect(hiddenPreview.isHiddenInExcel, isTrue);
    expect(hiddenPreview.isLegacyHint, isTrue);

    final mainPreview = previews.firstWhere((p) => p.name == 'tốc độ');
    expect(mainPreview.isHiddenInExcel, isFalse);
    expect(mainPreview.estimatedRows, 3);

    final selectedWb = SpeedExcelParser.parseSelectedSheets(
      patchedBytes,
      selectedSheetNames: const {'tốc độ'},
    );
    expect(selectedWb.sheets.map((s) => s.name).toList(), ['tốc độ']);
    expect(selectedWb.totalEntries, 2);
  });

  test('Đọc mượt file Excel có XFD/16384 cột, autoFilter toàn dòng, definedName và vượt cột XFE',
      () {
    final archive = Archive();
    void addXml(String path, String xml) {
      final data = utf8.encode(xml);
      archive.addFile(ArchiveFile(path, data.length, data));
    }

    addXml(
      'xl/workbook.xml',
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" '
      'xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">'
      '<sheets><sheet name="tốc độ" sheetId="1" r:id="rId1"/></sheets>'
      '<definedNames>'
      '<definedName name="_xlnm._FilterDatabase" localSheetId="0" hidden="1">'
      "'tốc độ'!\$A\$1:\$XFD\$100"
      '</definedName>'
      '</definedNames>'
      '</workbook>',
    );
    addXml(
      'xl/_rels/workbook.xml.rels',
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
      '<Relationship Id="rId1" Target="worksheets/sheet1.xml"/>'
      '</Relationships>',
    );
    addXml(
      'xl/styles.xml',
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<styleSheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">'
      '<numFmts count="1"><numFmt numFmtId="166" formatCode="0.0"/></numFmts>'
      '<cellXfs count="3">'
      '<xf numFmtId="0"/>'
      '<xf numFmtId="14"/>'
      '<xf numFmtId="166"/>'
      '</cellXfs>'
      '</styleSheet>',
    );
    addXml(
      'xl/sharedStrings.xml',
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<sst xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">'
      '<si><t>ngày</t></si>'
      '<si><t>máy</t></si>'
      '<si><t>mã hàng</t></si>'
      '<si><t>sức căng</t></si>'
      '<si><t>tốc độ</t></si>'
      '<si><r><t>D86</t></r><r><t>CSR10-XFD</t></r><rPh sb="0" eb="1"><t>ph</t></rPh></si>'
      '</sst>',
    );
    addXml(
      'xl/worksheets/sheet1.xml',
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">'
      '<dimension ref="A1:XFE3"/>'
      '<cols><col min="1" max="16384" width="10"/></cols>'
      '<sheetData>'
      '<row r="1">'
      '<c r="A1" t="s"><v>0</v></c>'
      '<c r="B1" t="s"><v>1</v></c>'
      '<c r="C1" t="s"><v>2</v></c>'
      '<c r="D1" t="s"><v>3</v></c>'
      '<c r="E1" t="s"><v>4</v></c>'
      '<c r="XFD1" t="inlineStr"><is><t>rac_xfd</t></is></c>'
      '<c r="XFE1" t="inlineStr"><is><t>rac_xfe</t></is></c>'
      '</row>'
      '<row r="2">'
      '<c r="A2" s="1"><v>46132</v></c>'
      '<c r="B2"><v>5</v></c>'
      '<c r="C2" t="s"><v>5</v></c>'
      '<c r="D2" s="2"><v>32.799999999999997</v></c>'
      '<c r="E2"><f>1000+350</f><v>1350</v></c>'
      '<c r="XFD2" t="inlineStr"><is><t>ignore_me</t></is></c>'
      '</row>'
      '<row r="3">'
      '<c r="A3" t="d"><v>2026-04-21</v></c>'
      '<c r="B3"><v>6</v></c>'
      '<c r="C3" t="inlineStr"><is><t>A55JC50&amp;PRO</t></is></c>'
      '<c r="D3"><v>18.25</v></c>'
      '<c r="E3"><v>1450</v></c>'
      '<c r="XFE3"><v>99999</v></c>'
      '</row>'
      '</sheetData>'
      '<autoFilter ref="A1:XFD3"/>'
      '</worksheet>',
    );

    final bytes = Uint8List.fromList(ZipEncoder().encode(archive)!);
    final previews = SpeedExcelParser.inspectWorkbook(bytes);
    expect(previews.length, 1);
    expect(previews.first.estimatedRows, 3);

    final wb = SpeedExcelParser.parseSelectedSheets(
      bytes,
      selectedSheetNames: const {'tốc độ'},
    );
    expect(wb.totalEntries, 2);
    final e0 = wb.sheets.first.entries[0];
    expect(e0.year, 2026);
    expect(e0.dateLabel, '20/04');
    expect(e0.machine, '5');
    expect(e0.productCode, 'D86CSR10-XFD');
    expect(e0.tension, '32.8');
    expect(e0.speed, '1350');

    final e1 = wb.sheets.first.entries[1];
    expect(e1.dateLabel, '21/04');
    expect(e1.productCode, 'A55JC50&PRO');
    expect(e1.tension, '18.25');
    expect(e1.speed, '1450');
  });

  test('Nhập không giới hạn 30.000 dòng Excel XML kèm namespace x: nhanh và đầy đủ', () {
    final rowsBuf = StringBuffer()
      ..write(
        '<x:row r="1">'
        '<x:c r="A1" t="inlineStr"><x:is><x:t>máy</x:t></x:is></x:c>'
        '<x:c r="B1" t="inlineStr"><x:is><x:t>mã hàng</x:t></x:is></x:c>'
        '<x:c r="C1" t="inlineStr"><x:is><x:t>tốc độ</x:t></x:is></x:c>'
        '<x:c r="XFD1"/>'
        '</x:row>',
      );
    const totalDataRows = 30000;
    for (var i = 0; i < totalDataRows; i++) {
      final rowNum = i + 2;
      rowsBuf.write(
        '<x:row r="$rowNum">'
        '<x:c r="A$rowNum"><x:v>${(i % 40) + 1}</x:v></x:c>'
        '<x:c r="B$rowNum" t="inlineStr"><x:is><x:t>M-$i</x:t></x:is></x:c>'
        '<x:c r="C$rowNum"><x:v>${1000 + (i % 600)}</x:v></x:c>'
        '</x:row>',
      );
    }

    final archive = Archive();
    void addXml(String path, String xml) {
      final data = utf8.encode(xml);
      archive.addFile(ArchiveFile(path, data.length, data));
    }

    addXml(
      'xl/workbook.xml',
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<x:workbook xmlns:x="http://schemas.openxmlformats.org/spreadsheetml/2006/main" '
      'xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">'
      '<x:workbookPr date1904="1"/>'
      '<x:sheets><x:sheet name="siêu lớn" sheetId="1" r:id="rId1"/></x:sheets>'
      '</x:workbook>',
    );
    addXml(
      'xl/_rels/workbook.xml.rels',
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
      '<Relationship Id="rId1" Target="/xl/worksheets/sheet1.xml"/>'
      '</Relationships>',
    );
    addXml(
      'xl/worksheets/sheet1.xml',
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<x:worksheet xmlns:x="http://schemas.openxmlformats.org/spreadsheetml/2006/main">'
      '<x:cols><x:col min="4" max="16384" width="9"/></x:cols>'
      '<x:sheetData>$rowsBuf</x:sheetData>'
      '<x:autoFilter ref="A1:XFD30001"/>'
      '</x:worksheet>',
    );

    final bytes = Uint8List.fromList(ZipEncoder().encode(archive)!);
    final previews = SpeedExcelParser.inspectWorkbook(bytes);
    expect(previews.length, 1);
    expect(previews.first.estimatedRows, totalDataRows + 1);

    final wb = SpeedExcelParser.parseSelectedSheets(
      bytes,
      selectedSheetNames: const {'siêu lớn'},
    );
    expect(wb.totalEntries, totalDataRows);
    expect(wb.sheets.first.entries.first.productCode, 'M-0');
    expect(wb.sheets.first.entries.last.productCode, 'M-${totalDataRows - 1}');
  });

  group('năm của dòng chỉ ghi tháng', () {
    List<int> years(List<int> months, DateTime importedAt) {
      final excel = Excel.createExcel();
      final sheet = excel['tốc độ'];
      _setRow(sheet, 0, [
        for (final h in ['tháng', 'ngày', 'máy', 'mã hàng', 'tốc độ'])
          TextCellValue(h),
      ]);
      for (final (i, m) in months.indexed) {
        _setRow(sheet, i + 1, [
          IntCellValue(m),
          const IntCellValue(5),
          const IntCellValue(1),
          TextCellValue('D86CSR$i'),
          const IntCellValue(1300),
        ]);
      }
      return [
        for (final e in SpeedExcelParser.parseBytes(
          Uint8List.fromList(excel.encode()!),
          timestamp: importedAt,
        ).sheets.single.entries)
          e.year,
      ];
    }

    test('tháng 1 nhập lại bảng của cả năm cũ', () {
      expect(years([7, 12], DateTime(2027, 1, 5)), [2026, 2026]);
      expect(years([11, 12, 1], DateTime(2027, 1, 5)), [2026, 2026, 2027]);
      expect(years([7, 12], DateTime(2026, 12, 25)), [2026, 2026]);
    });

    test('dòng tháng 12 ghi bổ sung sau tháng 1 vẫn là năm cũ', () {
      expect(
        years([12, 1, 12, 1], DateTime(2027, 1, 20)),
        [2026, 2027, 2026, 2027],
      );
    });
  });
}
