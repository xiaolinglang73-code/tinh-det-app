import 'dart:typed_data';
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:excel/excel.dart' hide Border;
import 'package:det_app/models/ai_chat_message.dart';
import 'package:det_app/models/speed_entry.dart';
import 'package:det_app/models/technology_item.dart';
import 'package:det_app/screens/ai_chat_screen.dart';
import 'package:det_app/screens/home_screen.dart';
import 'package:det_app/screens/note_form_screen.dart';
import 'package:det_app/screens/speed_table_screen.dart';
import 'package:det_app/services/ai_chat_storage.dart';
import 'package:det_app/services/ai_settings_storage.dart';
import 'package:det_app/services/app_backup_service.dart';
import 'package:det_app/services/calculation_history_storage.dart';
import 'package:det_app/services/clearer_tech_storage.dart';
import 'package:det_app/services/gemini_vision_service.dart';
import 'package:det_app/services/note_storage.dart';
import 'package:det_app/services/speed_storage.dart';
import 'package:det_app/services/technology_storage.dart';
import 'package:det_app/theme/app_theme.dart';
import 'package:det_app/widgets/keyboard_done_bar.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

AiChatMessage _msg(
  String text, {
  bool user = false,
  DateTime? at,
  bool withPhoto = false,
}) {
  return AiChatMessage(
    id: text,
    isUser: user,
    text: text,
    timestamp: at ?? DateTime.now(),
    attachments: [
      if (withPhoto)
        const AiChatAttachment(
          filePath: 'x.jpg',
          fileName: 'x.jpg',
          label: 'Đơn',
          role: AiAttachmentRole.orderSheet,
        ),
    ],
  );
}

AiChatSession _session(
  String id,
  List<AiChatMessage> messages, {
  String? technologyId,
  DateTime? updatedAt,
}) {
  final meta = AiChatSession.inferMetadata(messages: messages);
  return AiChatSession(
    id: id,
    title: id,
    technologyId: technologyId,
    machineLabel: meta.machineLabel,
    verdict: meta.verdict,
    createdAt: DateTime.now(),
    updatedAt: updatedAt ?? DateTime.now(),
    messages: messages,
  );
}

({int statusCode, String body}) _reply(String text) => (
      statusCode: 200,
      body: jsonEncode({
        'candidates': [
          {
            'content': {
              'parts': [
                {'text': text},
              ],
            },
          },
        ],
      }),
    );

const _input = ValueKey('ai_input_field');
const _send = ValueKey('ai_send_button');
const _history = ValueKey('ai_history_button');
const _resend = ValueKey('ai_resend_button');

