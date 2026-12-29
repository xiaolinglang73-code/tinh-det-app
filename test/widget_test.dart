import 'dart:convert';
import 'dart:io';

import 'package:det_app/app.dart';
import 'package:det_app/models/ai_chat_message.dart';
import 'package:det_app/models/formula_definition.dart';
import 'package:det_app/models/note_item.dart';
import 'package:det_app/models/speed_entry.dart';
import 'package:det_app/models/technology_item.dart';
import 'package:det_app/screens/ai_chat_screen.dart';
import 'package:det_app/screens/home_screen.dart';
import 'package:det_app/screens/notebook_screen.dart';
import 'package:det_app/screens/speed_table_screen.dart';
import 'package:det_app/screens/technology_detail_screen.dart';
import 'package:det_app/services/ai_chat_storage.dart';
import 'package:det_app/services/ai_settings_storage.dart';
import 'package:det_app/services/app_preferences_storage.dart';
import 'package:det_app/services/gemini_vision_service.dart';
import 'package:det_app/services/speed_storage.dart';
import 'package:det_app/theme/app_theme.dart';
import 'package:det_app/widgets/ai_response_view.dart';
import 'package:det_app/widgets/app_logo.dart';
import 'package:det_app/widgets/backup_restore_sheet.dart';
import 'package:det_app/widgets/modern_controls.dart';
import 'package:det_app/widgets/standard_yarn_table_card.dart';
import 'package:det_app/widgets/zoomable_photo_gallery.dart';
import 'package:excel/excel.dart' as xls;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Chờ hiệu ứng chuyển cảnh xong. Không dùng `pumpAndSettle` khi mở cả app vì
/// vòng xoay tải dữ liệu chạy mãi khi test không có bộ nhớ thật.
Future<void> settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 450));
}

/// Mở app rồi chọn một công thức qua tab Tính > Đổi công thức.
Future<void> openFormula(WidgetTester tester, String id) async {
  await tester.pumpWidget(const DetApp(showSplash: false));
  await tester.pump(const Duration(milliseconds: 250));
  await tapDock(tester, 'Tính');
  await tester.tap(find.byKey(const ValueKey('change_formula_button')));
  await settle(tester);
  final option = find.byKey(ValueKey('formula_option_$id'));
  await tester.scrollUntilVisible(
    option,
    120,
    scrollable: find.descendant(
      of: find.byType(BottomSheet),
      matching: find.byType(Scrollable),
    ),
  );
  await settle(tester);
  await tester.tap(option);
  await settle(tester);
}

Future<void> tapDock(WidgetTester tester, String label) async {
  await tester.tap(
    find.descendant(of: find.byType(IosBottomDock), matching: find.text(label)),
  );
  await tester.pump(const Duration(milliseconds: 300));
}

String formulaResult(WidgetTester tester) => tester
    .widget<Text>(find.byKey(const ValueKey('formula_result')))
    .data!;

