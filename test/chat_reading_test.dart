import 'package:det_app/models/ai_chat_message.dart';
import 'package:det_app/screens/ai_chat_screen.dart';
import 'package:det_app/services/ai_chat_storage.dart';
import 'package:det_app/services/ai_settings_storage.dart';
import 'package:det_app/services/gemini_vision_service.dart';
import 'package:det_app/widgets/ai_response_view.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('bỏ dòng cọc 1–1, giữ mọi dải khác', () {
    const kept = [
      'KẾT LUẬN NHANH: KHỚP',
      '- 1–12: Đơn = A | Máy = A -> Khớp',
      '- 1-24: Xác định, cần chuyển Sản xuất',
      '- 11 - 1: x',
      '- Dải 1 (1 - 24): Đơn = A | Máy = A -> Khớp',
      '- 1-1, 25-28: Xác định, cần chuyển Sản xuất',
      '- Có 4 nhóm đầu tiên đang ở "Xác định"',
      '- Tốc độ: Chuẩn = 1-1 | Máy = 1-1 -> Khớp',
    ];
    const dropped = [
      '- 1–1: Xác định, cần chuyển Sản xuất',
      '* Dải 1 (1 - 1): Đơn = không có | Máy = D83 -> Lệch',
      '- **Dải cọc 1-1**: đang ở Xác định',
      '- **1 – 1** (nhóm chờ): Xác định',
      '- Nhóm 3 (`1-1`): Xác định',
    ];
    expect(
      GeminiVisionService.dropIdleRows([...dropped, ...kept].join('\n')),
      kept.join('\n'),
    );
  });

  test('đọc được dòng AI đánh số dải', () {
    final row = SpindleRangeCheck.tryParse(
      '- Dải 2 (`25 - 28`): Đơn = F70 JC40-CFA0-KB | Thực tế máy = '
      'F70JC40-CFA0-KB -> **Khớp** *(Tách từ sửa tay 25-36)*',
    )!;
    expect(row.range, '25-28');
    expect(row.machine, 'F70JC40-CFA0-KB');
    expect(row.isMatch, isTrue);
    expect(
      SpindleRangeCheck.tryParse('125-130: Đơn = A | Máy = B -> Lệch')!.range,
      '125-130',
    );
  });

  testWidgets('mở kết quả thấy kết luận trước, đặt yên ngón rồi kéo vẫn lướt',
      (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final now = DateTime.now().subtract(const Duration(minutes: 5));
    AiSettingsStorage.instance.setMemoryStoreForTest(
      enabled: true,
      initial: const AiSettings(apiKey: 'test'),
    );
    AiChatStorage.instance.setMemoryStoreForTest(
      enabled: true,
      initial: [
        AiChatSession(
          id: 'a',
          title: 'Máy 1',
          createdAt: now,
          updatedAt: now,
          messages: [
            AiChatMessage(
              id: 'u',
              isUser: true,
              text: List.filled(12, 'Xem ảnh').join('\n'),
              timestamp: now,
            ),
            AiChatMessage(
              id: 'r',
              isUser: false,
              text: [
                'KẾT LUẬN NHANH: KHỚP',
                for (var i = 1; i < 60; i++) '- Ghi nhận số $i *(xem thêm)*',
              ].join('\n'),
              timestamp: now,
            ),
          ],
        ),
      ],
    );
    addTearDown(() {
      AiSettingsStorage.instance.setMemoryStoreForTest(enabled: false);
      AiChatStorage.instance.setMemoryStoreForTest(enabled: false);
    });
    await tester.pumpWidget(
      const MaterialApp(
        home: AiChatScreen(initialAvailableTechnologies: []),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('ai_history_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Máy 1').last);
    await tester.pumpAndSettle();

    final area = find.byKey(const ValueKey('ai_messages_area'));
    final reply = find.byType(AiResponseView).last;
    final top = tester.getTopLeft(area).dy;
    // Phía trên chữ còn tên AI, giờ và vòng kết luận.
    expect(tester.getTopLeft(reply).dy, inInclusiveRange(top, top + 190));
    expect(find.textContaining('*(xem'), findsNothing);

    final before = tester.getTopLeft(reply).dy;
    final finger = await tester.startGesture(const Offset(150, 500));
    await tester.pump(const Duration(milliseconds: 700));
    for (var i = 0; i < 20; i++) {
      await finger.moveBy(const Offset(0, -10));
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(tester.getTopLeft(reply).dy, lessThan(before - 150));
    await finger.up();
    await tester.pumpAndSettle();

    // Lướt tới đâu nút chọn công nghệ vẫn nằm trên cùng và bấm được.
    final pick = find.byKey(const ValueKey('ai_pick_tech_button'));
    expect(pick.hitTestable(), findsOneWidget);
    expect(tester.getBottomLeft(pick).dy, lessThan(tester.getTopLeft(area).dy));
    await tester.tap(pick);
    // Bảng chọn còn vòng chờ đọc dữ liệu nên không chờ đứng yên hẳn.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(BottomSheet), findsOneWidget);
    expect(tester.takeException(), isNull);
    debugDefaultTargetPlatformOverride = null;
  });
}
