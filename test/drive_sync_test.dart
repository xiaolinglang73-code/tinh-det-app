import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:det_app/app.dart';
import 'package:det_app/screens/clearer_tech_screen.dart';
import 'package:det_app/screens/speed_table_screen.dart';
import 'package:det_app/services/clearer_tech_storage.dart';
import 'package:det_app/services/drive_sync.dart';
import 'package:det_app/services/speed_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _id = '1AbCdEfGhIjKlMnOpQrStUvWxYz012345';
const _link = 'https://drive.google.com/file/d/$_id/view?usp=sharing';

String _text(String ref, String v) =>
    '<c r="$ref" t="inlineStr"><is><t>$v</t></is></c>';

/// File .xlsx nhỏ: tên bảng -> các dòng XML. Tiêu đề [shared] để app nhận ra
/// loại file.
Uint8List _workbook(Map<String, String> sheets,
    {List<String> shared = const []}) {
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
    '<workbook xmlns="$main" xmlns:r="$rel"><sheets>${[
      for (final (i, n) in names.indexed)
        '<sheet name="$n" sheetId="${i + 1}" r:id="rId${i + 1}"/>'
    ].join()}</sheets></workbook>',
  );
  add(
    'xl/_rels/workbook.xml.rels',
    '<Relationships>${[
      for (var i = 1; i <= names.length; i++)
        '<Relationship Id="rId$i" Type="$rel/worksheet" Target="worksheets/sheet$i.xml"/>'
    ].join()}</Relationships>',
  );
  add(
    'xl/sharedStrings.xml',
    '<sst xmlns="$main">${[
      for (final t in shared) '<si><t>$t</t></si>'
    ].join()}</sst>',
  );
  for (final (i, n) in names.indexed) {
    add(
      'xl/worksheets/sheet${i + 1}.xml',
      '<worksheet xmlns="$main"><sheetData>${sheets[n]}</sheetData></worksheet>',
    );
  }
  return Uint8List.fromList(ZipEncoder().encode(archive)!);
}

/// File công nghệ có [rows] mã hàng, tốc độ [speed].
Uint8List _xlsx(int rows, {int speed = 1300}) => _workbook(
      {
        '2026 USTER PUSHU':
            '<row r="1">${_text('A1', '月份')}${_text('B1', '品种')}${_text('C1', 'NSL')}${_text('D1', '速度')}</row>'
                '<row r="2">${_text('C2', 'NSL1')}</row>'
                '${[
          for (var i = 3; i < rows + 3; i++)
            '<row r="$i"><c r="A$i"><v>12</v></c>${_text('B$i', 'MA$i')}<c r="C$i"><v>2</v></c><c r="D$i"><v>$speed</v></c></row>'
        ].join()}',
      },
      shared: ['品种', 'NSL'],
    );

/// File tốc độ: bảng chính gồm các [machines], thêm một bảng cũ.
Uint8List _speedXlsx(Iterable<int> machines, {int speed = 1300}) {
  String rows(Iterable<int> list) => [
        '<row r="1">${_text('A1', 'tháng')}${_text('B1', 'ngày')}${_text('C1', 'máy')}${_text('D1', 'mã hàng')}${_text('E1', 'tốc độ')}</row>',
        for (final (i, m) in list.indexed)
          '<row r="${i + 2}"><c r="A${i + 2}"><v>8</v></c><c r="B${i + 2}"><v>20</v></c><c r="C${i + 2}"><v>$m</v></c>${_text('D${i + 2}', 'D86CC$m-TS')}<c r="E${i + 2}"><v>$speed</v></c></row>',
      ].join();
  return _workbook({
    'tốc độ': rows(machines),
    'hàng ngày cũ': rows([901, 902]),
  });
}