void main() {
  group('Nhận diện máy và chốt ca', () {
    String? machineOf(String aiText) => AiChatSession.inferMetadata(
          messages: [
            _msg(
              'Công nghệ chuẩn đi kèm: "JC50 máy 2"\nHãy kiểm tra đúng số máy',
              user: true,
            ),
            _msg('KẾT LUẬN NHANH: KHỚP\n$aiText'),
          ],
          technologyName: 'JC50 máy 2',
        ).machineLabel;

    const cases = <String, String?>{
      '**SỐ MÁY**: 5': 'Máy 5',
      '- **SỐ MÁY & ĐỘ RÕ DỮ LIỆU**: Đơn máy 5, Trên máy 5': 'Máy 5',
      '- Số máy đọc được ở Đơn: 5 / Trên: 5 / Dưới: 5': 'Máy 5',
      'Số máy: 05': 'Máy 5',
      'Số máy: 12a': 'Máy 12A',
      '**Máy số 5**': 'Máy 5',
      'Số máy: không đọc được, chỉ có 2 màn hình': null,
      'Số máy: chưa thấy. Dải 1-24: Khớp': null,
      'Máy Loepfe, đọc được 12 cọc': null,
    };
    cases.forEach((text, expected) {
      test(text, () => expect(machineOf(text), expected));
    });

    test('một cuộc kiểm nhiều máy thì đếm từng máy', () {
      final now = DateTime.now();
      final session = _session('a', [
        _msg('ảnh 1', user: true, withPhoto: true, at: now),
        _msg('KẾT LUẬN NHANH: CÓ SAI LỆCH\nSố máy: 5', at: now),
        _msg('ảnh 2', user: true, withPhoto: true, at: now),
        _msg('KẾT LUẬN NHANH: KHỚP\nSố máy: 7', at: now),
      ]);
      final summary = ShiftSummary.of([session], now);
      expect((summary.matched, summary.mismatch), (1, 1));

      // Kiểm lại máy 5 đã khớp ở cuộc khác
      final later = now.add(const Duration(milliseconds: 1));
      final fixed = _session('b', [
        _msg('KẾT LUẬN NHANH: KHỚP\nSố máy: 5', at: later),
      ]);
      final after = ShiftSummary.of([session, fixed], now);
      expect((after.matched, after.mismatch), (2, 0));
    });

    test('ảnh mới không đọc được số máy thì không tính cho máy trước', () {
      final now = DateTime.now();
      final summary = ShiftSummary.of([
        _session('a', [
          _msg('KẾT LUẬN NHANH: CÓ SAI LỆCH\nSố máy: 5', at: now),
          _msg('ảnh khác', user: true, withPhoto: true, at: now),
          _msg('KẾT LUẬN NHANH: KHỚP', at: now),
        ]),
      ], now);
      expect((summary.matched, summary.mismatch), (1, 1));
    });
  });

  group('Gộp dữ liệu', () {
    late Directory dir;
    void useDir(Directory? d) {
      TechnologyStorage.instance.setBaseDirForTest(d);
      NoteStorage.instance.setBaseDirForTest(d);
      ClearerTechStorage.instance.setBaseDirForTest(d);
      SpeedStorage.instance.setBaseDirForTest(d);
      AiChatStorage.instance.setBaseDirForTest(d);
      CalculationHistoryStorage.instance.setBaseDirForTest(d);
    }

    setUp(() {
      dir = Directory.systemTemp.createTempSync('yidoan_regression_');
      useDir(dir);
    });
    tearDown(() {
      useDir(null);
      dir.deleteSync(recursive: true);
    });

    test('khôi phục kiểu gộp giữ bản sửa sau cùng', () async {
      Future<void> save(String title, {bool existing = false}) async {
        final notes = await NoteStorage.instance.loadAll();
        await NoteStorage.instance.saveNote(
          existing: existing ? notes.single : null,
          title: title,
          content: '',
          colorIndex: 0,
          isPinned: false,
        );
      }

      await save('cũ');
      final backup = AppBackupService.instance;
      final preview =
          backup.inspectZipBytes(await backup.exportZipBytes());
      await save('mới sửa', existing: true);
      await backup.restoreFromPreview(preview, replaceExisting: false);
      expect(
        (await NoteStorage.instance.loadAll()).map((e) => e.title),
        ['mới sửa'],
      );

      // Ghi chú đã xóa thì vẫn lấy lại được từ bản sao lưu
      await NoteStorage.instance
          .deleteNote((await NoteStorage.instance.loadAll()).single);
      await backup.restoreFromPreview(preview, replaceExisting: false);
      expect(
        (await NoteStorage.instance.loadAll()).map((e) => e.title),
        ['cũ'],
      );
    });

    test('nhập lại Excel giữ dòng đã sửa tay', () {
      SpeedEntry row(String code, String speed) => SpeedEntry(
            id: 'S_1_${code}_5',
            sheetName: 'S',
            rowOrder: 2,
            machine: '5',
            productCode: code,
            speed: speed,
            updatedAt: DateTime(2026),
          );
      final first =
          SpeedEntry.withImportIds([row('A', '1300'), row('B', '1300')]);
      final edited = SpeedEntry.fromJson(
        first.first.copyWith(speed: '1390', isEdited: true).toJson(),
      );
      final merged = SpeedEntry.merge(
        [edited, first.last],
        [row('A', '1310'), row('B', '1310')],
      );
      expect(merged.map((e) => e.speed), ['1390', '1310']);
    });

    test('cuộc kiểm bị loại vì quá giới hạn thì ảnh cũng được dọn', () async {
      final images = await AiChatStorage.instance.getImagesDir();
      AiChatSession withImage(int i) {
        File('${images.path}/p$i.jpg').writeAsStringSync('x');
        return _session(
          's$i',
          [
            AiChatMessage(
              id: '$i',
              isUser: true,
              text: 'x',
              timestamp: DateTime(2026),
              attachments: [
                AiChatAttachment(
                  filePath: '${images.path}/p$i.jpg',
                  fileName: 'p$i.jpg',
                  label: '',
                  role: AiAttachmentRole.orderSheet,
                ),
              ],
            ),
          ],
          updatedAt: DateTime(2026).add(Duration(minutes: i)),
        );
      }

      for (var i = 0; i <= AiChatStorage.maxSessions; i++) {
        await AiChatStorage.instance.saveSession(withImage(i));
      }
      expect(File('${images.path}/p0.jpg').existsSync(), isFalse);
      expect(File('${images.path}/p1.jpg').existsSync(), isTrue);
    });
  });

  group('Màn Kiểm máy', () {
    final tech = TechnologyItem(
      id: 't1',
      name: 'MẪU A',
      note: '',
      imageFileNames: const ['1.jpg', '2.jpg', '3.jpg', '4.jpg', '5.jpg'],
      createdAt: DateTime(2026),
      updatedAt: DateTime(2026),
    );

    setUp(() {
      AiSettingsStorage.instance.setMemoryStoreForTest(
        enabled: true,
        initial: const AiSettings(apiKey: 'test'),
      );
      GeminiVisionService.instance.onReadFileBytesOverride = (_) async => null;
    });
    tearDown(() {
      AiSettingsStorage.instance.setMemoryStoreForTest(enabled: false);
      AiChatStorage.instance.setMemoryStoreForTest(enabled: false);
      GeminiVisionService.instance.onPostOverride = null;
      GeminiVisionService.instance.onReadFileBytesOverride = null;
    });

    Future<void> open(
      WidgetTester tester, {
      List<AiChatSession> sessions = const [],
      Size size = const Size(390, 844),
      double textScale = 1,
      TechnologyItem? technology,
      List<String>? setupPaths,
    }) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      tester.view.padding = const FakeViewPadding(top: 47, bottom: 34);
      tester.platformDispatcher.textScaleFactorTestValue = textScale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      AiChatStorage.instance
          .setMemoryStoreForTest(enabled: true, initial: sessions);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme(),
          builder: (_, child) => KeyboardDoneBar(child: child!),
          home: AiChatScreen(
            initialAvailableTechnologies: [tech],
            initialTechnology: technology,
            initialTechImagesDir: Directory.systemTemp,
            initialPendingSetupPaths: setupPaths,
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
    }

    Future<void> settle(WidgetTester tester) async {
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
    }

    testWidgets('đổi cuộc trong lúc chờ thì câu trả lời vẫn về đúng cuộc',
        (tester) async {
      final gate = Completer<void>();
      GeminiVisionService.instance.onPostOverride = (_, __, ___) async {
        await gate.future;
        return _reply('KẾT LUẬN NHANH: CÓ SAI LỆCH\nSố máy: 5');
      };
      await open(
        tester,
        sessions: [
          _session('A', [_msg('phiên A', user: true)]),
          _session(
            'B',
            [_msg('phiên B', user: true), _msg('KẾT LUẬN NHANH: KHỚP')],
            updatedAt: DateTime.now().subtract(const Duration(minutes: 5)),
          ),
        ],
      );
      await tester.enterText(find.byKey(_input), 'kiểm máy 5');
      await tester.tap(find.byKey(_send));
      await settle(tester);
      await tester.tap(find.byKey(_history));
      await settle(tester);
      await tester.tap(find.text('B').first);
      await settle(tester);
      gate.complete();
      await tester.pumpAndSettle();

      expect(find.text('Có sai lệch'), findsNothing);
      final saved = {
        for (final s in await AiChatStorage.instance.loadAllSessions())
          s.id: s,
      };
      expect(saved['B']!.verdict, AiSessionVerdict.matched);
      expect(saved['B']!.messages.length, 2);
      expect(saved['A']!.verdict, AiSessionVerdict.mismatch);
      expect(saved['A']!.machineLabel, 'Máy 5');
    });

    testWidgets('thoát màn hình khi đang chờ vẫn lưu được câu trả lời',
        (tester) async {
      final gate = Completer<void>();
      GeminiVisionService.instance.onPostOverride = (_, __, ___) async {
        await gate.future;
        return _reply('KẾT LUẬN NHANH: KHỚP');
      };
      await open(tester);
      await tester.enterText(find.byKey(_input), 'hỏi');
      await tester.tap(find.byKey(_send));
      await settle(tester);
      await tester.pumpWidget(const SizedBox());
      gate.complete();
      await tester.pump(const Duration(seconds: 1));
      final saved = await AiChatStorage.instance.loadAllSessions();
      expect(saved.single.verdict, AiSessionVerdict.matched);
    });

    testWidgets('bấm gửi hai lần liền chỉ gửi một lần', (tester) async {
      var count = 0;
      GeminiVisionService.instance.onPostOverride = (_, __, ___) async {
        count++;
        return _reply('ok');
      };
      await open(tester);
      await tester.enterText(find.byKey(_input), 'hỏi');
      final button = tester.widget<GestureDetector>(find.byKey(_send));
      button.onTap!();
      button.onTap!();
      await tester.pumpAndSettle();
      expect(count, 1);
    });

    testWidgets('lỗi mạng có nút Gửi lại và gửi lại được', (tester) async {
      var online = false;
      GeminiVisionService.instance.onPostOverride = (_, __, ___) async {
        if (!online) throw const SocketException('offline');
        return _reply('KẾT LUẬN NHANH: KHỚP');
      };
      await open(tester);
      expect(find.byKey(_resend), findsNothing);
      await tester.enterText(find.byKey(_input), 'hỏi');
      await tester.tap(find.byKey(_send));
      await tester.pumpAndSettle();
      expect(find.textContaining('Không có kết nối Internet'), findsOneWidget);

      online = true;
      await tester.tap(find.byKey(_resend));
      await tester.pumpAndSettle();
      expect(find.text('Khớp'), findsOneWidget);
      expect(find.textContaining('Không có kết nối Internet'), findsNothing);
      expect(find.byKey(_resend), findsNothing);
      final saved = await AiChatStorage.instance.loadAllSessions();
      expect(saved.single.messages.length, 2);
    });

    testWidgets('mở cuộc không có mẫu chuẩn thì bỏ mẫu của cuộc trước',
        (tester) async {
      await open(
        tester,
        sessions: [
          _session('A', [_msg('phiên A', user: true)], technologyId: 't1'),
          _session(
            'B',
            [_msg('phiên B', user: true)],
            updatedAt: DateTime.now().subtract(const Duration(minutes: 5)),
          ),
        ],
      );
      expect(find.text('Mẫu chuẩn: MẪU A'), findsOneWidget);
      await tester.tap(find.byKey(_history));
      await tester.pumpAndSettle();
      await tester.tap(find.text('B').first);
      await tester.pumpAndSettle();
      expect(find.text('Mẫu chuẩn: MẪU A'), findsNothing);
    });

    for (final (name, size, keyboard) in const [
      ('iPhone SE', Size(375, 667), 260.0),
      ('iPhone mini', Size(375, 812), 336.0),
      ('iPhone 13', Size(390, 844), 336.0),
      ('iPhone Pro Max', Size(430, 932), 346.0),
      ('xoay ngang', Size(844, 390), 0.0),
      ('xoay ngang có bàn phím', Size(844, 390), 200.0),
    ]) {
      testWidgets('ô nhập luôn thấy được trên $name', (tester) async {
        await open(
          tester,
          size: size,
          technology: tech,
          setupPaths: const ['don.jpg', 'may.jpg'],
        );
        // Như máy thật: xoay ngang thì tai thỏ nằm hai bên, bàn phím mở thì
        // không còn khoảng trống cho thanh Home.
        final isLandscape = size.width > size.height;
        tester.view.padding = FakeViewPadding(
          left: isLandscape ? 47 : 0,
          right: isLandscape ? 47 : 0,
          top: isLandscape ? 0 : 47,
          bottom: keyboard > 0 ? 0 : 34,
        );
        tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
        await tester.pump();
        final bar = keyboard > 0 ? KeyboardDoneBar.height : 0;
        expect(
          tester.getRect(find.byKey(_input)).bottom,
          lessThanOrEqualTo(size.height - keyboard - bar),
        );
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('chữ hệ thống cỡ lớn không làm tràn màn hình', (tester) async {
      await open(tester, textScale: 2, setupPaths: const ['don.jpg']);
      expect(tester.takeException(), isNull);
    });

    testWidgets('bấm Có lệch ở Trang chủ mở đúng danh sách máy lệch',
        (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      AiChatStorage.instance.setMemoryStoreForTest(
        enabled: true,
        initial: [
          _session('cuộc lệch', [
            _msg('KẾT LUẬN NHANH: CÓ SAI LỆCH\nSố máy: 5'),
          ]),
          _session('cuộc khớp', [_msg('KẾT LUẬN NHANH: KHỚP\nSố máy: 7')]),
        ],
      );
      final dir = Directory.systemTemp.createTempSync('yidoan_home_');
      void useDir(Directory? d) {
        TechnologyStorage.instance.setBaseDirForTest(d);
        NoteStorage.instance.setBaseDirForTest(d);
        ClearerTechStorage.instance.setBaseDirForTest(d);
        SpeedStorage.instance.setBaseDirForTest(d);
        CalculationHistoryStorage.instance.setBaseDirForTest(d);
      }

      useDir(dir);
      addTearDown(() {
        useDir(null);
        dir.deleteSync(recursive: true);
      });
      await tester.pumpWidget(const MaterialApp(home: HomeScreen()));
      // Các mục còn lại đọc file thật nên cần nhường cho vòng lặp thật chạy.
      Future<void> settleWithFiles() async {
        for (var i = 0; i < 12; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 15)),
          );
          await tester.pump(const Duration(milliseconds: 60));
        }
      }

      await settleWithFiles();
      expect(find.textContaining('1 máy lệch cần chỉnh'), findsOneWidget);

      await tester.tap(find.text('Có lệch'));
      await settleWithFiles();
      expect(find.textContaining('Chốt ca hôm nay'), findsOneWidget);
      expect(find.text('cuộc lệch'), findsOneWidget);
      expect(find.text('cuộc khớp'), findsNothing);
    });
  });

  group('Bảng tốc độ', () {
    SpeedDataset dataset() => SpeedDataset(
          entries: [
            for (var i = 0; i < 30; i++)
              SpeedEntry(
                id: '$i',
                sheetName: 's',
                machine: '$i',
                fiberType: 'C',
                yarnCount: '10',
                month: '1',
                day: '1',
                productCode: 'MA$i',
                speed: i == 29 ? '1300-1350' : '1300',
                updatedAt: DateTime(2026),
              ),
          ],
        );

    for (final (name, size, keyboard, minHeight) in const [
      ('iPhone SE', Size(375, 667), 260.0, 170.0),
      ('iPhone mini', Size(375, 812), 336.0, 200.0),
      ('iPhone 13', Size(390, 844), 336.0, 230.0),
    ]) {
      testWidgets('đang gõ tìm vẫn thấy kết quả trên $name', (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        tester.view.padding = const FakeViewPadding(top: 47, bottom: 34);
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme(),
            builder: (_, child) => KeyboardDoneBar(child: child!),
            home: SpeedTableScreen(initialDataset: dataset()),
          ),
        );
        final field = find.byKey(const ValueKey('speed_search_field'));
        await tester.tap(field);
        tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
        await tester.pump();
        await tester.enterText(field, 'ma');
        await tester.pump(const Duration(milliseconds: 400));
        expect(tester.widget<TextField>(field).focusNode!.hasFocus, isTrue);
        expect(
          tester.getSize(find.byType(ListView)).height,
          greaterThan(minHeight),
        );
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('xoay ngang không tràn, bộ lọc cuộn cùng danh sách',
        (tester) async {
      tester.view.physicalSize = const Size(844, 390);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme(),
          home: SpeedTableScreen(initialDataset: dataset()),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(
        find.descendant(
          of: find.byType(ListView),
          matching: find.byKey(const ValueKey('speed_filter_machine')),
        ),
        findsOneWidget,
      );
    });

    testWidgets('sửa một dòng Excel thì được đánh dấu đã sửa tay',
        (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final data = dataset();
      SpeedStorage.instance.setMemoryStoreForTest(enabled: true, initial: data);
      addTearDown(
        () => SpeedStorage.instance.setMemoryStoreForTest(enabled: false),
      );
      await tester.pumpWidget(
        MaterialApp(home: SpeedTableScreen(initialDataset: data)),
      );
      await tester.enterText(
        find.byKey(const ValueKey('speed_search_field')),
        'ma17',
      );
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.text('MA17'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Sửa'));
      await tester.tap(find.text('Sửa'));
      await tester.pumpAndSettle();
      await tester.enterText(find.widgetWithText(TextFormField, '1300'), '1390');
      await tester.ensureVisible(find.text('Lưu dòng'));
      await tester.tap(find.text('Lưu dòng'));
      await tester.pumpAndSettle();
      final saved = (await SpeedStorage.instance.loadDataset())
          .entries
          .singleWhere((e) => e.id == '17');
      expect((saved.speed, saved.isEdited), ('1390', true));
      expect(find.textContaining('đã sửa tay'), findsOneWidget);
    });
  });

  testWidgets('ghi chú đang nhập dở thì hỏi trước khi thoát', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const NoteFormScreen()),
            ),
            child: const Text('mở'),
          ),
        ),
      ),
    );
    Future<void> openForm() async {
      await tester.tap(find.text('mở'));
      await tester.pumpAndSettle();
    }

    // Chưa nhập gì thì thoát thẳng
    await openForm();
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('mở'), findsOneWidget);

    await openForm();
    await tester.enterText(find.byType(TextFormField).first, 'bàn giao');
    await tester.pump();
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Thoát mà chưa lưu?'), findsOneWidget);
    await tester.tap(find.text('Sửa tiếp'));
    await tester.pumpAndSettle();
    expect(find.text('bàn giao'), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bỏ thay đổi'));
    await tester.pumpAndSettle();
    expect(find.text('mở'), findsOneWidget);
  });

  testWidgets('chọn nhầm file công nghệ ở tab Tốc độ thì không nhập',
      (tester) async {
    final excel = Excel.createExcel();
    final sheet = excel['2026 USTER PUSHU'];
    for (final (row, cells) in [
      ['品种', 'NSL', '张力', '速度'],
      for (var i = 0; i < 5; i++) ['D83CSR1$i-T', '2.3', '18', '135$i'],
    ].indexed) {
      for (final (col, text) in cells.indexed) {
        sheet.updateCell(
          CellIndex.indexByColumnRow(columnIndex: col, rowIndex: row),
          TextCellValue(text),
        );
      }
    }
    final bytes = Uint8List.fromList(excel.encode()!);
    await tester.pumpWidget(
      MaterialApp(
        home: SpeedTableScreen(
          initialDataset: const SpeedDataset(),
          forceSyncParseForTest: true,
          onPickExcelOverride: () async => (fileName: 'cn.xlsx', bytes: bytes),
        ),
      ),
    );
    await tester.tap(find.text('Chọn file Excel (.xlsx)'));
    await tester.pumpAndSettle();
    expect(find.textContaining('nhập ở tab Công nghệ'), findsOneWidget);
    expect(find.text('Chọn bảng cần cập nhật'), findsNothing);
  });
}
