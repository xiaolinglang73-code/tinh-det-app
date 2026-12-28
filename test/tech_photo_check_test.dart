import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:det_app/models/ai_chat_message.dart';
import 'package:det_app/models/ai_tech_reference.dart';
import 'package:det_app/models/clearer_tech.dart';
import 'package:det_app/screens/ai_chat_screen.dart';
import 'package:det_app/services/ai_chat_storage.dart';
import 'package:det_app/services/ai_settings_storage.dart';
import 'package:det_app/services/clearer_tech_storage.dart';
import 'package:det_app/services/gemini_vision_service.dart';
import 'package:det_app/widgets/ai_response_view.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

ClearerSheet _sheet(String name, String code, String nsl1) => ClearerSheet(
      name: name,
      sourceFile: 'x',
      importedAt: DateTime(2026),
      columns: const [
        ClearerColumn(group: 'NSL', name: 'NSL1', unit: '%'),
        ClearerColumn(group: 'NSL', name: 'NSL1', unit: 'cm'),
        ClearerColumn(group: 'T', name: 'T1', unit: '%'),
      ],
      items: [
        ClearerTech(
          row: 9,
          code: code,
          month: 12,
          speed: '1350',
          remark: 'NSL1 160->165',
          values: {0: nsl1, 1: '0.4 cm', 2: '35%'},
        ),
      ],
    );

final _library = ClearerLibrary([
  _sheet('2026 USTER PUSHU', 'D83CSR10-T', '165%'),
  _sheet('2026年USTER自络工艺汇总二期', 'F66JC50-B', '180%'),
]);

void main() {
  test('bảng gửi AI có đủ thông số, không kèm mức trống', () {
    final sheet = _library.sheets.first;
    final ref = AiTechReference.fromExcel(sheet, sheet.items.single);
    expect(ref.name, 'D83CSR10-T');
    expect(ref.source, 'USTER PUSHU, tháng 12, dòng 9');
    expect(ref.table, contains('BẮT BUỘC SO (2 thông số)'));
    expect(ref.table, contains('- NSL1: 165%  0.4cm'));
    expect(ref.table, contains('- Tốc độ: 1350'));
    expect(ref.table, isNot(contains('NSL2')));
    expect(AiTechReference.fromJson(jsonDecode(jsonEncode(ref.toJson()))), ref);
  });

  test('dòng so từng thông số tách được, không lẫn với dải cọc', () {
    final row = SpindleRangeCheck.tryParse(
      '- **NSL1**: Chuẩn = 165% 0.4cm | Máy = 155% 0.4cm -> Lệch',
    )!;
    expect(
      (row.range, row.order, row.machine, row.isMatch, row.sourceLabel),
      ('NSL1', '165% 0.4cm', '155% 0.4cm', false, 'Chuẩn'),
    );
    final range = SpindleRangeCheck.tryParse(
      '- **1–24**: Đơn (`Sau đổi`) = A | Màn hình (Trên) = A -> Khớp',
    )!;
    expect((range.range, range.sourceLabel), ('1–24', 'Đơn'));
    expect(SpindleRangeCheck.tryParse('Khớp: NSL2, NSL3, T1'), isNull);
  });

  group('Kiểm máy bằng công nghệ Excel', () {
    late Directory dir;
    late List<Map<String, dynamic>> sent;

    setUp(() async {
      dir = Directory.systemTemp.createTempSync('det_photo_check_');
      sent = [];
      ClearerTechStorage.instance.setBaseDirForTest(dir);
      await ClearerTechStorage.instance.save(_library);
      AiSettingsStorage.instance.setMemoryStoreForTest(
        enabled: true,
        initial: const AiSettings(apiKey: 'test'),
      );
      AiChatStorage.instance.setMemoryStoreForTest(enabled: true, initial: []);
      GeminiVisionService.instance
        ..onReadFileBytesOverride = ((_) async => Uint8List.fromList([1, 2]))
        ..onPostOverride = (_, __, body) async {
          sent.add(jsonDecode(body) as Map<String, dynamic>);
          return (
            statusCode: 200,
            body: jsonEncode({
              'candidates': [
                {
                  'content': {
                    'parts': [
                      {
                        'text': 'KẾT LUẬN NHANH: CÓ SAI LỆCH\n'
                            'Đã so 2/2 thông số bắt buộc\n'
                            '- NSL1: Chuẩn = 180% 0.4cm | Máy = 175% 0.4cm -> Lệch\n'
                            'Khớp: T1',
                      },
                    ],
                  },
                },
              ],
            }),
          );
        };
    });
    tearDown(() {
      ClearerTechStorage.instance.setBaseDirForTest(null);
      AiSettingsStorage.instance.setMemoryStoreForTest(enabled: false);
      AiChatStorage.instance.setMemoryStoreForTest(enabled: false);
      GeminiVisionService.instance
        ..onReadFileBytesOverride = null
        ..onPostOverride = null;
      dir.deleteSync(recursive: true);
    });

    String sentText(Map<String, dynamic> body) => jsonEncode(body['contents']);

    testWidgets('chọn mã trong bảng, gửi ảnh, mở lại vẫn còn mã đã chọn',
        (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        const MaterialApp(
          home: AiChatScreen(
            initialAvailableTechnologies: [],
            initialPendingSetupPaths: ['a.jpg', 'b.jpg'],
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('ai_pick_tech_button')));
      await tester.pumpAndSettle();
      expect(find.text('D83CSR10-T'), findsOneWidget);
      await tester.enterText(
        find.byKey(const ValueKey('reference_search_field')),
        'jc50',
      );
      await tester.pumpAndSettle();
      expect(find.text('D83CSR10-T'), findsNothing);
      await tester.tap(find.text('F66JC50-B'));
      await tester.pumpAndSettle();
      expect(find.textContaining('USTER XƯỞNG 2, tháng 12'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('ai_send_button')));
      await tester.pumpAndSettle();
      expect(sentText(sent.single), contains('- NSL1: 180%  0.4cm'));
      expect(find.text('Có sai lệch'), findsOneWidget);
      expect(find.text('NSL1'), findsOneWidget);
      // Bảng thông số gửi ngầm, không hiện dài trong khung chat.
      expect(find.textContaining('BẮT BUỘC SO'), findsNothing);

      // Hỏi tiếp bằng chữ thì không gửi lặp lại bảng.
      await tester.enterText(
        find.byKey(const ValueKey('ai_input_field')),
        'NSL1 sửa thế nào',
      );
      await tester.tap(find.byKey(const ValueKey('ai_send_button')));
      await tester.pumpAndSettle();
      expect(
        'BẢNG THÔNG SỐ'.allMatches(sentText(sent.last)).length,
        1,
      );

      final session =
          (await AiChatStorage.instance.loadAllSessions()).single;
      expect(session.technologyName, 'F66JC50-B');
      final restored = AiChatSession.fromJson(
        jsonDecode(jsonEncode(session.toJson())) as Map<String, dynamic>,
      );
      expect(restored.messages.first.techTable?.name, 'F66JC50-B');

      AiChatStorage.instance
          .setMemoryStoreForTest(enabled: true, initial: [restored]);
      await tester.pumpWidget(
        MaterialApp(
          key: UniqueKey(),
          home: const AiChatScreen(initialAvailableTechnologies: []),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('USTER XƯỞNG 2, tháng 12'), findsWidgets);
    });
  });
}
