import 'package:det_app/app.dart';
import 'package:det_app/widgets/app_logo.dart';
import 'package:det_app/widgets/modern_controls.dart';
import 'package:det_app/widgets/standard_yarn_table_card.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('Màn hình mở app hiển thị Logo TÍNH DỆT và chuyển vào Menu',
      (WidgetTester tester) async {
    await tester.pumpWidget(const DetApp(showSplash: true));

    expect(find.byType(AppLogo), findsOneWidget);
    expect(find.text('TÍNH DỆT'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 1700));
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('Danh mục công thức'), findsOneWidget);
    expect(find.text('Tính hiệu số sợi'), findsOneWidget);
    expect(find.text('Tính độ ẩm sấy'), findsOneWidget);

    await tester.drag(find.byType(CustomScrollView), const Offset(0, -900));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('Công nghệ ảnh'), findsOneWidget);
  });

  testWidgets('Từ Menu mở công thức Tính hiệu số sợi và tính 583.1 / 39.2 = 14.9',
      (WidgetTester tester) async {
    await tester.pumpWidget(const DetApp(showSplash: false));
    await tester.pump(const Duration(milliseconds: 200));

    // Bấm vào công thức "Tính hiệu số sợi" trên Menu
    await tester.tap(find.text('Tính hiệu số sợi'));
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('Công thức dệt'), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, '39.2');
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('14.9'), findsOneWidget);
  });

  testWidgets('Chuyển sang tab Ghi chú hiển thị màn hình Ghi chú xưởng dệt',
      (WidgetTester tester) async {
    await tester.pumpWidget(const DetApp(showSplash: false));
    await tester.pump(const Duration(milliseconds: 200));

    await tester.tap(
      find.descendant(
        of: find.byType(IosBottomDock),
        matching: find.text('Ghi chú'),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Ghi chú xưởng dệt'), findsOneWidget);
  });

  testWidgets('Từ Menu mở công thức Tính độ ẩm sấy và tính (108.5 - 100) / 100 * 100 = 8.5%',
      (WidgetTester tester) async {
    await tester.pumpWidget(const DetApp(showSplash: false));
    await tester.pump(const Duration(milliseconds: 200));

    await tester.tap(find.text('Tính độ ẩm sấy'));
    await tester.pump(const Duration(milliseconds: 200));

    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), '108.5');
    await tester.enterText(fields.at(1), '100');
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('8.5%'), findsOneWidget);
  });

  testWidgets('Từ Menu mở Trọng lượng khô tiêu chuẩn và tính chỉ số 39.2 -> 1.373',
      (WidgetTester tester) async {
    await tester.pumpWidget(const DetApp(showSplash: false));
    await tester.pump(const Duration(milliseconds: 200));

    await tester.drag(find.byType(CustomScrollView), const Offset(0, -200));
    await tester.pump(const Duration(milliseconds: 200));

    await tester.tap(find.text('Trọng lượng khô tiêu chuẩn'));
    await tester.pump(const Duration(milliseconds: 200));

    await tester.enterText(find.byType(TextField).first, '39.2');
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('1.373'), findsOneWidget);
  });

  testWidgets('Từ Menu mở công thức Tính CVb (%) — 10 mẫu và nhập đủ 10 ô',
      (WidgetTester tester) async {
    await tester.pumpWidget(const DetApp(showSplash: false));
    await tester.pump(const Duration(milliseconds: 200));

    await tester.drag(find.byType(CustomScrollView), const Offset(0, -350));
    await tester.pump(const Duration(milliseconds: 200));

    await tester.tap(find.text('Tính CVb (%) — 10 mẫu'));
    await tester.pump(const Duration(milliseconds: 200));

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

    expect(find.text('1.76%'), findsOneWidget);
    expect(find.text('Đã nhập: 10 / 10 mẫu'), findsOneWidget);
  });

  testWidgets('Từ Menu mở bảng Công nghệ chạy lại lấy bông kết',
      (WidgetTester tester) async {
    await tester.pumpWidget(const DetApp(showSplash: false));
    await tester.pump(const Duration(milliseconds: 200));

    await tester.drag(find.byType(CustomScrollView), const Offset(0, -450));
    await tester.pump(const Duration(milliseconds: 200));

    await tester.tap(find.text('Công nghệ chạy lại lấy bông kết'));
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('NSL1'), findsOneWidget);
    expect(find.text('SFI/D'), findsOneWidget);
    expect(find.text('0.1%'), findsOneWidget);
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

    await tester.pumpWidget(const DetApp(showSplash: false));
    await tester.pump(const Duration(milliseconds: 200));

    await tester.drag(find.byType(CustomScrollView), const Offset(0, -600));
    await tester.pump(const Duration(milliseconds: 200));

    await tester.tap(find.text('Bảng tra Hiệu số & TL khô chuẩn'));
    await tester.pump(const Duration(milliseconds: 200));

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

    expect(find.text('Danh mục công thức'), findsOneWidget);
    expect(find.text('Tính hiệu số sợi'), findsOneWidget);
    expect(find.text('Tính độ ẩm sấy'), findsOneWidget);
    expect(find.byType(IosBottomDock), findsOneWidget);
  });

  testWidgets('Tab Công nghệ mở form Lưu công nghệ mới gọn đẹp có nút Mở Camera chụp',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const DetApp(showSplash: false));
    await tester.pump(const Duration(milliseconds: 250));

    await tester.tap(
      find.descendant(
        of: find.byType(IosBottomDock),
        matching: find.text('Công nghệ'),
      ),
    );
    await tester.pump(const Duration(milliseconds: 250));

    expect(find.text('Lưu CN'), findsOneWidget);
    await tester.tap(find.text('Lưu CN'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));

    expect(find.text('Lưu công nghệ mới'), findsOneWidget);
    expect(find.text('Mở Camera chụp'), findsOneWidget);
    expect(find.text('Chọn thư viện'), findsOneWidget);
    expect(find.text('Máy ống'), findsOneWidget);
  });
}
