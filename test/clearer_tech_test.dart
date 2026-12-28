import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:det_app/models/clearer_tech.dart';
import 'package:det_app/models/machine_panels.dart';
import 'package:det_app/screens/clearer_tech_screen.dart';
import 'package:det_app/services/ai_chat_storage.dart';
import 'package:det_app/services/app_backup_service.dart';
import 'package:det_app/services/calculation_history_storage.dart';
import 'package:det_app/services/clearer_tech_storage.dart';
import 'package:det_app/services/note_storage.dart';
import 'package:det_app/services/speed_excel_parser.dart';
import 'package:det_app/services/speed_storage.dart';
import 'package:det_app/services/technology_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Ô trong file mẫu: chuỗi là chữ, số là số, `(số,)` là số định dạng phần trăm.
String _cellXml(String ref, Object value) => switch (value) {
      (num v,) => '<c r="$ref" s="1"><v>$v</v></c>',
      num v => '<c r="$ref" s="0"><v>$v</v></c>',
      _ => '<c r="$ref" t="inlineStr"><is><t>$value</t></is></c>',
    };

String _rowXml(int r, Map<String, Object> cells, {bool hidden = false}) =>
    '<row r="$r"${hidden ? ' hidden="1"' : ''}>'
    '${cells.entries.map((e) => _cellXml('${e.key}$r', e.value)).join()}</row>';

Uint8List _workbook(Map<String, String> sheets, {String comments = ''}) {
  const main = 'http://schemas.openxmlformats.org/spreadsheetml/2006/main';
  const rel =
      'http://schemas.openxmlformats.org/officeDocument/2006/relationships';
  final archive = Archive();
  void add(String path, String content) {
    final bytes = utf8.encode(content);
    archive.addFile(ArchiveFile(path, bytes.length, bytes));
  }

  final names = sheets.keys.toList();
  add(
    'xl/workbook.xml',
    '<workbook xmlns="$main" xmlns:r="$rel"><sheets>'
        '${[for (var i = 0; i < names.length; i++) '<sheet name="${names[i]}" sheetId="${i + 1}" r:id="rId${i + 1}"/>'].join()}'
        '</sheets></workbook>',
  );
  add(
    'xl/_rels/workbook.xml.rels',
    '<Relationships>${[for (var i = 0; i < names.length; i++) '<Relationship Id="rId${i + 1}" Type="$rel/worksheet" Target="worksheets/sheet${i + 1}.xml"/>'].join()}</Relationships>',
  );
  add(
    'xl/styles.xml',
    '<styleSheet xmlns="$main"><numFmts><numFmt numFmtId="176" formatCode="0.0%"/></numFmts>'
        '<cellXfs><xf numFmtId="0"/><xf numFmtId="176"/></cellXfs></styleSheet>',
  );
  for (var i = 0; i < names.length; i++) {
    add(
      'xl/worksheets/sheet${i + 1}.xml',
      '<worksheet xmlns="$main"><sheetData>${sheets[names[i]]}</sheetData></worksheet>',
    );
  }
  if (comments.isNotEmpty) {
    add(
      'xl/worksheets/_rels/sheet1.xml.rels',
      '<Relationships><Relationship Id="rId1" Type="$rel/comments" Target="../comments1.xml"/></Relationships>',
    );
    add(
      'xl/comments1.xml',
      '<comments xmlns="$main"><commentList>$comments</commentList></comments>',
    );
  }
  return Uint8List.fromList(ZipEncoder().encode(archive)!);
}

