import 'package:det_app/widgets/modern_controls.dart';
import 'package:det_app/widgets/motion.dart';
import 'package:det_app/theme/app_theme.dart';
import 'package:det_app/widgets/vivid.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _app(Widget child, {bool reduced = false}) => MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: reduced),
        child: Scaffold(body: child),
      ),
    );

void main() {
  testWidgets('số chạy từ giá trị cũ tới giá trị mới', (tester) async {
    await tester.pumpWidget(_app(const CountUpText(10)));
    await tester.pumpAndSettle();
    expect(find.text('10'), findsOneWidget);
    await tester.pumpWidget(_app(const CountUpText(20)));
    await tester.pump(const Duration(milliseconds: 60));
    final shown = int.parse(tester.widget<Text>(find.byType(Text)).data!);
    expect(shown, inInclusiveRange(10, 19));
    await tester.pumpAndSettle();
    expect(find.text('20'), findsOneWidget);
  });

  testWidgets('bật Giảm chuyển động thì hiện ngay, không có gì chạy lặp',
      (tester) async {
    await tester.pumpWidget(
      _app(
        reduced: true,
        Column(
          children: [
            const FadeSlideIn(order: 3, child: Text('khối')),
            const CountUpText(7),
            const ShuttleLoader(),
            IosBottomDock(selectedIndex: 2, onSelect: (_) {}),
          ],
        ),
      ),
    );
    await tester.pump();
    expect(find.text('7'), findsOneWidget);
    final fade = tester.widget<FadeTransition>(
      find.ancestor(
        of: find.text('khối'),
        matching: find.byWidgetPredicate(
          (w) => w is FadeTransition && w.child is AnimatedBuilder,
        ),
      ).first,
    );
    expect(fade.opacity.value, 1);
    expect(tester.hasRunningAnimations, isFalse);
  });

  test('chữ trắng đọc được trên mọi màu khu vực và bộ màu', () {
    double contrastWithWhite(Color c) => 1.05 / (c.computeLuminance() + 0.05);
    addTearDown(() => AppTheme.currentPalette = AppColorPalette.arcticMint);
    for (final palette in AppColorPalette.values) {
      AppTheme.currentPalette = palette;
      for (final section in AppSection.values) {
        final style = SectionStyle.forSection(section, false);
        for (final color in [style.fill, style.fillEnd, style.tint]) {
          expect(
            contrastWithWhite(color),
            greaterThanOrEqualTo(4.5),
            reason: '$palette $section',
          );
        }
      }
    }
  });
}
