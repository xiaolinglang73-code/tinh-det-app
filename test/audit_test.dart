import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:det_app/models/ai_chat_message.dart';
import 'package:det_app/models/calculation_history.dart';
import 'package:det_app/models/speed_entry.dart';
import 'package:det_app/screens/ai_chat_screen.dart';
import 'package:det_app/screens/formula_screen.dart';
import 'package:det_app/screens/speed_table_screen.dart';
import 'package:det_app/services/ai_chat_storage.dart';
import 'package:det_app/services/ai_settings_storage.dart';
import 'package:det_app/services/app_backup_service.dart';
import 'package:det_app/services/calculation_history_storage.dart';
import 'package:det_app/services/clearer_tech_storage.dart';
import 'package:det_app/services/formula_calculator.dart';
import 'package:det_app/services/note_storage.dart';
import 'package:det_app/services/speed_storage.dart';
import 'package:det_app/services/technology_storage.dart';
import 'package:det_app/utils/vietnamese_search.dart';
import 'package:det_app/widgets/ai_response_view.dart';
import 'package:excel/excel.dart' hide Border;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

AiChatSession _session(String id, DateTime at, {int messages = 1}) =>
    AiChatSession(
      id: id,
      title: 'Cuộc $id',
      createdAt: at,
      updatedAt: at,
      messages: [
        for (var i = 0; i < messages; i++)
          AiChatMessage(
            id: '$id$i',
            isUser: i.isEven,
            text: 'tin $id $i',
            timestamp: at,
          ),
      ],
    );

final _calc = CalculationHistoryItem(
  formulaTitle: 'Hiệu số sợi',
  inputSummary: 'Chỉ số: 40',
  resultSummary: 'Hiệu số = 14.6',
  expression: '',
  timestamp: DateTime(2026, 12, 1),
);