final String _uster = [
  _rowXml(1, {'A': 'Tổng hợp'}),
  _rowXml(2, {
    'A': '序号', 'B': '月份', 'C': '配棉', 'D': '纺纱形式', 'F': '客户', 'G': '品种', //
    'H': 'NSL', 'L': 'T', 'N': 'VEG', 'O': 'CV', 'Q': '张力', 'R': '速度', 'S': '备注',
  }),
  _rowXml(3, {
    'H': 'NSL1', 'J': 'NSL2', 'L': 'T1', 'N': 'VEG', 'O': 'chiều dài', 'P': '+', //
  }),
  _rowXml(4, {
    'I': 'cm', 'J': '%', 'K': 'cm', 'L': '%', 'M': 'cm', 'P': '%', //
  }),
  _rowXml(
    5,
    {
      'A': 1, 'B': 7, 'C': 'D83', 'D': 'CSR', 'E': 39.200000000000003, //
      'G': 'D83CSR10-T', 'H': (2.2999999999999998,), 'I': 0.4, 'J': 0.16,
      'K': 1, 'L': (0.095,), 'M': 3.2, 'N': 'mở', 'O': 50, 'P': 16,
      'Q': '18.2\n(TL 1.88)', 'R': 1350, 'S': 'NSL1 210->215',
    },
    hidden: true,
  ),
  _rowXml(6, {
    'A': 2, 'B': 9, 'C': 'D86', 'D': 'CC', 'E': 10, 'G': 'D83CSR10-T', //
    'H': (2,), 'J': (0.9,), 'Q': '45*50', 'R': 1400,
  }),
  _rowXml(7, {
    'A': 3, 'B': 9, 'C': 'G54', 'D': 'SFA0', 'E': 16, 'H': (2,), 'I': 0.4, //
    'J': (1.2,), 'K': 1, 'L': (0.3,), 'M': 3,
  }),
].join();

final Uint8List _file = _workbook(
  {
    '2026年USTER自络工艺汇总二期': _uster,
    'Sheet1': _rowXml(1, {'A': 'trống'}),
  },
  comments:
      '<comment ref="R5"><text><r><t>Nguyen :\nMAY 0,3 1000\n</t></r></text></comment>'
      '<comment ref="B6"><text><t>13/11/2026</t></text></comment>'
      '<comment ref="C6"><text><t></t></text></comment>',
);

