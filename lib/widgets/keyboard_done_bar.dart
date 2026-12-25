import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// Thanh "Xong" nằm ngay trên bàn phím ở mọi màn hình.
///
/// Bàn phím iOS không có phím tự ẩn (bàn phím số còn không có cả phím Enter) và
/// che mất thanh tab, nên luôn cần một chỗ bấm để đóng.
class KeyboardDoneBar extends StatelessWidget {
  final Widget child;

  const KeyboardDoneBar({super.key, required this.child});

  static const double height = 46;

  /// Bỏ qua dải phím tắt mỏng khi dùng bàn phím rời.
  static const double _minKeyboardHeight = 80;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final keyboard = media.viewInsets.bottom;
    final isOpen = keyboard > _minKeyboardHeight;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Stack(
      children: [
        // Tính thanh này như một phần bàn phím để nội dung không bị che.
        MediaQuery(
          data: isOpen
              ? media.copyWith(
                  viewInsets: media.viewInsets.copyWith(
                    bottom: keyboard + height,
                  ),
                )
              : media,
          child: child,
        ),
        if (isOpen)
          Positioned(
            left: 0,
            right: 0,
            bottom: keyboard,
            height: height,
            child: Material(
              color: AppTheme.fillOf(isDark),
              shape: Border(top: BorderSide(color: AppTheme.lineOf(isDark))),
              child: Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  key: const ValueKey('keyboard_done_button'),
                  onPressed: () =>
                      FocusManager.instance.primaryFocus?.unfocus(),
                  style: TextButton.styleFrom(
                    minimumSize: const Size(96, height),
                    foregroundColor: AppTheme.primaryOf(isDark),
                    textStyle: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  icon: const Icon(Icons.keyboard_hide_outlined, size: 20),
                  label: const Text('Xong'),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
