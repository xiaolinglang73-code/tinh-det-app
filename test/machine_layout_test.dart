import 'package:det_app/models/clearer_tech.dart';
import 'package:det_app/models/machine_panels.dart';
import 'package:det_app/screens/clearer_tech_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Số liệu theo ảnh máy Loepfe, Nhóm mẫu > F70JC32-CFA0-KB > Tổng quan.
ClearerSheet _loepfe() {
  final columns = <ClearerColumn>[];
  final values = <int, String>{};
  void add(String group, Map<String, String> cells) {
    cells.forEach((name, value) {
      values[columns.length] = value;
      columns.add(ClearerColumn(group: group, name: name));
    });
  }

  add('Cài đặt kênh', {
    'N': '3.2', 'DS': '1.63', 'LS': '1.3', 'DL': '1.17', //
    'LL': '20', 'D': '14%', 'L': '10',
  });
  add('Mối nối', {
    'N': '3', 'DS': '1.6', 'LS': '1.2', 'DL': '1.16', //
    'LL': '12', 'D': '14%', 'L': '10', 'Cắt sợi trên': '1.4',
  });
  add('Sai chỉ số', {
    'Đường kính +': '6.5%', 'Đường kính −': '-6.5%', 'Chiều dài': '40', //
  });
  add('SFI/D', {'Tham chiếu': '80', 'Giới hạn +': '14%'});
  add('Cụm lỗi ngắn', {
    'Đường kính': '1.3', 'Chiều dài': '1.3', //
    'Chiều dài theo dõi': '25', 'Số lỗi': '45',
  });
  add('Phân cấp', {'Phân cấp kênh': '00000012234966540'});
  return ClearerSheet(
    name: '2026 络菲自络工艺',
    sourceFile: 'x',
    importedAt: DateTime(2026),
    columns: columns,
    items: [
      ClearerTech(
        row: 5,
        code: 'F70JC32-CFA0-KB',
        month: 12,
        count: '32',
        values: values,
      ),
    ],
  );
}

void main() {
  test('Loepfe viết tên, đơn vị và số lẻ như trên máy', () {
    final sheet = _loepfe();
    final panels = MachinePanels.of(sheet, sheet.items.single);
    final text = {
      for (final p in panels.all)
        p.title: [for (final r in p.rows) '${r.label} ${r.text}'],
    };
    expect(text['Kênh D'], [
      'N 3.2', 'DS 1.63', 'LS 1.3 cm', 'DL 1.17', //
      'LL 20 cm', '− D 14%', '− L 10 cm',
    ]);
    expect(text['Mối nối kênh']!.take(2), ['N 3.0', 'DS 1.60']);
    expect(text['Mối nối kênh']!.last, 'Sợi chập đôi 1.40');
    expect(text['Sai chỉ số'], [
      '+ Sai lệch 6.5%',
      '− Sai lệch 6.5%',
      'Chiều dài kiểm tra 40 m',
    ]);
    expect(text['SFI/D'], ['+ Giới hạn 14%', 'Chiều dài kiểm tra 80 m']);
    expect(text['Lỗi chu kỳ dày ngắn'], ['Đường kính 1.30', 'Chiều dài 1.3 cm']);
    // Mã phân lớp phải giữ nguyên số 0 ở đầu.
    expect(text['Cài đặt lớp'], ['Lớp D 00000012234966540']);
    expect(
      [for (final p in panels.overview.take(4)) p.title],
      ['Kênh D', 'Mối nối kênh', 'Sai chỉ số', 'Sai chỉ số ngắn'],
    );
  });

  testWidgets('xem ngang như máy, đổi đời máy, đóng thì về trang chi tiết',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: ClearerTechScreen(initialLibrary: ClearerLibrary([_loepfe()])),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('F70JC32-CFA0-KB'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('tech_machine_view')));
    await tester.pumpAndSettle();

    // Nội dung đã xoay: trên máy khung Kênh D nằm trước khung Mối nối.
    double along(String title) => tester.getCenter(find.text(title)).dy;
    expect(along('Kênh D'), lessThan(along('Mối nối kênh')));
    expect(along('Mối nối kênh'), lessThan(along('Sai chỉ số')));
    await tester.tap(find.text('Zenit'));
    await tester.pumpAndSettle();
    expect(along('Mối nối kênh'), greaterThan(along('SFI/D')));

    await tester.tap(find.byTooltip('Đóng'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('tech_machine_view')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