void main() {
  final sheets = ClearerTechParser.parse(_file, sourceFile: 'cn.xlsx');

  test('đọc tiêu đề nhiều tầng, dòng ẩn, phần trăm và ghi chú ô', () {
    final sheet = sheets.single;
    expect(sheet.displayName, '2026 USTER tổng hợp xưởng 2');
    expect(sheet.items.length, 3);

    final first = sheet.items.first;
    expect(first.code, 'D83CSR10-T');
    expect((first.month, first.count, first.spin), (7, '39.2', 'CSR'));
    expect((first.speed, first.tension), ('1350', '18.2\n(TL 1.88)'));
    expect(first.remark, 'NSL1 210->215');
    expect(first.cellNotes, ['Tốc độ: MAY 0,3 1000']);

    final groups = {
      for (final g in sheet.groupsOf(first))
        g.group: {for (final (name, values) in g.rows)
            name: values.join('  ·  ')},
    };
    expect(groups, {
      'NSL': {'NSL1': '230%  ·  0.4 cm', 'NSL2': '16%  ·  1 cm'},
      'T': {'T1': '9.5%  ·  3.2 cm'},
      'VEG': {'VEG': 'mở'},
      'CV': {'Chiều dài': '50', '+': '16%'},
    });

    expect(sheet.items[1].cellNotes, ['Ngày: 13/11/2026']);
    expect(sheet.items[2].code, 'G54 SFA0 16 (thiếu mã hàng)');
  });

  test('xếp thông số đúng như màn hình máy USTER', () {
    // Ảnh máy 4: D83CC9.5SB / VP01A-380-TS, Clearing limits > Overview > Page 1.
    ClearerColumn col(String g, String n, [String u = '']) =>
        ClearerColumn(group: g, name: n, unit: u);
    final columns = <ClearerColumn>[];
    final values = <int, String>{};
    void add(String group, String name, List<String> cells) {
      for (final c in cells) {
        values[columns.length] = c;
        columns.add(col(group, name));
      }
    }

    const nsl = [165, 185, 140, 95, 75, 50, 32, 20];
    const nslLength = ['0.4', '1', '2', '4', '8', '16', '32', '120'];
    for (var i = 0; i < 8; i++) {
      add('NSL', 'NSL${i + 1}', ['${nsl[i]}%', '${nslLength[i]} cm']);
    }
    add('T', 'T1', ['42%', '3.2 cm']);
    add('T', 'T2', ['32%', '12 cm']);
    add('T', 'T3', ['25%', '32 cm']);
    add('T', 'T4', ['17%', '120']); // Excel quên ghi đơn vị
    add('PF - lỗi chu kỳ', 'Độ nhạy', ['33%']);
    add('PF - lỗi chu kỳ', 'Số chu kỳ', ['20']);
    add('C', 'CP', ['8%', '6 m']);
    add('C', 'CM', ['8%', '6 m']);
    add('CC', 'CCP1', ['21%', '2 m']);
    add('CC', 'CCP2', ['10%', '12 m']);
    add('CC', 'CCM1', ['20%', '2 m']);
    add('CC', 'CCM2', ['11%', '12 m']);
    add('Mối nối (J)', 'JP', ['5%']);
    add('Mối nối (J)', 'JM', ['10%']);
    add('VEG', 'VEG', ['trung bình']);
    add('CV', '+', ['16%']);

    final panels = MachinePanels.of(
      ClearerSheet(
        name: 'x',
        sourceFile: 'x',
        importedAt: DateTime(2026),
        columns: columns,
        items: const [],
      ),
      ClearerTech(row: 1, code: 'x', values: values),
    );
    expect(
      [
        for (final p in panels.overview)
          [p.title, for (final r in p.rows) '${r.label} ${r.text}'],
      ],
      [
        [
          'Điểm dày NSL',
          'NSL1 165%  0.4cm',
          'NSL2 185%  1.0cm',
          'NSL3 140%  2.0cm',
          'NSL4 95%  4.0cm',
          'NSL5 75%  8.0cm',
          'NSL6 50%  16.0cm',
          'NSL7 32%  32.0cm',
          'NSL8 20%  120.0cm',
        ],
        [
          'T - Điểm mỏng',
          'T1 -42%  3.2cm',
          'T2 -32%  12.0cm',
          'T3 -25%  32.0cm',
          'T4 -17%  120.0cm',
          'T5 0%  0.0cm',
        ],
        ['PF/CY', 'PF Độ nhạy 33%', 'PF Số lỗi của chu kỳ 20'],
        [
          'C/CC',
          'Cp +8.0%  6.0m',
          'Cm -8.0%',
          'CCp +21.0%  +10.0%',
          'CCm -20.0%  -11.0%',
          'CC dài 2.0m  12.0m',
        ],
        ['Mối nối Jp', 'Điều chỉnh Jp theo NSL đóng 5%'],
        ['Xơ ngoại lai FD', 'FD1 0.0%  0.0cm'],
        ['VEG', 'Phương thức trung bình'],
        ['PP', 'PP1 0.0%  0.0cm'],
      ],
    );
    expect(panels.others.map((p) => p.title), ['Mối nối Jm', 'CV']);
  });

  test('file không phải bảng công nghệ thì trả về rỗng', () {
    final other = _workbook({
      'tốc độ': _rowXml(1, {'A': 'Máy', 'B': 'Mã hàng', 'C': 'Tốc độ'}) +
          _rowXml(2, {'A': 1, 'B': 'X', 'C': 1300}),
    });
    expect(ClearerTechParser.parse(other, sourceFile: 'x'), isEmpty);
  });

  group('lưu trữ', () {
    late Directory dir;
    void useDir(Directory? d) {
      ClearerTechStorage.instance.setBaseDirForTest(d);
      TechnologyStorage.instance.setBaseDirForTest(d);
      NoteStorage.instance.setBaseDirForTest(d);
      SpeedStorage.instance.setBaseDirForTest(d);
      AiChatStorage.instance.setBaseDirForTest(d);
      CalculationHistoryStorage.instance.setBaseDirForTest(d);
    }

    setUp(() {
      dir = Directory.systemTemp.createTempSync('yidoan_clearer_');
      useDir(dir);
    });
    tearDown(() {
      useDir(null);
      dir.deleteSync(recursive: true);
    });

    ClearerSheet named(String name, String code, DateTime at) => ClearerSheet(
          name: name,
          sourceFile: 'x',
          importedAt: at,
          columns: const [ClearerColumn(group: 'NSL', name: 'NSL1')],
          items: [ClearerTech(row: 1, code: code, values: const {0: '230%'})],
        );
    Future<Map<String, String>> saved() async => {
          for (final s in (await ClearerTechStorage.instance.load()).sheets)
            s.name: s.items.single.code,
        };

    test('lưu, mở lại app vẫn còn; nhập lại chỉ thay bảng cùng tên', () async {
      final old = DateTime(2026);
      await ClearerTechStorage.instance.save(
        ClearerLibrary([named('A', 'a1', old), named('B', 'b1', old)]),
      );
      useDir(dir);
      final loaded = await ClearerTechStorage.instance.load();
      expect(loaded.sheets.first.items.single.values, {0: '230%'});
      await ClearerTechStorage.instance
          .save(loaded.withSheets([named('A', 'a2', old)]));
      expect(await saved(), {'A': 'a2', 'B': 'b1'});
    });

    test('sao lưu và khôi phục kiểu gộp giữ bảng nhập sau cùng', () async {
      final backup = AppBackupService.instance;
      await ClearerTechStorage.instance.save(
        ClearerLibrary([
          named('A', 'cũ', DateTime(2026)),
          named('B', 'b', DateTime(2026)),
        ]),
      );
      final preview = backup.inspectZipBytes(await backup.exportZipBytes());
      expect(preview.excelTechCount, 2);
      await ClearerTechStorage.instance.save(
        ClearerLibrary([named('A', 'mới', DateTime(2026, 2))]),
      );
      await backup.restoreFromPreview(preview, replaceExisting: false);
      expect(await saved(), {'A': 'mới', 'B': 'b'});
      await backup.restoreFromPreview(preview, replaceExisting: true);
      expect(await saved(), {'A': 'cũ', 'B': 'b'});
    });
  });

  test('xếp mới nhất trước, giữ đủ dòng trùng mã', () {
    ClearerTech t(int row, int? month, [String code = 'A']) =>
        ClearerTech(row: row, code: '$code$row', month: month);
    final sheet = ClearerSheet(
      name: '2026 USTER PUSHU',
      sourceFile: 'x',
      importedAt: DateTime(2026),
      columns: const [],
      items: [
        for (var i = 0; i < 6; i++) t(i, 1),
        t(6, 12), // công nghệ năm trước nằm giữa các dòng tháng 1
        for (var i = 7; i < 13; i++) t(i, 1),
        t(13, 2),
        t(14, null), // quên ghi tháng
        for (var i = 15; i < 21; i++) t(i, 2),
        t(21, 1), // công nghệ cũ ghi thêm sau
      ],
    );
    expect(sheet.shortName, 'USTER PUSHU');
    expect(sheet.newestFirst.length, 22);
    expect(
      sheet.newestFirst.map((e) => e.row).toList(),
      [20, 19, 18, 17, 16, 15, 14, 13, 21, 12, 11, 10, 9, 8, 7, 6, 5, 4, 3, 2, 1, 0],
    );

    final same = sheets.single;
    final versions = same.versionsOf(same.items.first);
    expect(versions.map((e) => e.row), [6, 5]);
    expect(same.isOutdated(versions.first), isFalse);
    expect(same.isOutdated(versions.last), isTrue);
    expect(versions.first.dateNote, '13/11');
  });

  testWidgets('chia tab như Excel, mới trước cũ sau, giữ ghi chú Excel',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final other = ClearerSheet(
      name: '2026 USTER PUSHU',
      sourceFile: 'x',
      importedAt: DateTime(2026),
      columns: const [ClearerColumn(group: 'NSL', name: 'NSL1')],
      items: [
        ClearerTech(
          row: 9,
          code: 'D83CSR10-T',
          month: 12,
          speed: '999',
          values: const {0: '111%'},
        ),
        ClearerTech(row: 10, code: 'RIENG', month: 12, speed: '888'),
      ],
    );
    await tester.pumpWidget(
      MaterialApp(
        home: ClearerTechScreen(
          initialLibrary: ClearerLibrary([...sheets, other]),
        ),
      ),
    );

    // Tab đầu: đủ 3 dòng, dòng trùng mã vẫn hiện, bản tháng 9 trên bản tháng 7
    expect(find.text('3 công nghệ'), findsOneWidget);
    expect(find.text('D83CSR10-T'), findsNWidgets(2));
    expect(find.textContaining('Bản cũ'), findsOneWidget);
    expect(find.text('999'), findsNothing);
    double top(String text) => tester.getTopLeft(find.text(text)).dy;
    expect(top('Tháng 9'), lessThan(top('Tháng 7')));
    expect(top('1400'), lessThan(top('1350')));

    // Mã chỉ có ở tab khác thì chỉ đường sang, không trộn vào
    final search = find.byKey(const ValueKey('tech_search_field'));
    await tester.enterText(search, 'rieng');
    await tester.pump();
    expect(find.text('Không có trong USTER XƯỞNG 2'), findsOneWidget);
    await tester.tap(find.text('Mở USTER PUSHU (1)'));
    await tester.pumpAndSettle();
    expect(find.text('888'), findsOneWidget);
    expect(find.text('999'), findsNothing);

    await tester.enterText(search, 'csr10t');
    await tester.pump();
    expect(find.text('999'), findsOneWidget);
    // Ô mỗi tab ghi số kết quả khi đang tìm
    final firstTab = find.byKey(const ValueKey('tech_sheet_0'));
    expect(
      find.descendant(of: firstTab, matching: find.text('2')),
      findsOneWidget,
    );
    await tester.tap(firstTab);
    await tester.pumpAndSettle();
    expect(find.text('2 công nghệ'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('tech_filter_month')));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, 'Tháng 7'));
    await tester.pumpAndSettle();
    expect(find.text('1 công nghệ'), findsOneWidget);

    // Ghi chú trong Excel hiện ngay ở danh sách và đủ trong trang chi tiết
    expect(find.textContaining('Ghi chú: NSL1 210->215'), findsOneWidget);
    await tester.tap(find.text('D83CSR10-T'));
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('tech_excel_notes')),
        matching: find.textContaining('NSL1 210->215'),
      ),
      findsOneWidget,
    );
    expect(find.text('Bản cũ'), findsOneWidget);
    expect(find.text('230%'), findsOneWidget);
    expect(find.text('0.4cm'), findsOneWidget);
    expect(find.textContaining('MAY 0,3 1000'), findsOneWidget);

    // Đổi sang bản mới nhất, không kèm số của bản trước
    await tester.tap(find.byKey(const ValueKey('tech_version_line')));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('(mới nhất)'));
    await tester.pumpAndSettle();
    expect(find.text('Mới nhất'), findsOneWidget);
    expect(find.text('200%'), findsOneWidget);
    expect(find.textContaining('trước'), findsNothing);

    // Trang này chỉ để xem, việc so với máy nằm ở Kiểm máy
    expect(find.text('So với máy'), findsNothing);
    expect(find.text('So bằng ảnh'), findsNothing);
    await tester.tap(find.text('NSL1').first, warnIfMissed: false);
    await tester.pump();
    expect(find.byIcon(Icons.check_rounded), findsNothing);
    expect(tester.takeException(), isNull);
  });

  test('sang năm mới thì tháng 1 đứng trên tháng 12', () {
    ClearerSheet sheetOf(List<int> months) => ClearerSheet(
          name: '2026 USTER PUSHU',
          sourceFile: 'x',
          importedAt: DateTime(2027),
          columns: const [],
          items: [
            for (final (i, m) in months.indexed)
              ClearerTech(row: i + 1, code: 'M', month: m),
          ],
        );
    List<int> rows(List<int> months) =>
        [for (final t in sheetOf(months).newestFirst) t.row];

    expect(rows([10, 11, 12, 12, 1]), [5, 4, 3, 2, 1]);
    expect(rows([1, 2, 11, 12, 12, 12, 1, 1, 2]), [9, 8, 7, 6, 5, 4, 3, 2, 1]);
    // Một dòng tháng 12 năm trước lẫn ở đầu bảng không tạo ra năm mới
    expect(rows([1, 12, 2, 2, 2, 3]).first, 6);
    expect(sheetOf([11, 12, 12, 1]).newestFirst.first.month, 1);
  });

  testWidgets('file ít dòng hơn bảng đang lưu thì hỏi trước khi thay',
      (tester) async {
    final saved = ClearerSheet(
      name: sheets.single.name,
      sourceFile: 'x',
      importedAt: DateTime(2026),
      columns: const [],
      items: [
        for (var i = 0; i < 4; i++)
          ClearerTech(row: i + 1, code: 'CU$i', month: 5),
      ],
    );
    await tester.pumpWidget(
      MaterialApp(
        home: ClearerTechScreen(
          initialLibrary: ClearerLibrary([saved]),
          onPickOverride: () async => (name: 'cu.xlsx', bytes: _file),
        ),
      ),
    );
    await tester.tap(find.byKey(const ValueKey('tech_import_button')));
    await tester.pumpAndSettle();
    expect(find.textContaining('đang có 4, file này có 3'), findsOneWidget);
    await tester.tap(find.text('Giữ bản đang có'));
    await tester.pumpAndSettle();
    expect(find.text('4 công nghệ'), findsOneWidget);
  });

  testWidgets('xóa tất cả bảng có hỏi lại, bấm Hủy thì giữ nguyên',
      (tester) async {
    final dir = Directory.systemTemp.createTempSync('det_delete_all_');
    ClearerTechStorage.instance.setBaseDirForTest(dir);
    addTearDown(() {
      ClearerTechStorage.instance.setBaseDirForTest(null);
      dir.deleteSync(recursive: true);
    });
    final other = ClearerSheet(
      name: '2026 USTER PUSHU',
      sourceFile: 'x',
      importedAt: DateTime(2026),
      columns: const [],
      items: [ClearerTech(row: 1, code: 'M', month: 1)],
    );
    await tester.pumpWidget(
      MaterialApp(
        home: ClearerTechScreen(
          initialLibrary: ClearerLibrary([...sheets, other]),
        ),
      ),
    );

    Future<void> openDialog() async {
      await tester.tap(find.byTooltip('Xóa bảng'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Xóa tất cả bảng'));
      await tester.pumpAndSettle();
      expect(find.textContaining('cả 2 bảng, 4 công nghệ'), findsOneWidget);
    }

    await openDialog();
    await tester.tap(find.text('Hủy'));
    await tester.pumpAndSettle();
    expect(find.text('3 công nghệ'), findsOneWidget);

    await openDialog();
    await tester.tap(find.widgetWithText(FilledButton, 'Xóa tất cả'));
    // Ghi file thật nên xen kẽ thời gian thật và khung hình.
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 50));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
    }
    await tester.pumpAndSettle();
    expect(find.text('Chưa có công nghệ nào'), findsOneWidget);
    final saved = await tester.runAsync(() {
      ClearerTechStorage.instance.setBaseDirForTest(dir);
      return ClearerTechStorage.instance.load();
    });
    expect(saved!.sheets, isEmpty);
  });
}