void main() {
  testWidgets('Màn hình mở app hiển thị Logo YIDOAN và chuyển vào Trang chủ',
      (WidgetTester tester) async {
    await tester.pumpWidget(const DetApp(showSplash: true));

    expect(find.byType(AppLogo), findsOneWidget);
    expect(find.text('YIDOAN'), findsWidgets);

    await tester.pump(const Duration(milliseconds: 1700));
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('Đã kiểm hôm nay'), findsOneWidget);
    expect(find.text('Hay dùng'), findsOneWidget);
    expect(find.text('TL chênh lệch'), findsOneWidget);
  });

  testWidgets('Trang chủ mở công thức Hiệu số sợi và tính 583.1 / 39.2 = 14.9',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const DetApp(showSplash: false));
    await tester.pump(const Duration(milliseconds: 200));

    await tester.dragUntilVisible(
      find.text('Hiệu số sợi'),
      find.byType(ListView).first,
      const Offset(0, -200),
    );
    await tester.pump(const Duration(milliseconds: 600));
    await tester.tap(find.text('Hiệu số sợi').first);
    await tester.pump(const Duration(milliseconds: 200));
    expect(formulaResult(tester), '--');

    await tester.enterText(find.byType(TextField).first, '39.2');
    await tester.pump(const Duration(milliseconds: 300));
    expect(formulaResult(tester), '14.9');
  });

  testWidgets('Tab Sổ tay gộp Công nghệ và Ghi chú', (WidgetTester tester) async {
    await tester.pumpWidget(const DetApp(showSplash: false));
    await tester.pump(const Duration(milliseconds: 200));
    await tapDock(tester, 'Sổ tay');

    for (final filter in NotebookFilter.values) {
      expect(find.text(filter.label), findsOneWidget);
    }
  });

  testWidgets('Độ ẩm sấy (108.5 - 100) / 100 * 100 = 8.5%',
      (WidgetTester tester) async {
    await openFormula(tester, FormulaDefinition.dryingMoistureId);

    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), '108.5');
    await tester.enterText(fields.at(1), '100');
    await tester.pump(const Duration(milliseconds: 300));
    expect(formulaResult(tester), '8.5%');
  });

  testWidgets('Trọng lượng khô tiêu chuẩn: chỉ số 39.2 -> 1.373',
      (WidgetTester tester) async {
    await openFormula(tester, FormulaDefinition.standardDryWeightId);

    await tester.enterText(find.byType(TextField).first, '39.2');
    await tester.pump(const Duration(milliseconds: 300));
    expect(formulaResult(tester), '1.373');
  });

  testWidgets('Mở công thức Tính CVb (%) — 10 mẫu và nhập đủ 10 ô',
      (WidgetTester tester) async {
    await openFormula(tester, FormulaDefinition.cvbId);

    const samples = [
      '100', '102', '98', '101', '99',
      '100', '103', '97', '100', '100',
    ];
    for (var i = 0; i < 10; i++) {
      final field = find.byKey(ValueKey('cvb_sample_$i'));
      await tester.ensureVisible(field);
      await tester.enterText(field, samples[i]);
    }
    await tester.pump(const Duration(milliseconds: 300));

    expect(formulaResult(tester), '1.76%');
    expect(
      find.text('Đã nhập: 10 / 10 mẫu', skipOffstage: false),
      findsOneWidget,
    );
  });

  testWidgets('Mở bảng Công nghệ chạy lại lấy bông kết',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await openFormula(tester, FormulaDefinition.reworkCottonTableId);

    // Không cần lướt ngang (không có SingleChildScrollView cuộn ngang)
    final horizScrolls = tester
        .widgetList<SingleChildScrollView>(find.byType(SingleChildScrollView))
        .where((w) => w.scrollDirection == Axis.horizontal);
    expect(horizScrolls, isEmpty);

    // Cả bảng USTER + zent,zen+ vừa màn hình điện thoại
    expect(find.text('USTER'), findsOneWidget);
    expect(find.text('NSL1'), findsOneWidget);
    expect(find.text('T3'), findsOneWidget);
    expect(find.text('zent,zen+'), findsOneWidget);
    expect(find.text('SFI/D'), findsOneWidget);
    expect(find.text('0.05'), findsOneWidget);
  });

  testWidgets('Bảng tra sẵn Hiệu số & TL khô chuẩn đủ 27 chỉ số và lọc đúng 39,2',
      (WidgetTester tester) async {
    final rows = StandardYarnTableCard.buildRows();
    expect(rows.length, 27);
    expect(rows.first.countLabel, '5');
    expect(rows.first.yarnFactor, '116.6');
    expect(rows.first.standardDryWeight, '10.747');
    expect(rows.last.countLabel, '60');
    expect(rows.last.yarnFactor, '9.7');
    expect(rows.last.standardDryWeight, '0.894');

    await openFormula(tester, FormulaDefinition.standardYarnTableId);

    await tester.enterText(find.byType(TextField).first, '39,2');
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('39.2'), findsOneWidget);
    expect(find.text('14.9'), findsOneWidget);
    expect(find.text('1.373'), findsOneWidget);
  });

  testWidgets('Giao diện hiển thị gọn đẹp không tràn trên kích thước iPhone 390x844',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const DetApp(showSplash: false));
    await tester.pump(const Duration(milliseconds: 250));

    expect(find.text('Hay dùng'), findsOneWidget);
    for (final tab in [
      'Tính', 'Kiểm máy', 'Công nghệ', 'Sổ tay', 'Tốc độ', 'Trang chủ', //
    ]) {
      await tapDock(tester, tab);
      expect(tester.takeException(), isNull, reason: tab);
    }
  });

  testWidgets('Tab Công nghệ mở form Lưu công nghệ mới gọn đẹp có nút Mở Camera chụp',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const DetApp(showSplash: false));
    await tester.pump(const Duration(milliseconds: 250));

    await tapDock(tester, 'Sổ tay');
    await tester.tap(find.byKey(const ValueKey('notebook_add_button')));
    await settle(tester);
    await tester.tap(find.text('Thêm ảnh công nghệ'));
    await settle(tester);

    expect(find.text('Lưu công nghệ mới'), findsOneWidget);
    expect(find.text('Mở Camera chụp'), findsOneWidget);
    expect(find.text('Chọn thư viện'), findsOneWidget);
    expect(find.text('Máy ống'), findsOneWidget);
  });

  testWidgets('Mở công thức Tính Curoa dẹt và tính với hệ số 25 & 27',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await openFormula(tester, FormulaDefinition.flatPulleyId);

    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), '15000');
    await tester.enterText(fields.at(1), '25');
    await tester.pump(const Duration(milliseconds: 250));

    // Chuyển sang Hệ số 27 (÷ 27) -> 15000 / 3.15 / 27 / 25 = 7.05
    await tester.tap(find.text('Hệ số 27 (÷ 27)'));
    await tester.pump(const Duration(milliseconds: 250));

    expect(formulaResult(tester), '7.05');
    expect(find.text('7.1'), findsOneWidget);
  });

  testWidgets('TL chênh lệch: chỉ số 39.2 với 6 cọc = 8.85, kết quả luôn nằm trên đầu',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await openFormula(tester, FormulaDefinition.weightDeviationId);

    await tester.enterText(find.byType(TextField).at(0), '39.2');
    await tester.enterText(find.byType(TextField).at(1), '8.85');
    await tester.pump(const Duration(milliseconds: 250));
    expect(formulaResult(tester), '+0.97%');
    expect(find.textContaining('TL khô chuẩn 1.373'), findsOneWidget);

    // Đổi sang 8 cọc (tối đa 8 cọc)
    await tester.tap(find.byKey(const ValueKey('spindle_pill_8')));
    await tester.enterText(find.byType(TextField).at(1), '11.80');
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('Trọng lượng quay 8 cọc 100m'), findsOneWidget);
    expect(formulaResult(tester), '+0.97%');

    // Cuộn nội dung thì kết quả vẫn còn trên màn hình
    await tester.drag(find.byType(ListView).first, const Offset(0, -300));
    await settle(tester);
    expect(find.text('+0.97%').hitTestable(), findsOneWidget);
  });

  testWidgets('TL chênh lệch tính theo TL khô chuẩn và Hiệu số sợi lõi',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await openFormula(tester, FormulaDefinition.weightDeviationId);

    Future<void> enter(String key, String value) async {
      final field = find.byKey(ValueKey(key));
      await tester.ensureVisible(field);
      await tester.enterText(field, value);
      await tester.pump(const Duration(milliseconds: 200));
    }

    await tester.tap(find.text('TL khô'));
    await tester.pump(const Duration(milliseconds: 300));
    await enter('dev_std_dry_field', '1.373');
    await tester.enterText(find.byType(TextField).at(1), '8.85');
    await tester.pump(const Duration(milliseconds: 250));
    expect(formulaResult(tester), '+0.97%');

    await tester.ensureVisible(find.text('HS sợi lõi'));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(find.text('HS sợi lõi'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(formulaResult(tester), '--');
    await enter('dev_core_count_field', '12');
    await enter('dev_core_denier_field', '40');
    await enter('dev_core_draft_field', '2.5');
    await tester.enterText(find.byType(TextField).at(3), '30');
    await tester.pump(const Duration(milliseconds: 250));
    expect(formulaResult(tester), '+0.99%');
    expect(find.textContaining('TL khô chuẩn 4.653'), findsOneWidget);
  });

  testWidgets('Tab Ghi chú mở Ghi chú mới có mục đính kèm Chụp ảnh và Thư viện',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const DetApp(showSplash: false));
    await tester.pump(const Duration(milliseconds: 250));

    await tapDock(tester, 'Sổ tay');
    await tester.tap(find.text('Ghi chú'));
    await settle(tester);
    await tester.tap(find.byKey(const ValueKey('notebook_add_button')));
    await settle(tester);

    expect(find.text('Ghi chú mới'), findsOneWidget);
    expect(find.text('Chụp ảnh'), findsOneWidget);
    expect(find.text('Thư viện'), findsOneWidget);
  });

  testWidgets('ZoomablePhotoGallery phóng to đúng góc chạm đúp và khóa PageView để kéo mọi góc',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: ZoomablePhotoGallery(
          title: 'CN-01',
          files: [
            File('assets/icon/app_icon.png'),
            File('assets/icon/app_icon.png'),
          ],
          initialIndex: 0,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('CN-01 (1/2)'), findsOneWidget);
    expect(find.text('1.0×'), findsOneWidget);

    // Chạm đúp sát góc trên-trái của khung ảnh để phóng to 3.0× và kéo góc đó vào giữa màn hình
    final photoFinder = find.byType(ZoomablePhotoView).first;
    final topLeftCorner = tester.getTopLeft(photoFinder) + const Offset(18, 18);

    await tester.tapAt(topLeftCorner);
    await tester.pump(const Duration(milliseconds: 60));
    await tester.tapAt(topLeftCorner);
    await tester.pumpAndSettle();

    expect(find.text('3.0×'), findsOneWidget);
    expect(find.text('Thu gọn'), findsOneWidget);

    // PageView đã khóa cuộn ngang nên kéo ngang thoải mái để soi góc mà không bị nhảy sang trang 2
    await tester.drag(photoFinder, const Offset(-260, -140));
    await tester.pumpAndSettle();
    expect(find.text('CN-01 (1/2)'), findsOneWidget);

    // Bấm '+' để phóng to sâu hơn nữa và bấm 'Thu gọn' để đưa về 1.0×
    await tester.tap(find.byIcon(Icons.add_rounded));
    await tester.pumpAndSettle();
    expect(find.text('4.5×'), findsOneWidget);

    await tester.tap(find.text('Thu gọn'));
    await tester.pumpAndSettle();
    expect(find.text('1.0×'), findsOneWidget);
  });

  testWidgets('Sổ tay tìm chung công nghệ và ghi chú, sắp xếp Tên A–Z và đổi dạng xem',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final now = DateTime(2026, 12, 19);
    final items = [
      TechnologyItem(
        id: '1',
        name: 'jc5',
        note: '',
        imageFileNames: const ['img1.jpg'],
        createdAt: now,
        updatedAt: now,
      ),
      TechnologyItem(
        id: '2',
        name: 'a',
        note: '',
        imageFileNames: const ['img2.jpg'],
        createdAt: now.subtract(const Duration(minutes: 5)),
        updatedAt: now.subtract(const Duration(minutes: 5)),
      ),
    ];

    final note = NoteItem(
      id: 'n1',
      title: 'Bàn giao ca 2',
      content: 'Theo dõi máy jc5',
      createdAt: now,
      updatedAt: now,
    );
    await tester.pumpWidget(
      MaterialApp(
        home: NotebookScreen(initialTechnologies: items, initialNotes: [note]),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('jc5'), findsOneWidget);
    expect(find.text('a'), findsOneWidget);
    expect(find.text('Bàn giao ca 2'), findsOneWidget);

    // Một ô tìm cho cả hai loại
    final search = find.byKey(const ValueKey('notebook_search_field'));
    await tester.enterText(search, 'bàn giao');
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('jc5'), findsNothing);
    expect(find.text('Bàn giao ca 2'), findsOneWidget);
    await tester.enterText(search, '');

    await tester.tap(find.text('Ảnh CN'));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('Bàn giao ca 2'), findsNothing);

    // Mặc định dạng danh sách, bấm nút thì sang lưới rồi về lại
    double top(String text) => tester.getTopLeft(find.text(text)).dy;
    expect(top('jc5'), lessThan(top('a')));
    final toggle = find.byKey(const ValueKey('notebook_view_toggle'));
    await tester.tap(toggle);
    await tester.pump(const Duration(milliseconds: 200));
    expect(top('jc5'), top('a'));
    await tester.tap(toggle);
    await tester.pump(const Duration(milliseconds: 200));

    // jc5 (mới hơn) đứng trên a, bật Tên A–Z thì ngược lại
    expect(top('jc5'), lessThan(top('a')));
    await tester.tap(find.text('Tên A–Z'));
    await tester.pump(const Duration(milliseconds: 200));
    expect(top('a'), lessThan(top('jc5')));
  });

  testWidgets('Tab Tốc độ hiển thị trên khung iPhone 390x844 không tràn ngang',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    SpeedStorage.instance.setMemoryStoreForTest(enabled: true);
    addTearDown(() {
      SpeedStorage.instance.setMemoryStoreForTest(enabled: false);
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(const DetApp(showSplash: false));
    await tester.pump(const Duration(milliseconds: 250));

    await tapDock(tester, 'Tốc độ');

    expect(find.text('Bảng tốc độ'), findsOneWidget);
    expect(find.text('Chọn file Excel (.xlsx)'), findsOneWidget);
  });

  testWidgets('SpeedTableScreen tìm kiếm, lọc theo Máy / Tốc độ / JC/C và mở chi tiết',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final now = DateTime(2026, 8, 17);
    final dataset = SpeedDataset(
      sourceFileName: 'toc_do_ky_1.xlsx',
      importedAt: now,
      sheets: const [
        SpeedSheetSummary(
          name: 'tốc độ',
          rowCount: 2,
        ),
        SpeedSheetSummary(
          name: 'TÔC ĐÔ DABAN',
          bannerNote: 'CSR SỢI ĐÔI 1350 • C SỢI ĐƠN 1300',
          rowCount: 1,
        ),
      ],
      entries: [
        SpeedEntry(
          id: '1',
          sheetName: 'tốc độ',
          month: '7',
          day: '31',
          machine: '1',
          group: '1-12',
          fiberType: 'C',
          yarnCount: '15',
          productCode: 'D86CCCS15-430-TS',
          tension: '18.5',
          speed: '1300',
          acceleration: '10s-12s-15s',
          updatedAt: now,
        ),
        SpeedEntry(
          id: '2',
          sheetName: 'tốc độ',
          month: '7',
          day: '31',
          machine: '2',
          group: '5-40',
          fiberType: 'JC',
          yarnCount: '50',
          productCode: 'A55/F66JC50-CFA2-B',
          tension: '45*50',
          speed: '1450',
          acceleration: '100',
          minSpeed: '80',
          updatedAt: now,
        ),
        SpeedEntry(
          id: '3',
          sheetName: 'TÔC ĐÔ DABAN',
          month: '4',
          day: '20/04',
          machine: '3',
          fiberType: 'CSR',
          yarnCount: '10',
          productCode: 'D86CSR10-T',
          speed: '1350',
          updatedAt: now,
        ),
      ],
    );

    await tester.pumpWidget(
      MaterialApp(
        home: SpeedTableScreen(initialDataset: dataset),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('Hiển thị 3 / 3 mã'), findsOneWidget);
    expect(find.text('D86CCCS15-430-TS'), findsOneWidget);
    expect(find.text('A55/F66JC50-CFA2-B'), findsOneWidget);

    // Tìm kiếm theo mã hàng
    await tester.enterText(find.byType(TextField).first, 'cfa2');
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('Hiển thị 1 / 3 mã'), findsOneWidget);
    expect(find.text('A55/F66JC50-CFA2-B'), findsOneWidget);
    expect(find.text('D86CCCS15-430-TS'), findsNothing);

    // Xóa lọc và lọc theo tốc độ 1350
    await tester.tap(find.text('Xóa lọc'));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('Hiển thị 3 / 3 mã'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('speed_filter_speed')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('1350 (1)'));
    await tester.pumpAndSettle();

    expect(find.text('Hiển thị 1 / 3 mã'), findsOneWidget);
    expect(find.text('D86CSR10-T'), findsOneWidget);

    // Lọc thêm theo Máy 2 (sau khi xóa lọc)
    await tester.tap(find.text('Xóa lọc'));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(find.byKey(const ValueKey('speed_filter_machine')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Máy 2 (1)'));
    await tester.pumpAndSettle();
    expect(find.text('Hiển thị 1 / 3 mã'), findsOneWidget);
    expect(find.text('A55/F66JC50-CFA2-B'), findsOneWidget);

    // Bấm vào dòng để xem chi tiết
    await tester.tap(find.text('A55/F66JC50-CFA2-B'));
    await tester.pumpAndSettle();
    expect(find.text('CHI TIẾT MÃ HÀNG'), findsOneWidget);
    expect(find.text('Copy mã hàng'), findsOneWidget);
  });

  testWidgets('SpeedTableScreen nhập file Excel (.xlsx) và lưu offline thành công',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    SpeedStorage.instance.setMemoryStoreForTest(enabled: true);
    addTearDown(() {
      SpeedStorage.instance.setMemoryStoreForTest(enabled: false);
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final excel = xls.Excel.createExcel();
    final sheet = excel['tốc độ'];
    for (var c = 0; c < 4; c++) {
      final header = ['máy', 'JC/C', 'mã hàng', 'tốc độ'][c];
      sheet.updateCell(
        xls.CellIndex.indexByColumnRow(columnIndex: c, rowIndex: 0),
        xls.TextCellValue(header),
      );
    }
    final row1 = <xls.CellValue>[
      const xls.IntCellValue(5),
      xls.TextCellValue('CSR'),
      xls.TextCellValue('D83CCSR8SB-VP01-T'),
      const xls.IntCellValue(1350),
    ];
    for (var c = 0; c < row1.length; c++) {
      sheet.updateCell(
        xls.CellIndex.indexByColumnRow(columnIndex: c, rowIndex: 1),
        row1[c],
      );
    }
    if (excel.getDefaultSheet() == 'Sheet1') {
      excel.delete('Sheet1');
    }
    final bytes = Uint8List.fromList(excel.encode()!);

    await tester.pumpWidget(
      MaterialApp(
        home: SpeedTableScreen(
          initialDataset: const SpeedDataset(),
          onPickExcelOverride: () async => (
            fileName: 'bang_toc_do_moi.xlsx',
            bytes: bytes,
          ),
        ),
      ),
    );
    await tester.pump();

    await tester.tap(find.text('Chọn file Excel (.xlsx)'));
    await tester.pumpAndSettle();

    expect(find.text('Chọn bảng cần cập nhật'), findsOneWidget);
    expect(find.text('Nhập (1 bảng • ~2 dòng)'), findsOneWidget);

    await tester.tap(find.text('Nhập (1 bảng • ~2 dòng)'));
    await tester.pumpAndSettle();

    expect(find.text('Hiển thị 1 / 1 mã'), findsOneWidget);
    expect(find.text('D83CCSR8SB-VP01-T'), findsOneWidget);
    expect(find.text('Nguồn: bang_toc_do_moi.xlsx'), findsOneWidget);

    final saved = await SpeedStorage.instance.loadDataset();
    expect(saved.entries.length, 1);
    expect(saved.entries.first.productCode, 'D83CCSR8SB-VP01-T');
  });

  testWidgets('SpeedTableScreen hiển thị dạng bảng Excel, tìm kiếm xếp mới nhất lên đầu và cuộn mượt nhiều dòng',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final now = DateTime(2026, 8, 20);
    // Tạo 2.000 dòng theo thứ tự cũ -> mới ở cuối danh sách (giống file Excel thực tế)
    final entries = <SpeedEntry>[
      for (var i = 0; i < 1997; i++)
        SpeedEntry(
          id: 'old_$i',
          sheetName: 'tốc độ',
          year: 2026,
          month: '7',
          day: '${(i % 25) + 1}',
          rowOrder: i + 1,
          machine: '${(i % 27) + 1}',
          group: '1-24',
          fiberType: 'C',
          yarnCount: '10',
          productCode: 'D86OLD-$i-TS',
          tension: '26.6',
          speed: '1300',
          updatedAt: now,
        ),
      SpeedEntry(
        id: 'match_oldest',
        sheetName: 'tốc độ',
        year: 2026,
        month: '7',
        day: '31',
        rowOrder: 2001,
        machine: '3',
        fiberType: 'CSR',
        yarnCount: '10',
        productCode: 'D83CSR-CU-3107',
        speed: '1350',
        updatedAt: now,
      ),
      SpeedEntry(
        id: 'match_mid',
        sheetName: 'tốc độ',
        year: 2026,
        month: '8',
        day: '15',
        rowOrder: 2002,
        machine: '3',
        fiberType: 'CSR',
        yarnCount: '10',
        productCode: 'D83CSR-GIUA-1508',
        speed: '1350',
        updatedAt: now,
      ),
      SpeedEntry(
        id: 'match_newest',
        sheetName: 'tốc độ',
        year: 2026,
        month: '8',
        day: '20',
        rowOrder: 2003,
        machine: '3',
        fiberType: 'CSR',
        yarnCount: '10',
        productCode: 'D83CSR-MOI-2008',
        speed: '1350',
        updatedAt: now,
      ),
    ];

    await tester.pumpWidget(
      MaterialApp(
        home: SpeedTableScreen(
          initialDataset: SpeedDataset(
            sourceFileName: 'tong_hop_2000.xlsx',
            importedAt: now,
            sheets: [SpeedSheetSummary(name: 'tốc độ', rowCount: entries.length)],
            entries: entries,
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));

    // Mặc định là dạng bảng với tiêu đề cột rõ ràng, vừa khung 390px
    expect(find.text('Máy'), findsWidgets);
    expect(find.text('Mã hàng'), findsOneWidget);
    expect(find.text('Bảng'), findsOneWidget);

    // Dòng mới nhất 20/8 phải đứng đầu tiên thay vì 31/7
    expect(find.text('D83CSR-MOI-2008'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('D83CSR-MOI-2008')).dy,
      lessThan(tester.getTopLeft(find.text('D83CSR-GIUA-1508')).dy),
    );

    // Cuộn nhanh qua bảng 2.000 dòng không lỗi hay tràn khung
    await tester.fling(find.byType(ListView).first, const Offset(0, -1200), 2500);
    await tester.pumpAndSettle();

    // Khi gõ tìm kiếm, kết quả vẫn xếp đúng mới nhất -> cũ nhất
    await tester.enterText(find.byType(TextField).first, 'd83csr');
    await tester.pump(const Duration(milliseconds: 150));

    expect(find.text('Hiển thị 3 / 2000 mã'), findsOneWidget);
    final yNewest = tester.getTopLeft(find.text('D83CSR-MOI-2008')).dy;
    final yMid = tester.getTopLeft(find.text('D83CSR-GIUA-1508')).dy;
    final yOldest = tester.getTopLeft(find.text('D83CSR-CU-3107')).dy;
    expect(yNewest, lessThan(yMid));
    expect(yMid, lessThan(yOldest));

    // Đổi qua lại giữa dạng Bảng và Thẻ
    await tester.tap(find.byKey(const ValueKey('speed_view_toggle')));
    await tester.pump(const Duration(milliseconds: 150));
    expect(find.text('Thẻ'), findsOneWidget);
    expect(find.text('Mã hàng'), findsNothing);
  });

  testWidgets('SpeedTableScreen lọc Mới nhất/máy giữ 1 dòng mới nhất và xem được lịch sử trong chi tiết',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final now = DateTime(2026, 8, 20);
    final dataset = SpeedDataset(
      sourceFileName: 'lich_su.xlsx',
      importedAt: now,
      sheets: const [SpeedSheetSummary(name: 'tốc độ', rowCount: 2)],
      entries: [
        SpeedEntry(
          id: 'old_day',
          sheetName: 'tốc độ',
          year: 2026,
          month: '8',
          day: '10',
          rowOrder: 1,
          machine: '3',
          yarnCount: '10',
          productCode: 'D86CSR10-T',
          speed: '1300',
          updatedAt: now,
        ),
        SpeedEntry(
          id: 'new_day',
          sheetName: 'tốc độ',
          year: 2026,
          month: '8',
          day: '20',
          rowOrder: 2,
          machine: '3',
          yarnCount: '10',
          productCode: 'D86CSR10-T',
          speed: '1350',
          updatedAt: now,
        ),
      ],
    );

    await tester.pumpWidget(
      MaterialApp(home: SpeedTableScreen(initialDataset: dataset)),
    );
    await tester.pump(const Duration(milliseconds: 150));

    expect(find.text('Hiển thị 2 / 2 mã'), findsOneWidget);

    // Bật chip gộp "Mới nhất/máy" -> chỉ giữ dòng ngày 20/8 (1350)
    await tester.tap(find.byKey(const ValueKey('speed_filter_latest_only')));
    await tester.pump(const Duration(milliseconds: 150));
    expect(find.text('Hiển thị 1 / 2 mã'), findsOneWidget);
    expect(find.text('1350'), findsOneWidget);
    expect(find.text('1300'), findsNothing);

    // Chạm vào dòng để xem cả lịch sử ngày 10/8 (1300)
    await tester.tap(find.text('D86CSR10-T'));
    await tester.pumpAndSettle();
    expect(find.text('LỊCH SỬ MÃ NÀY (1 ngày khác)'), findsOneWidget);
    expect(find.text('10/8'), findsOneWidget);
    expect(find.text('1300'), findsOneWidget);
  });

  testWidgets('BackupRestoreSheet hiển thị thống kê và kích hoạt xuất sao lưu .zip gọn trên iPhone',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    String? exportedName;
    Uint8List? exportedBytes;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: BackupRestoreSheet(
            techCount: 2,
            noteCount: 3,
            speedCount: 150,
            onRestored: () {},
            onExportBytesOverride: () async => Uint8List.fromList([80, 75, 5, 6]),
            onSaveBackupOverride: (name, bytes) async {
              exportedName = name;
              exportedBytes = bytes;
              return true;
            },
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 150));

    expect(find.text('Sao lưu & Khôi phục'), findsOneWidget);
    expect(find.text('2 công nghệ ảnh'), findsOneWidget);
    expect(find.text('3 ghi chú'), findsOneWidget);
    expect(find.text('150 mã tốc độ'), findsOneWidget);

    await tester.tap(find.text('Xuất bản sao lưu (.zip)'));
    await tester.pumpAndSettle();

    expect(exportedName, startsWith('YIDOAN_backup_'));
    expect(exportedName, endsWith('.zip'));
    expect(exportedBytes, isNotNull);
  });

  testWidgets('SpeedTableScreen thu gọn/mở thanh lọc và xem lưu ý bảng',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final now = DateTime(2026, 8, 20);
    final dataset = SpeedDataset(
      sourceFileName: 'toc_do_ky_1.xlsx',
      importedAt: now,
      sheets: const [
        SpeedSheetSummary(
          name: 'TÔC ĐÔ DABAN',
          bannerNote: 'CSR SỢI ĐÔI 1350',
          rowCount: 1,
        ),
      ],
      entries: [
        SpeedEntry(
          id: '1',
          sheetName: 'TÔC ĐÔ DABAN',
          year: 2026,
          month: '8',
          day: '20',
          rowOrder: 1,
          machine: '3',
          productCode: 'D86CSR10-T',
          speed: '1350',
          updatedAt: now,
        ),
      ],
    );

    await tester.pumpWidget(
      MaterialApp(home: SpeedTableScreen(initialDataset: dataset)),
    );
    await tester.pump(const Duration(milliseconds: 150));

    // Lưu ý thu gọn mặc định -> bấm Xem lưu ý để mở
    expect(find.textContaining('CSR SỢI ĐÔI 1350'), findsNothing);
    await tester.tap(find.text('Xem lưu ý'));
    await tester.pump(const Duration(milliseconds: 150));
    expect(find.textContaining('CSR SỢI ĐÔI 1350'), findsOneWidget);

    // Nút thu gọn thanh lọc để xem nhiều dòng hơn
    expect(find.byKey(const ValueKey('speed_filter_machine')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('speed_toggle_filter_bar')));
    await tester.pump(const Duration(milliseconds: 150));
    expect(find.byKey(const ValueKey('speed_filter_machine')), findsNothing);
  });

  testWidgets('SpeedTableScreen chạm vào mã hàng có thể Lọc ngay theo Máy đó',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final now = DateTime(2026, 8, 20);
    final dataset = SpeedDataset(
      sourceFileName: 'loc_may.xlsx',
      importedAt: now,
      sheets: const [SpeedSheetSummary(name: 'tốc độ', rowCount: 2)],
      entries: [
        SpeedEntry(
          id: 'm3',
          sheetName: 'tốc độ',
          year: 2026,
          month: '8',
          day: '20',
          rowOrder: 2,
          machine: '3',
          productCode: 'D86CSR10-M3',
          speed: '1350',
          updatedAt: now,
        ),
        SpeedEntry(
          id: 'm8',
          sheetName: 'tốc độ',
          year: 2026,
          month: '8',
          day: '20',
          rowOrder: 1,
          machine: '8',
          productCode: 'D83JC50-M8',
          speed: '1400',
          updatedAt: now,
        ),
      ],
    );

    await tester.pumpWidget(
      MaterialApp(home: SpeedTableScreen(initialDataset: dataset)),
    );
    await tester.pump(const Duration(milliseconds: 150));
    expect(find.text('Hiển thị 2 / 2 mã'), findsOneWidget);

    await tester.tap(find.text('D86CSR10-M3'));
    await tester.pumpAndSettle();
    expect(find.text('Lọc Máy 3'), findsOneWidget);

    await tester.tap(find.text('Lọc Máy 3'));
    await tester.pumpAndSettle();
    expect(find.text('Hiển thị 1 / 2 mã'), findsOneWidget);
    expect(find.text('D86CSR10-M3'), findsOneWidget);
    expect(find.text('D83JC50-M8'), findsNothing);
  });

  testWidgets('TechnologyDetailScreen có nút Đối chiếu AI và AiChatScreen đối chiếu ra sai lệch',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    AiSettingsStorage.instance.setMemoryStoreForTest(
      enabled: true,
      initial: const AiSettings(
        apiKey: 'AIzaTestWidgetKey',
        model: AiSettings.defaultModel,
      ),
    );
    AiChatStorage.instance.setMemoryStoreForTest(enabled: true, initial: []);
    GeminiVisionService.instance.onReadFileBytesOverride =
        (_) async => Uint8List.fromList([1, 2, 3, 4]);
    GeminiVisionService.instance.onPostOverride = (_, __, ___) async => (
      statusCode: 200,
      body: jsonEncode({
        'candidates': [
          {
            'content': {
              'parts': [
                {
                  'text':
                      'KẾT LUẬN NHANH: CÓ SAI LỆCH\n- Tốc độ: Chuẩn = 1350 | Thực tế = 1300 -> Lệch\nCẦN CHỈNH LẠI: Tăng tốc độ máy lên 1350.',
                },
              ],
            },
          },
        ],
      }),
    );

    addTearDown(() {
      AiSettingsStorage.instance.setMemoryStoreForTest(enabled: false);
      AiChatStorage.instance.setMemoryStoreForTest(enabled: false);
      GeminiVisionService.instance.onReadFileBytesOverride = null;
      GeminiVisionService.instance.onPostOverride = null;
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final tech = TechnologyItem(
      id: 'tech_uster',
      name: 'USTER Ne 20',
      note: 'Tốc độ chuẩn 1350',
      tag: 'USTER / KCS',
      imageFileNames: const ['ref_1.jpg'],
      createdAt: DateTime(2026, 8, 20),
      updatedAt: DateTime(2026, 8, 20),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: TechnologyDetailScreen(
          item: tech,
          imagesDir: Directory.systemTemp,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 150));

    expect(find.text('Đối chiếu ảnh máy bằng AI'), findsOneWidget);

    await tester.pumpWidget(
      MaterialApp(
        home: AiChatScreen(
          initialTechnology: tech,
          initialTechImagesDir: Directory.systemTemp,
          initialAvailableTechnologies: [tech],
          initialPendingSetupPaths: const ['setup_machine.jpg'],
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 150));

    expect(find.text('Mẫu chuẩn: USTER Ne 20'), findsOneWidget);
    expect(find.text('✓ Ảnh chuẩn 1'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('ai_send_button')));
    await tester.pumpAndSettle();

    expect(find.text('Có sai lệch'), findsOneWidget);
    expect(
      find.textContaining('Tăng tốc độ máy lên 1350'),
      findsOneWidget,
    );
  });

  testWidgets('AiChatScreen tự kết nối key đóng gói sẵn và chat thẳng không hỏi key',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    AiSettingsStorage.instance.setBundledKeyForTest('AQ.WidgetBundledKey');
    AiSettingsStorage.instance.setMemoryStoreForTest(
      enabled: true,
      initial: const AiSettings(),
    );
    AiChatStorage.instance.setMemoryStoreForTest(enabled: true, initial: []);
    String? sentHeaderKey;
    GeminiVisionService.instance.onReadFileBytesOverride =
        (_) async => Uint8List.fromList([1, 2, 3, 4]);
    GeminiVisionService.instance.onPostOverride = (_, headers, __) async {
      sentHeaderKey = headers['x-goog-api-key'];
      return (
        statusCode: 200,
        body: jsonEncode({
          'candidates': [
            {
              'content': {
                'parts': [
                  {
                    'text':
                        'KẾT LUẬN NHANH: KHỚP\nThông số máy đạt chuẩn.',
                  },
                ],
              },
            },
          ],
        }),
      );
    };

    addTearDown(() {
      AiSettingsStorage.instance.setBundledKeyForTest(null);
      AiSettingsStorage.instance.setMemoryStoreForTest(enabled: false);
      AiChatStorage.instance.setMemoryStoreForTest(enabled: false);
      GeminiVisionService.instance.onReadFileBytesOverride = null;
      GeminiVisionService.instance.onPostOverride = null;
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      const MaterialApp(
        home: AiChatScreen(
          initialAvailableTechnologies: [],
          initialPendingSetupPaths: ['setup_live.jpg'],
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 150));

    // Không hiện bảng đòi nhập API Key
    expect(find.text('Cài đặt Gemini API Key để dùng AI'), findsNothing);
    expect(find.text('Nhập Gemini API Key'), findsNothing);

    // Gửi trực tiếp được ngay
    await tester.tap(find.byKey(const ValueKey('ai_send_button')));
    await tester.pumpAndSettle();

    expect(sentHeaderKey, 'AQ.WidgetBundledKey');
    expect(find.text('Khớp'), findsOneWidget);

    // Gõ chữ và nhấn phím Enter trên máy tính gửi được ngay
    await tester.tap(find.byKey(const ValueKey('ai_input_field')));
    await tester.enterText(
      find.byKey(const ValueKey('ai_input_field')),
      'Kiểm tra nhanh chỉ số 39.2',
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();

    expect(find.text('Kiểm tra nhanh chỉ số 39.2'), findsOneWidget);
    expect(find.text('Khớp'), findsNWidgets(2));
  });

  testWidgets('AiChatScreen tự động lưu lịch sử chat, khôi phục lại và chuyển giữa các đoạn chat',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    AiSettingsStorage.instance.setBundledKeyForTest('AQ.HistoryKey');
    AiSettingsStorage.instance.setMemoryStoreForTest(
      enabled: true,
      initial: const AiSettings(),
    );
    AiChatStorage.instance.setMemoryStoreForTest(enabled: true, initial: []);
    GeminiVisionService.instance.onPostOverride = (_, __, ___) async => (
      statusCode: 200,
      body: jsonEncode({
        'candidates': [
          {
            'content': {
              'parts': [
                {'text': 'Hiệu số sợi của chỉ số 39.2 là 14.9.'},
              ],
            },
          },
        ],
      }),
    );

    addTearDown(() {
      AiSettingsStorage.instance.setBundledKeyForTest(null);
      AiSettingsStorage.instance.setMemoryStoreForTest(enabled: false);
      AiChatStorage.instance.setMemoryStoreForTest(enabled: false);
      GeminiVisionService.instance.onPostOverride = null;
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    // Phiên 1: mở chat, nhắn 1 tin -> tự lưu vào AiChatStorage
    await tester.pumpWidget(
      const MaterialApp(
        home: AiChatScreen(initialAvailableTechnologies: []),
      ),
    );
    await tester.pump(const Duration(milliseconds: 150));

    await tester.tap(find.byKey(const ValueKey('ai_input_field')));
    await tester.enterText(
      find.byKey(const ValueKey('ai_input_field')),
      'Tính hiệu số 39.2',
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();

    expect(find.text('Hiệu số sợi của chỉ số 39.2 là 14.9.'), findsOneWidget);

    // Đóng màn hình rồi mở lại -> tự động khôi phục lại nguyên cuộc trò chuyện
    await tester.pumpWidget(const MaterialApp(home: SizedBox()));
    await tester.pumpWidget(
      const MaterialApp(
        home: AiChatScreen(initialAvailableTechnologies: []),
      ),
    );
    await tester.pump(const Duration(milliseconds: 150));

    expect(find.text('Tính hiệu số 39.2'), findsOneWidget);
    expect(find.text('Hiệu số sợi của chỉ số 39.2 là 14.9.'), findsOneWidget);

    // Mở Lịch sử chat -> thấy phiên đã lưu, có thể bấm Chat mới mà lịch sử cũ vẫn còn
    await tester.tap(find.byKey(const ValueKey('ai_history_button')));
    await tester.pumpAndSettle();
    expect(find.text('Lịch sử chat AI (1)'), findsOneWidget);
    expect(find.text('Đang mở'), findsOneWidget);

    await tester.tap(find.text('Chat mới'));
    await tester.pumpAndSettle();
    expect(find.text('Tính hiệu số 39.2'), findsNothing);

    // Mở lại Lịch sử chat và chạm lại đoạn chat cũ -> khôi phục đầy đủ
    await tester.tap(find.byKey(const ValueKey('ai_history_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tính hiệu số 39.2').first);
    await tester.pumpAndSettle();
    expect(find.text('Hiệu số sợi của chỉ số 39.2 là 14.9.'), findsOneWidget);
  });

  testWidgets('Trang chủ tổng kết máy đã kiểm trong ngày và mở tab Kiểm máy',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final now = DateTime.now();
    AiChatSession session(String id, String machine, String conclusion, int s) {
      final messages = [
        AiChatMessage(
          id: id,
          isUser: false,
          text: 'KẾT LUẬN NHANH: $conclusion',
          timestamp: now,
        ),
      ];
      return AiChatSession(
        id: id,
        title: machine,
        machineLabel: machine,
        verdict: AiSessionVerdict.fromAiText(messages.first.text),
        createdAt: now,
        updatedAt: DateTime(now.year, now.month, now.day, 0, 0, s),
        messages: messages,
      );
    }

    AiSettingsStorage.instance.setMemoryStoreForTest(
      enabled: true,
      initial: const AiSettings(apiKey: 'AIzaHomeTest'),
    );
    AiChatStorage.instance.setMemoryStoreForTest(
      enabled: true,
      initial: [
        session('a', 'Máy 5', 'CÓ SAI LỆCH', 1),
        session('b', 'Máy 5', 'KHỚP', 2), // kiểm lại đã khớp
        session('c', 'Máy 7', 'CÓ SAI LỆCH', 3),
        session('d', 'Máy 8', 'CHƯA ĐỦ RÕ ĐỂ ĐỌC', 4),
      ],
    );
    addTearDown(() {
      AiSettingsStorage.instance.setMemoryStoreForTest(enabled: false);
      AiChatStorage.instance.setMemoryStoreForTest(enabled: false);
    });

    final summary = ShiftSummary.of(
      await AiChatStorage.instance.loadAllSessions(),
      now,
    );
    expect(
      (summary.matched, summary.mismatch, summary.unclear),
      (1, 1, 1),
    );
    expect(const ShiftSummary().headline, contains('chưa'));

    await tester.pumpWidget(const MaterialApp(home: HomeScreen()));
    await settle(tester);
    await tapDock(tester, 'Kiểm máy');
    await settle(tester);
    expect(find.byKey(const ValueKey('ai_input_field')), findsOneWidget);
    expect(find.byKey(const ValueKey('slot_order_photo')), findsNothing);
  });

  testWidgets('AiChatScreen gửi chung nhiều ảnh, AI tự nhận loại ảnh',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    AiSettingsStorage.instance.setBundledKeyForTest('AQ.OrderCheckKey');
    AiSettingsStorage.instance.setMemoryStoreForTest(
      enabled: true,
      initial: const AiSettings(),
    );
    AiChatStorage.instance.setMemoryStoreForTest(enabled: true, initial: []);
    Map<String, dynamic>? capturedJson;
    GeminiVisionService.instance.onReadFileBytesOverride =
        (_) async => Uint8List.fromList([1, 2, 3, 4]);
    GeminiVisionService.instance.onPostOverride = (_, __, body) async {
      capturedJson = jsonDecode(body) as Map<String, dynamic>;
      return (
        statusCode: 200,
        body: jsonEncode({
          'candidates': [
            {
              'content': {
                'parts': [
                  {
                    'text':
                        'KẾT LUẬN NHANH: KHỚP\n- Số máy: 5 (đồng bộ Đơn, Trên, Dưới)\n- Dải cọc 1-30: Khớp',
                  },
                ],
              },
            },
          ],
        }),
      );
    };

    addTearDown(() {
      AiSettingsStorage.instance.setBundledKeyForTest(null);
      AiSettingsStorage.instance.setMemoryStoreForTest(enabled: false);
      AiChatStorage.instance.setMemoryStoreForTest(enabled: false);
      GeminiVisionService.instance.onReadFileBytesOverride = null;
      GeminiVisionService.instance.onPostOverride = null;
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      const MaterialApp(
        home: AiChatScreen(
          initialAvailableTechnologies: [],
          initialPendingSetupPaths: ['a.jpg', 'b.jpg', 'c.jpg'],
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 150));

    expect(find.text('3 ảnh, bấm gửi để AI tự xem'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('ai_send_button')));
    await tester.pumpAndSettle();

    expect(find.text('Xem và kiểm tra 3 ảnh vừa gửi.'), findsOneWidget);
    expect(find.text('Khớp'), findsOneWidget);

    final parts = ((capturedJson?['contents'] as List).first as Map)['parts']
        as List;
    // Prompt text + 3 cặp [nhãn text, inline_data] + lời nhắc cọc 1–1 = 8 parts
    expect(parts.length, 8);
    expect((parts.last as Map)['text'], GeminiVisionService.idleRowsReminder);
    for (final (i, part) in [1, 3, 5].indexed) {
      expect((parts[part] as Map)['text'], '[ẢNH CHỤP #${i + 1}]');
    }
    expect(
      jsonEncode(capturedJson!['systemInstruction']),
      contains('TỰ NHẬN DIỆN TỪNG ẢNH'),
    );
  });

  testWidgets('AiResponseView làm sạch Markdown, Lịch sử chat có Chốt ca theo Máy & Menu đổi nền Sáng/Tối',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;

    final now = DateTime.now();
    AiSettingsStorage.instance.setBundledKeyForTest('AQ.ShiftReviewKey');
    AiSettingsStorage.instance.setMemoryStoreForTest(
      enabled: true,
      initial: const AiSettings(),
    );
    AiChatStorage.instance.setMemoryStoreForTest(
      enabled: true,
      initial: [
        AiChatSession(
          id: 'shift_5',
          title: 'Kiểm tra Máy 5',
          machineLabel: 'Máy 5',
          verdict: AiSessionVerdict.matched,
          createdAt: now,
          updatedAt: now,
          messages: [
            AiChatMessage(
              id: 'm1',
              isUser: true,
              text: 'Đối chiếu Máy 5',
              timestamp: now,
            ),
            AiChatMessage(
              id: 'm2',
              isUser: false,
              text:
                  '- **KẾT LUẬN NHANH**: `KHỚP`\n- **Dải 1-30**: `D86CSR10` -> Khớp',
              timestamp: now,
            ),
          ],
        ),
      ],
    );

    AppPreferencesStorage.instance.setMemoryStoreForTest(
      enabled: true,
      initial: ThemeMode.system,
    );
    addTearDown(() {
      AppPreferencesStorage.instance.setMemoryStoreForTest(enabled: false);
      AiSettingsStorage.instance.setBundledKeyForTest(null);
      AiSettingsStorage.instance.setMemoryStoreForTest(enabled: false);
      AiChatStorage.instance.setMemoryStoreForTest(enabled: false);
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    // Kiểm tra đổi Sáng/Tối trên HomeScreen
    await tester.pumpWidget(const DetApp(showSplash: false));
    await tester.pump(const Duration(milliseconds: 200));
    expect(
      AppPreferencesStorage.instance.themeModeNotifier.value,
      ThemeMode.system,
    );
    await tester.tap(find.byKey(const ValueKey('settings_button')));
    await settle(tester);
    await tester.tap(find.text('Nền Sáng'));
    await settle(tester);
    expect(
      AppPreferencesStorage.instance.themeModeNotifier.value,
      ThemeMode.light,
    );

    // Mở AiChatScreen kiểm tra AiResponseView bỏ ký tự thô ** / ` và Lịch sử Chốt ca
    await tester.pumpWidget(
      const MaterialApp(
        home: AiChatScreen(initialAvailableTechnologies: []),
      ),
    );
    await tester.pump(const Duration(milliseconds: 150));

    expect(find.byType(AiResponseView), findsOneWidget);
    expect(find.textContaining('KẾT LUẬN NHANH: KHỚP'), findsOneWidget);
    expect(find.textContaining('**'), findsNothing);

    await tester.tap(find.byKey(const ValueKey('ai_history_button')));
    await settle(tester);
    expect(find.textContaining('Chốt ca hôm nay: 1 lượt • 1 Khớp'), findsOneWidget);
    expect(find.text('Máy 5 KHỚP'), findsOneWidget);
  });

  testWidgets('Giao diện mặc định Xanh Coban và Cài đặt đổi được giữa 4 tông màu không tràn',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;

    AppPreferencesStorage.instance.setMemoryStoreForTest(
      enabled: true,
      initial: ThemeMode.system,
      initialPalette: AppColorPalette.arcticMint,
    );
    addTearDown(() {
      AppPreferencesStorage.instance.setMemoryStoreForTest(enabled: false);
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(const DetApp(showSplash: false));
    await tester.pump(const Duration(milliseconds: 250));

    expect(AppTheme.currentPalette, AppColorPalette.arcticMint);
    expect(tester.takeException(), isNull);

    await tester.tap(find.byKey(const ValueKey('settings_button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));

    expect(find.text('Sao lưu & khôi phục'), findsOneWidget);
    expect(find.text('Xanh Coban'), findsOneWidget);
    expect(find.text('Xanh Biển'), findsOneWidget);
    expect(find.text('Tím Pha Lê'), findsOneWidget);
    expect(find.text('Xám Thép'), findsOneWidget);

    await tester.tap(find.text('Xanh Biển'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(AppTheme.currentPalette, AppColorPalette.skyBlue);
    expect(
      AppPreferencesStorage.instance.paletteNotifier.value,
      AppColorPalette.skyBlue,
    );

    await tester.tap(find.text('Tím Pha Lê'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(AppTheme.currentPalette, AppColorPalette.auroraLavender);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Mở công thức Tính hiệu số sợi lõi (12, 40D, bội số 2.5) và tra Bảng 40D/70D',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;

    AppPreferencesStorage.instance.setMemoryStoreForTest(
      enabled: true,
      initial: ThemeMode.light,
      initialPalette: AppColorPalette.arcticMint,
    );
    addTearDown(() {
      AppPreferencesStorage.instance.setMemoryStoreForTest(enabled: false);
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await openFormula(tester, FormulaDefinition.coreYarnFactorId);

    await tester.enterText(
      find.byKey(const ValueKey('core_count_field')),
      '12',
    );
    await tester.enterText(
      find.byKey(const ValueKey('core_denier_field')),
      '40',
    );
    await tester.enterText(
      find.byKey(const ValueKey('core_draft_field')),
      '2.5',
    );
    await tester.pump(const Duration(milliseconds: 250));

    await tester.drag(find.byType(ListView).first, const Offset(0, -320));
    await tester.pump(const Duration(milliseconds: 200));

    expect(formulaResult(tester), '50.4');
    expect(find.text('4.653'), findsOneWidget);
    expect(find.text('1.8'), findsOneWidget);
    expect(find.text('48.6'), findsOneWidget);
    expect(find.text('10.82'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Mở bảng tra Bội số lõi 40D / 70D (Sheet2) và chọn 1 dòng 70D -> 3.50
    await tester.drag(find.byType(ListView).first, const Offset(0, 320));
    await tester.pump(const Duration(milliseconds: 200));
    final tableBtn = find.byKey(const ValueKey('core_draft_table_button'));
    await tester.ensureVisible(tableBtn);
    await tester.tap(tableBtn);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));

    expect(find.text('Bảng tra Bội số lõi (40D & 70D)'), findsOneWidget);
    await tester.tap(find.text('Lõi 70D (Hệ số 21)'));
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('18.0'), findsOneWidget);
    expect(find.text('3.50'), findsOneWidget);

    await tester.tap(find.text('18.0'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    // Trọng lượng lõi đổi sang 70D và Bội số lõi đổi sang 3.50 -> tính lại tự động
    await tester.drag(find.byType(ListView).first, const Offset(0, -320));
    await tester.pump(const Duration(milliseconds: 200));
    expect(formulaResult(tester), '50.8');
    expect(find.text('4.697'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('AiChatScreen gửi lại khi đổi ảnh chuẩn và không nạp nhầm phiên cũ lúc có Đơn chờ',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;

    final existingSession = AiChatSession(
      id: 'old_unrelated_session',
      title: 'Phiên cũ không liên quan',
      createdAt: DateTime(2026, 12, 18),
      updatedAt: DateTime(2026, 12, 18),
      messages: [
        AiChatMessage(
          id: 'old_u',
          isUser: true,
          text: 'Nội dung phiên cũ không được phép hiện',
          timestamp: DateTime(2026, 12, 18),
        ),
      ],
    );
    AiSettingsStorage.instance.setBundledKeyForTest('AQ.RefSwitchTest');
    AiSettingsStorage.instance.setMemoryStoreForTest(
      enabled: true,
      initial: const AiSettings(),
    );
    AiChatStorage.instance.setMemoryStoreForTest(
      enabled: true,
      initial: [existingSession],
    );

    final sentBodies = <Map<String, dynamic>>[];
    GeminiVisionService.instance.onReadFileBytesOverride =
        (_) async => Uint8List.fromList([1, 2, 3, 4]);
    GeminiVisionService.instance.onPostOverride = (_, __, body) async {
      sentBodies.add(jsonDecode(body) as Map<String, dynamic>);
      return (
        statusCode: 200,
        body: jsonEncode({
          'candidates': [
            {
              'content': {
                'parts': [
                  {'text': 'KẾT LUẬN NHANH: KHỚP'},
                ],
              },
            },
          ],
        }),
      );
    };

    addTearDown(() {
      AiSettingsStorage.instance.setBundledKeyForTest(null);
      AiSettingsStorage.instance.setMemoryStoreForTest(enabled: false);
      AiChatStorage.instance.setMemoryStoreForTest(enabled: false);
      GeminiVisionService.instance.onReadFileBytesOverride = null;
      GeminiVisionService.instance.onPostOverride = null;
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final tech = TechnologyItem(
      id: 'tech_4imgs',
      name: 'CSR 40',
      note: '4 ảnh chuẩn',
      imageFileNames: const ['ref1.jpg', 'ref2.jpg', 'ref3.jpg', 'ref4.jpg'],
      createdAt: DateTime(2026, 12, 19),
      updatedAt: DateTime(2026, 12, 19),
    );

    await tester.pumpWidget(
      const MaterialApp(
        home: AiChatScreen(
          key: ValueKey('ai_chat_pending_order'),
          initialAvailableTechnologies: [],
          initialPendingSetupPaths: ['order_check.jpg'],
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('Nội dung phiên cũ không được phép hiện'), findsNothing);

    await tester.pumpWidget(
      MaterialApp(
        home: AiChatScreen(
          key: const ValueKey('ai_chat_ref_switch'),
          initialTechnology: tech,
          initialTechImagesDir: Directory.systemTemp,
          initialAvailableTechnologies: [tech],
          initialPendingSetupPaths: const ['order_new.jpg'],
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('Ảnh chuẩn 4'), findsOneWidget);

    // Lượt 1: gửi mặc định (3 ảnh chuẩn + 1 ảnh Đơn)
    await tester.tap(find.byKey(const ValueKey('ai_send_button')));
    await tester.pumpAndSettle();
    expect(sentBodies.length, 1);

    // Tích thêm Ảnh chuẩn 4 rồi hỏi tiếp -> gửi lại bộ ảnh chuẩn đã cập nhật (4 ảnh)
    await tester.tap(find.text('Ảnh chuẩn 4'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('✓ Ảnh chuẩn 4'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('ai_input_field')));
    await tester.enterText(
      find.byKey(const ValueKey('ai_input_field')),
      'Kiểm tra thêm ảnh chuẩn 4',
    );
    await tester.tap(find.byKey(const ValueKey('ai_send_button')));
    await tester.pumpAndSettle();

    expect(sentBodies.length, 2);
    final turn2Contents = sentBodies.last['contents'] as List;
    final turn2UserParts = (turn2Contents.last as Map)['parts'] as List;
    expect(
      turn2UserParts.any(
        (p) => p is Map && (p['text']?.toString().contains('Ảnh 4') ?? false),
      ),
      isTrue,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('SpeedTableScreen giữ nguyên focus bàn phím khi gõ ký tự đầu, gõ tiếp và xóa tìm kiếm',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final now = DateTime(2026, 12, 20);
    final entries = List.generate(
      300,
      (i) => SpeedEntry(
        id: 'row_$i',
        sheetName: 'tốc độ',
        year: 2026,
        month: '12',
        day: '${(i % 20) + 1}',
        rowOrder: i + 1,
        machine: '${(i % 10) + 1}',
        productCode: i == 0 ? 'D83CSR10-TEST' : 'A55JC50-$i',
        speed: '1350',
        updatedAt: now,
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: SpeedTableScreen(
          initialDataset: SpeedDataset(
            sourceFileName: 'bang_toc_do_lon.xlsx',
            importedAt: now,
            sheets: const [
              SpeedSheetSummary(
                name: 'tốc độ',
                bannerNote: 'Lưu ý tốc độ chuẩn',
                rowCount: 300,
              ),
            ],
            entries: entries,
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));

    final fieldFinder = find.byKey(const ValueKey('speed_search_field'));
    expect(find.text('Nguồn: bang_toc_do_lon.xlsx'), findsOneWidget);

    await tester.tap(fieldFinder);
    await tester.pump();
    FocusNode activeFocus() =>
        tester.widget<TextField>(fieldFinder).focusNode!;
    expect(activeFocus().hasFocus, isTrue);

    // Gõ ký tự đầu tiên -> thanh Nguồn ẩn đi nhưng TextField phải giữ nguyên focus (không đóng bàn phím)
    tester.testTextInput.enterText('d');
    await tester.pump(const Duration(milliseconds: 120));
    expect(find.text('Nguồn: bang_toc_do_lon.xlsx'), findsNothing);
    expect(activeFocus().hasFocus, isTrue);

    // Gõ tiếp nhiều ký tự -> vẫn giữ nguyên focus và lọc đúng kết quả
    tester.testTextInput.enterText('d83');
    await tester.pump(const Duration(milliseconds: 120));
    expect(activeFocus().hasFocus, isTrue);
    expect(find.text('D83CSR10-TEST'), findsOneWidget);

    // Xóa tìm kiếm -> thanh Nguồn hiện lại nhưng vẫn giữ focus để gõ từ mới ngay
    tester.testTextInput.enterText('');
    await tester.pump(const Duration(milliseconds: 120));
    expect(find.text('Nguồn: bang_toc_do_lon.xlsx'), findsOneWidget);
    expect(activeFocus().hasFocus, isTrue);
  });

  test('SpindleRangeCheck tách dòng so sánh dải cọc của AI', () {
    final ok = SpindleRangeCheck.tryParse(
      '- **1–24**: Đơn (`Sau đổi`) = D86CSR10 | Màn hình (Trên) = D86_CSR10 -> Hợp lệ do lách luật',
    )!;
    expect((ok.range, ok.order, ok.machine), ('1–24', 'D86CSR10', 'D86_CSR10'));
    expect(ok.isMatch, isTrue);

    SpindleRangeCheck row(String verdict) => SpindleRangeCheck.tryParse(
          'Dải cọc 25-60: Đơn = JC50 | Màn hình = JC40 -> $verdict',
        )!;
    expect(row('Lệch mã bài').isMatch, isFalse);
    expect(row('Không khớp').isMatch, isFalse);
    expect(row('Khớp, không lệch').isMatch, isTrue);
    expect(row('Ảnh mờ, cần chụp lại').isMatch, isNull);
    expect(SpindleRangeCheck.tryParse('- Dải cọc 1-30: Khớp'), isNull);
  });

  testWidgets('Bàn phím ở ô tìm tốc độ đóng được bằng nút Xong, kéo danh sách và chạm ra ngoài',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    tester.view.padding = const FakeViewPadding(top: 47, bottom: 34);
    SpeedStorage.instance.setMemoryStoreForTest(enabled: true);
    await SpeedStorage.instance.saveDataset(
      SpeedDataset(
        entries: [
          for (var i = 0; i < 40; i++)
            SpeedEntry(
              id: 'k$i',
              sheetName: 'tốc độ',
              rowOrder: i,
              machine: '${i + 1}',
              productCode: 'MA-$i',
              speed: '1350',
              updatedAt: DateTime(2026),
            ),
        ],
      ),
    );
    addTearDown(() {
      SpeedStorage.instance.setMemoryStoreForTest(enabled: false);
      tester.view.reset();
    });

    await tester.pumpWidget(const DetApp(showSplash: false));
    await settle(tester);
    await tapDock(tester, 'Tốc độ');
    await settle(tester);

    final field = find.byKey(const ValueKey('speed_search_field'));
    final done = find.byKey(const ValueKey('keyboard_done_button'));
    final dockHome = find.descendant(
      of: find.byType(IosBottomDock),
      matching: find.text('Trang chủ'),
    );
    bool focused() => tester.widget<TextField>(field).focusNode!.hasFocus;
    // Giả lập iOS: bàn phím hiện/ẩn theo focus.
    Future<void> syncKeyboard() async {
      await tester.pump();
      tester.view.viewInsets = focused()
          ? const FakeViewPadding(bottom: 336)
          : FakeViewPadding.zero;
      await settle(tester);
    }

    Future<void> openKeyboard() async {
      await tester.tap(field);
      await syncKeyboard();
      expect(focused(), isTrue);
      expect(done.hitTestable(), findsOneWidget);
    }

    expect(done, findsNothing);
    await openKeyboard();
    await tester.tap(done);
    await syncKeyboard();
    expect(focused(), isFalse);
    expect(done, findsNothing);

    await openKeyboard();
    await tester.drag(find.byType(ListView).last, const Offset(0, -60));
    await syncKeyboard();
    expect(focused(), isFalse);

    await openKeyboard();
    await tester.tapAt(const Offset(150, 75)); // chạm vùng tiêu đề
    await syncKeyboard();
    expect(focused(), isFalse);

    // Mở chi tiết một dòng rồi đóng lại thì bàn phím không tự bật lên
    await tester.enterText(field, 'ma-17');
    await syncKeyboard();
    await tester.tap(find.text('MA-17'));
    await syncKeyboard();
    expect(find.text('CHI TIẾT MÃ HÀNG'), findsOneWidget);
    await tester.tapAt(const Offset(195, 20));
    await syncKeyboard();
    expect(find.text('CHI TIẾT MÃ HÀNG'), findsNothing);
    expect(focused(), isFalse);

    // Đóng bàn phím xong chuyển được sang tab khác
    await tester.tap(dockHome);
    await settle(tester);
    expect(find.text('Đã kiểm hôm nay').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Nút Kiểm máy ở Trang chủ mở đúng tab và bộ màu cũ về Xanh Coban',
      (tester) async {
    expect(AppColorPalette.fromRaw('sunsetCopper'), AppColorPalette.arcticMint);
    await tester.pumpWidget(const DetApp(showSplash: false));
    await tester.pump(const Duration(milliseconds: 250));
    await tester.tap(find.byKey(const ValueKey('start_check_button')));
    await settle(tester);
    expect(
      tester.widget<IosBottomDock>(find.byType(IosBottomDock)).selectedIndex,
      2,
    );
  });

  testWidgets('Nút quay lại của Android về Trang chủ trước khi thoát app',
      (tester) async {
    await tester.pumpWidget(const DetApp(showSplash: false));
    await tester.pump(const Duration(milliseconds: 250));
    int tab() => tester
        .widget<IosBottomDock>(find.byType(IosBottomDock))
        .selectedIndex;
    await tester.tap(find.byKey(const ValueKey('start_check_button')));
    await settle(tester);
    expect(tab(), 2);

    await tester.binding.handlePopRoute();
    await settle(tester);
    expect(tab(), 0);
    expect(
      tester.widget<PopScope<Object?>>(find.byType(PopScope<Object?>)).canPop,
      isTrue,
    );
  });
}