void main() {
  final sync = DriveSync.tech;
  final storage = ClearerTechStorage.instance;
  late Directory dir;
  late Uint8List remote;
  late int downloads;
  late int asked;
  late bool answer;

  Future<bool> ask(List<String> lines) async {
    asked++;
    return answer;
  }

  setUp(() {
    dir = Directory.systemTemp.createTempSync('drive_sync');
    sync.setBaseDirForTest(dir);
    storage.setBaseDirForTest(dir);
    DriveSync.speed.setBaseDirForTest(dir);
    SpeedStorage.instance.setBaseDirForTest(dir);
    remote = _xlsx(20);
    downloads = asked = 0;
    answer = false;
    sync.onDownloadOverride = (_) async {
      downloads++;
      return remote;
    };
  });
  tearDown(() {
    sync.onDownloadOverride = null;
    sync.setBaseDirForTest(null);
    storage.setBaseDirForTest(null);
    DriveSync.speed
      ..onDownloadOverride = null
      ..setBaseDirForTest(null);
    SpeedStorage.instance.setBaseDirForTest(null);
    dir.deleteSync(recursive: true);
  });

  test('nhận các kiểu link file, từ chối link khác', () {
    String? first(String link) =>
        DriveSync.downloadUris(link)?.first.toString();
    const url = 'https://drive.google.com/uc?export=download&id=$_id';
    expect(first(_link), url);
    expect(first('  https://drive.google.com/open?id=$_id '), url);
    final sheet = DriveSync.downloadUris(
      'https://docs.google.com/spreadsheets/d/$_id/edit?usp=sharing&rtpof=true',
    )!;
    expect(sheet.first.toString(), url);
    expect(
      sheet.last.toString(),
      'https://docs.google.com/spreadsheets/d/$_id/export?format=xlsx',
    );
    for (final bad in [
      '',
      'abc',
      'https://example.com/file/d/$_id/view',
      'https://drive.google.com.evil.com/file/d/$_id/view',
      'https://drive.google.com/drive/folders/$_id',
      'https://drive.google.com/drive/my-drive',
    ]) {
      expect(DriveSync.downloadUris(bad), isNull, reason: bad);
    }
  });

  test('nối link, chỉ nhập lại khi file đổi', () async {
    expect(
      (await sync.sync(onShrinking: ask)).status,
      DriveSyncStatus.off,
    );
    expect(downloads, 0);

    final first = await sync.sync(link: _link, onShrinking: ask);
    expect((first.status, first.count), (DriveSyncStatus.updated, 20));
    expect((await storage.load()).count, 20);
    expect(
      (await sync.sync(onShrinking: ask)).status,
      DriveSyncStatus.unchanged,
    );

    remote = _xlsx(21, speed: 1450);
    expect((await sync.sync(onShrinking: ask)).count, 21);
    final items = (await storage.load()).sheets.single.items;
    expect((items.length, items.first.speed), (21, '1450'));
    expect(asked, 0);
  });

  test('file ít dòng hơn hẳn thì hỏi một lần, không đồng ý thì giữ cũ',
      () async {
    await sync.sync(link: _link, onShrinking: ask);
    remote = _xlsx(5);
    expect(
      (await sync.sync(onShrinking: ask)).status,
      DriveSyncStatus.declined,
    );
    await sync.sync(onShrinking: ask);
    expect((asked, (await storage.load()).count), (1, 20));

    answer = true;
    final forced = await sync.sync(force: true, onShrinking: ask);
    expect((forced.status, asked), (DriveSyncStatus.updated, 2));
    expect((await storage.load()).count, 5);
  });

  test('link chưa chia sẻ, file hỏng, mất mạng đều giữ dữ liệu và link cũ',
      () async {
    await sync.sync(link: _link, onShrinking: ask);
    Future<void> fails(String text, {String? link}) => expectLater(
          sync.sync(link: link, onShrinking: ask),
          throwsA(
            isA<DriveSyncException>()
                .having((e) => e.message, 'message', contains(text)),
          ),
        );
    final good = remote;
    remote = utf8.encode('<!DOCTYPE html><title>Sign in</title>');
    await fails('Bất kỳ ai có đường liên kết');
    await fails('Bất kỳ ai', link: 'https://drive.google.com/open?id=${_id}9');
    remote = Uint8List.sublistView(good, 0, good.length ~/ 2);
    await fails('bị lỗi');
    sync.onDownloadOverride = (_) => throw const SocketException('x');
    await fails('Kiểm tra mạng');
    await fails('không phải link', link: 'https://example.com');
    expect((await sync.load()).link, _link);
    expect((await storage.load()).count, 20);
    // Mở app lúc mất mạng thì im lặng.
    expect(await sync.autoSync(onShrinking: ask), isNull);
  });

  test('mở app liên tục không tải lại liên tục', () async {
    await sync.sync(link: _link, onShrinking: ask);
    downloads = 0;
    await sync.autoSync(onShrinking: ask);
    await sync.autoSync(onShrinking: ask);
    expect(downloads, 1);
  });

  group('bảng tốc độ', () {
    final speedSync = DriveSync.speed;
    final speeds = SpeedStorage.instance;
    late Uint8List file;
    setUp(() {
      file = _speedXlsx([for (var i = 1; i <= 20; i++) i]);
      speedSync.onDownloadOverride = (_) async => file;
    });

    test('theo đúng Excel, giữ dòng tự thêm và dòng sửa tay', () async {
      final first = await speedSync.sync(link: _link, onShrinking: ask);
      expect((first.status, first.count), (DriveSyncStatus.updated, 20));
      var data = await speeds.loadDataset();
      // Bảng cũ không tự nhập.
      expect({for (final e in data.entries) e.sheetName}, {'tốc độ'});

      final edited = data.entries.firstWhere((e) => e.machine == '5');
      await speeds.upsertEntry(edited.copyWith(speed: '999', isEdited: true));
      await speeds.upsertEntry(
        edited.copyWith(id: 'manual_1', machine: '77', isEdited: false),
      );

      // Excel: xóa máy 1, thêm máy 21, đổi hết tốc độ.
      file = _speedXlsx([for (var i = 2; i <= 21; i++) i], speed: 1450);
      expect((await speedSync.sync(onShrinking: ask)).count, 20);
      data = await speeds.loadDataset();
      final byMachine = {for (final e in data.entries) e.machine: e.speed};
      expect(data.entries.length, 21);
      expect(byMachine.containsKey('1'), isFalse);
      expect(byMachine['5'], '999');
      expect((byMachine['2'], byMachine['21']), ('1450', '1450'));
      expect(byMachine['77'], isNotNull);
      expect(data.sheets.single.rowCount, 21);
      expect(asked, 0);
      expect(
        (await speedSync.sync(onShrinking: ask)).status,
        DriveSyncStatus.unchanged,
      );
    });

    test('mất nhiều dòng thì hỏi, link riêng với công nghệ', () async {
      await speedSync.sync(link: _link, onShrinking: ask);
      expect((await sync.load()).isOn, isFalse);
      file = _speedXlsx([1, 2, 3]);
      expect(
        (await speedSync.sync(onShrinking: ask)).status,
        DriveSyncStatus.declined,
      );
      expect((asked, (await speeds.loadDataset()).entries.length), (1, 20));
    });

    test('dán nhầm link công nghệ và tốc độ thì báo đúng chỗ', () async {
      file = _xlsx(5);
      remote = _speedXlsx([1, 2]);
      Matcher says(String text) => throwsA(
            isA<DriveSyncException>()
                .having((e) => e.message, 'message', contains(text)),
          );
      await expectLater(
        speedSync.sync(link: _link, onShrinking: ask),
        says('tab Công nghệ'),
      );
      await expectLater(
        sync.sync(link: _link, onShrinking: ask),
        says('tab Tốc độ'),
      );
      expect((await speedSync.load()).isOn, isFalse);
    });

    testWidgets('dán link ở tab Tốc độ rồi thấy dữ liệu', (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      Future<void> until(Finder finder) async {
        for (var i = 0; i < 100 && finder.evaluate().isEmpty; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 40)),
          );
          await tester.pump(const Duration(milliseconds: 100));
        }
        await tester.pump(const Duration(milliseconds: 400));
        expect(finder, findsOneWidget);
      }

      await tester.pumpWidget(const MaterialApp(home: SpeedTableScreen()));
      await until(find.text('Chọn file Excel (.xlsx)'));
      await tester.tap(find.byKey(const ValueKey('speed_drive_button')));
      final field = find.byKey(const ValueKey('drive_link_field'));
      await until(find.text('Nối và cập nhật'));
      await tester.enterText(field, _link);
      final button = find.byKey(const ValueKey('drive_sync_button'));
      await tester.ensureVisible(button);
      await tester.tap(button);
      await until(find.text('Đã cập nhật 20 dòng tốc độ.'));
      await tester.tapAt(const Offset(160, 15));
      await until(find.textContaining('20 / 20'));
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('app đang mở thì cứ 5 phút tự xem file một lần', (tester) async {
    Future<void> settle() async {
      for (var i = 0; i < 12; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump(const Duration(milliseconds: 50));
      }
    }

    await tester.runAsync(() => sync.sync(link: _link, onShrinking: ask));
    downloads = 0;
    await tester.pumpWidget(const DetApp(showSplash: false));
    await settle();
    expect(downloads, 1);
    sync.setBaseDirForTest(dir); // Giờ thật không trôi trong test.
    await tester.pump(const Duration(minutes: 3));
    await settle();
    expect(downloads, 1);
    await tester.pump(const Duration(minutes: 2));
    await settle();
    expect(downloads, 2);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('dán link trong app rồi thấy công nghệ', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.4;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    Future<void> settle([Finder? until]) async {
      for (var i = 0; i < 100; i++) {
        if (until == null ? i >= 12 : until.evaluate().isNotEmpty) break;
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 40)),
        );
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    await tester.pumpWidget(const MaterialApp(home: ClearerTechScreen()));
    await settle();
    await tester.tap(find.byKey(const ValueKey('tech_drive_button')));
    await settle();
    await tester.enterText(
      find.byKey(const ValueKey('drive_link_field')),
      _link,
    );
    await tester.ensureVisible(find.byKey(const ValueKey('drive_sync_button')));
    await tester.tap(find.byKey(const ValueKey('drive_sync_button')));
    await settle(find.text('Đã cập nhật 20 công nghệ.'));
    expect(find.text('Đã cập nhật 20 công nghệ.'), findsOneWidget);
    expect(find.text('Cập nhật ngay'), findsOneWidget);
    await tester.tapAt(const Offset(160, 15));
    await settle();
    expect(find.text('20 công nghệ'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
