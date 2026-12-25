import 'dart:io';

import 'package:det_app/models/ai_chat_message.dart';
import 'package:det_app/models/speed_entry.dart';
import 'package:det_app/services/ai_chat_storage.dart';
import 'package:det_app/services/note_storage.dart';
import 'package:det_app/services/safe_json_file.dart';
import 'package:det_app/services/speed_storage.dart';
import 'package:det_app/services/technology_storage.dart';
import 'package:flutter_test/flutter_test.dart';

SpeedEntry _row(
  int row, {
  String code = 'D86CSR10',
  String machine = '5',
  String month = '7',
  String day = '1',
  String speed = '1350',
  String? id,
}) {
  return SpeedEntry(
    id: id ?? 'tốc độ_${row}_${code}_$machine',
    sheetName: 'tốc độ',
    year: 2026,
    month: month,
    day: day,
    rowOrder: row + 1,
    machine: machine,
    productCode: code,
    speed: speed,
    updatedAt: DateTime(2026, 8, 1),
  );
}

void main() {
  group('Kết luận AI', () {
    const cases = <String, AiSessionVerdict>{
      'KẾT LUẬN NHANH: KHỚP': AiSessionVerdict.matched,
      '- **KẾT LUẬN NHANH**: `KHỚP`\n- Dải 1-30 -> Khớp':
          AiSessionVerdict.matched,
      '**KẾT LUẬN NHANH**\nKHỚP': AiSessionVerdict.matched,
      'KẾT LUẬN NHANH: KHỚP. Không có sai lệch.': AiSessionVerdict.matched,
      'KẾT LUẬN NHANH: Không phát hiện sai lệch, KHỚP':
          AiSessionVerdict.matched,
      'KẾT LUẬN NHANH: CÓ SAI LỆCH': AiSessionVerdict.mismatch,
      'KẾT LUẬN NHANH: CHƯA KHỚP ở dải 1-24': AiSessionVerdict.mismatch,
      'KẾT LUẬN NHANH: Không hoàn toàn khớp': AiSessionVerdict.mismatch,
      'KẾT LUẬN NHANH: LỆCH. Dải 1-24 lệch mã, dải 25-60 Khớp':
          AiSessionVerdict.mismatch,
      'KẾT LUẬN NHANH: CHƯA ĐỦ RÕ ĐỂ ĐỌC\n- Dải 1-30: Khớp':
          AiSessionVerdict.unclear,
      'KẾT LUẬN NHANH: KHỚP nhưng thiếu ảnh màn hình dưới':
          AiSessionVerdict.unclear,
      'KẾT LUẬN NHANH: xem bên dưới\n- Dải 1-30: Khớp':
          AiSessionVerdict.unclear,
      'Dải 1-30 khớp': AiSessionVerdict.info,
    };
    cases.forEach((text, expected) {
      test(text.replaceAll('\n', ' / '), () {
        expect(AiSessionVerdict.fromAiText(text), expected);
      });
    });

    test('đọc lại phiên cũ thì sửa nhãn đã lưu sai', () {
      final now = DateTime(2026, 8, 1);
      final json = AiChatSession(
        id: 's',
        title: 't',
        machineLabel: 'Máy 5',
        verdict: AiSessionVerdict.matched,
        createdAt: now,
        updatedAt: now,
        messages: [
          AiChatMessage(
            id: 'a',
            isUser: false,
            text: 'KẾT LUẬN NHANH: CHƯA KHỚP',
            timestamp: now,
          ),
        ],
      ).toJson();
      expect(AiChatSession.fromJson(json).verdict, AiSessionVerdict.mismatch);
    });
  });

  group('File dữ liệu hỏng', () {
    late Directory dir;

    void useDir(Directory? d) {
      TechnologyStorage.instance.setBaseDirForTest(d);
      NoteStorage.instance.setBaseDirForTest(d);
      SpeedStorage.instance.setBaseDirForTest(d);
      AiChatStorage.instance.setBaseDirForTest(d);
    }

    setUp(() {
      dir = Directory.systemTemp.createTempSync('yidoan_safety_');
      SpeedStorage.instance.setMemoryStoreForTest(enabled: false);
      AiChatStorage.instance.setMemoryStoreForTest(enabled: false);
      useDir(dir);
    });
    tearDown(() {
      useDir(null);
      dir.deleteSync(recursive: true);
    });

    Future<void> addAll(String name) async {
      await TechnologyStorage.instance.saveItem(
        name: name,
        note: '',
        retainedFileNames: const [],
        newSourcePaths: const [],
      );
      await NoteStorage.instance.saveNote(
        title: name,
        content: '',
        colorIndex: 0,
        isPinned: false,
      );
      await SpeedStorage.instance.upsertEntry(
        _row(0, id: 'manual_$name', code: name),
      );
      await AiChatStorage.instance.saveSession(
        AiChatSession(
          id: name,
          title: name,
          createdAt: DateTime(2026),
          updatedAt: DateTime(2026),
          messages: [
            AiChatMessage(
              id: name,
              isUser: true,
              text: name,
              timestamp: DateTime(2026),
            ),
          ],
        ),
      );
    }

    const files = [
      'technologies.json',
      'notes.json',
      'speed_table.json',
      'ai_chat_history.json',
    ];

    test('tự khôi phục từ bản dự phòng rồi lưu tiếp không mất dữ liệu cũ',
        () async {
      await addAll('A');
      await addAll('B');
      for (final f in files) {
        File('${dir.path}/$f').writeAsStringSync('[{"id":"hỏng');
      }
      useDir(dir); // giả lập mở lại app
      await addAll('C');

      Set<String> names(Iterable<String> v) => v.toSet();
      expect(
        names((await TechnologyStorage.instance.loadAll()).map((e) => e.name)),
        {'A', 'C'},
      );
      expect(
        names((await NoteStorage.instance.loadAll()).map((e) => e.title)),
        {'A', 'C'},
      );
      expect(
        names(
          (await SpeedStorage.instance.loadDataset()).entries.map(
            (e) => e.productCode,
          ),
        ),
        {'A', 'C'},
      );
      expect(
        names(
          (await AiChatStorage.instance.loadAllSessions()).map((e) => e.id),
        ),
        {'A', 'C'},
      );
      for (final f in files) {
        expect(
          dir.listSync().any((e) => e.path.contains('$f.corrupt-')),
          isTrue,
          reason: f,
        );
      }
    });

    test('không có bản dự phòng thì vẫn giữ lại file hỏng', () async {
      const broken = '[{"id":"a","name":"CN 1"},{"id';
      for (final f in files) {
        File('${dir.path}/$f').writeAsStringSync(broken);
      }
      await addAll('moi');
      for (final f in files) {
        final kept = dir.listSync().whereType<File>().where(
          (e) => e.path.contains('$f.corrupt-'),
        );
        expect(kept.single.readAsStringSync(), broken, reason: f);
      }
    });

    test('mất file chính giữa lúc ghi thì đọc từ bản dự phòng', () async {
      final file = File('${dir.path}/x.json');
      await SafeJsonFile.write(file, 'một');
      await SafeJsonFile.write(file, 'hai');
      file.deleteSync();
      expect(await SafeJsonFile.read(file, (raw) => raw), 'một');
      expect(file.readAsStringSync(), 'một');
    });

    test('nhiều lượt ghi cùng lúc vẫn ra bản cuối nguyên vẹn', () async {
      final file = File('${dir.path}/y.json');
      await Future.wait([
        for (var i = 0; i < 20; i++) SafeJsonFile.write(file, 'v$i'),
      ]);
      expect(file.readAsStringSync(), 'v19');
    });
  });

  group('Gộp bảng tốc độ', () {
    test('cùng vị trí, mã và máy nhưng khác ngày thì giữ cả hai', () {
      final merged = SpeedEntry.merge(
        [_row(1, month: '7')],
        [_row(1, month: '8', speed: '1400')],
      );
      expect(merged.map((e) => e.speed), ['1350', '1400']);
    });

    test('chèn dòng ở đầu file không làm nhân đôi dòng cũ', () {
      final merged = SpeedEntry.merge(
        [_row(1), _row(2, code: 'JC50')],
        [_row(1, code: 'MOI'), _row(2, speed: '1400'), _row(3, code: 'JC50')],
      );
      expect(merged.length, 3);
      expect(
        merged.singleWhere((e) => e.productCode == 'D86CSR10').speed,
        '1400',
      );
    });

    test('hai dòng giống nhau trong một file không đè nhau, nhập lại không tăng',
        () {
      final file = [_row(1), _row(2, speed: '1400')];
      final once = SpeedEntry.merge(const [], file);
      expect(once.length, 2);
      expect(SpeedEntry.merge(once, file).length, 2);
    });

    test('giữ nguyên dòng thêm tay', () {
      final merged = SpeedEntry.merge([_row(1, id: 'manual_1')], [_row(1)]);
      expect(merged.map((e) => e.id), contains('manual_1'));
      expect(merged.length, 2);
    });
  });
}