void main() {
  test('tìm kiếm hiểu cả dấu tiếng Việt viết tách rời', () {
    expect(VietnameseSearch.normalize('ma\u0303 ha\u0300ng'), 'ma hang');
    expect(
      VietnameseSearch.normalize('to\u0302\u0301c đo\u0323\u0302'),
      'toc do',
    );
  });

  test('chênh lệch bằng 0 không hiện dấu âm', () {
    final r = FormulaCalculator.calculateWeightDeviationFromStandard(
      standardDryWeight: 1,
      rawSpindlesWeight: '6.38399',
    )!;
    expect(r.expression, isNot(contains('-0.00')));
    expect(r.expression, contains('= 0.00%'));
  });

  group('Lưu trên máy', () {
    late Directory dir;
    setUp(() {
      dir = Directory.systemTemp.createTempSync('det_audit_');
      AiChatStorage.instance.setBaseDirForTest(dir);
      CalculationHistoryStorage.instance.setBaseDirForTest(dir);
      ClearerTechStorage.instance.setBaseDirForTest(dir);
      NoteStorage.instance.setBaseDirForTest(dir);
      SpeedStorage.instance.setBaseDirForTest(dir);
      TechnologyStorage.instance.setBaseDirForTest(dir);
    });
    tearDown(() {
      AiChatStorage.instance.setBaseDirForTest(null);
      CalculationHistoryStorage.instance.setBaseDirForTest(null);
      ClearerTechStorage.instance.setBaseDirForTest(null);
      NoteStorage.instance.setBaseDirForTest(null);
      SpeedStorage.instance.setBaseDirForTest(null);
      TechnologyStorage.instance.setBaseDirForTest(null);
      dir.deleteSync(recursive: true);
    });

    test('ghim ghi chú không đổi thời điểm sửa', () async {
      final note = await NoteStorage.instance.saveNote(
        title: 'a',
        content: '',
        colorIndex: 0,
        isPinned: false,
      );
      await NoteStorage.instance.togglePin(note);
      final saved = (await NoteStorage.instance.loadAll()).single;
      expect(saved.isPinned, isTrue);
      expect(saved.updatedAt, note.updatedAt);
    });

    test('kiểm nhiều máy trong ngày thì không cuộc nào bị xóa', () async {
      final now = DateTime.now();
      const n = AiChatStorage.maxSessions + 15;
      await AiChatStorage.instance.replaceAllSessions([
        for (var i = 0; i < n; i++)
          _session('$i', now.subtract(Duration(minutes: i))),
        _session('cũ', now.subtract(const Duration(days: 30))),
      ]);
      final saved = await AiChatStorage.instance.loadAllSessions();
      expect(saved.length, n);
    });

    test('thay bằng bản sao lưu cũ không xóa mục mà bản đó chưa có', () async {
      await CalculationHistoryStorage.instance.saveAll([_calc]);
      await AiChatStorage.instance
          .replaceAllSessions([_session('A', DateTime.now())]);
      final archive = Archive();
      for (final name in ['technologies.json', 'notes.json']) {
        final bytes = utf8.encode('[]');
        archive.addFile(ArchiveFile(name, bytes.length, bytes));
      }
      final zip = Uint8List.fromList(ZipEncoder().encode(archive)!);
      await AppBackupService.instance.restoreFromPreview(
        AppBackupService.instance.inspectZipBytes(zip),
        replaceExisting: true,
      );
      expect(await AiChatStorage.instance.loadAllSessions(), hasLength(1));
      expect(await CalculationHistoryStorage.instance.loadAll(), hasLength(1));
    });

    testWidgets('quay lại tab Kiểm máy thấy tin vừa hỏi ở màn hình khác',
        (tester) async {
      final now = DateTime.now();
      AiSettingsStorage.instance.setMemoryStoreForTest(enabled: true);
      AiChatStorage.instance.setBaseDirForTest(null);
      AiChatStorage.instance.setMemoryStoreForTest(
        enabled: true,
        initial: [_session('A', now)],
      );
      addTearDown(() {
        AiSettingsStorage.instance.setMemoryStoreForTest(enabled: false);
        AiChatStorage.instance.setMemoryStoreForTest(enabled: false);
      });
      final key = GlobalKey<AiChatScreenState>();
      await tester.pumpWidget(
        MaterialApp(
          home: AiChatScreen(
            key: key,
            embedded: true,
            initialAvailableTechnologies: const [],
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.textContaining('tin A 0'), findsOneWidget);
      expect(find.byType(AiResponseView), findsNothing);

      await AiChatStorage.instance.saveSession(_session('A', now, messages: 2));
      await tester.runAsync(() => key.currentState!.reloadData());
      await tester.pump(const Duration(milliseconds: 300));
      expect(
        tester.widget<AiResponseView>(find.byType(AiResponseView)).text,
        'tin A 1',
      );

      // Xóa cuộc kiểm phải hỏi lại
      await tester.tap(find.byKey(const ValueKey('ai_history_button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Xóa cuộc trò chuyện này'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Hủy'));
      await tester.pumpAndSettle();
      expect(await AiChatStorage.instance.loadAllSessions(), hasLength(1));
      await tester.tap(find.byTooltip('Xóa cuộc trò chuyện này'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Xóa'));
      await tester.pumpAndSettle();
      expect(await AiChatStorage.instance.loadAllSessions(), isEmpty);
    });
  });

  testWidgets('xóa hết lịch sử tính phải hỏi lại', (tester) async {
    CalculationHistoryStorage.instance
        .setMemoryStoreForTest(enabled: true, initial: [_calc]);
    addTearDown(
      () => CalculationHistoryStorage.instance
          .setMemoryStoreForTest(enabled: false),
    );
    await tester.pumpWidget(const MaterialApp(home: FormulaScreen()));
    await tester.pumpAndSettle();
    final clear = find.text('Xóa hết');
    await tester.ensureVisible(clear);
    await tester.tap(clear);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hủy'));
    await tester.pumpAndSettle();
    expect(find.text('Hiệu số = 14.6'), findsOneWidget);
    await tester.tap(clear);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Xóa'));
    await tester.pumpAndSettle();
    expect(find.text('Hiệu số = 14.6'), findsNothing);
  });

  testWidgets('nhập Excel khi có dòng thêm tay: mặc định gộp, thay thì cảnh báo',
      (tester) async {
    final excel = Excel.createExcel();
    final sheet = excel['tốc độ'];
    for (final (row, cells) in [
      ['tháng', 'ngày', 'máy', 'mã hàng', 'tốc độ'],
      ['12', '5', '1', 'D86CSR10', '1300'],
    ].indexed) {
      for (final (col, text) in cells.indexed) {
        sheet.updateCell(
          CellIndex.indexByColumnRow(columnIndex: col, rowIndex: row),
          TextCellValue(text),
        );
      }
    }
    final bytes = Uint8List.fromList(excel.encode()!);
    SpeedStorage.instance.setMemoryStoreForTest(enabled: true);
    addTearDown(
      () => SpeedStorage.instance.setMemoryStoreForTest(enabled: false),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: SpeedTableScreen(
          forceSyncParseForTest: true,
          initialDataset: SpeedDataset(
            entries: [
              SpeedEntry(
                id: 'manual_1',
                sheetName: 'tốc độ',
                productCode: 'THEMTAY',
                speed: '999',
                updatedAt: DateTime(2026),
              ),
            ],
          ),
          onPickExcelOverride: () async => (fileName: 'a.xlsx', bytes: bytes),
        ),
      ),
    );
    await tester.tap(find.byIcon(Icons.more_horiz_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cập nhật file Excel'));
    await tester.pumpAndSettle();
    expect(find.textContaining('sẽ bị xóa'), findsNothing);
    await tester.tap(find.text('Thay thế bảng cũ'));
    await tester.pumpAndSettle();
    expect(find.textContaining('1 dòng bạn tự thêm'), findsOneWidget);
  });
}
