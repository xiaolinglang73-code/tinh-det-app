import 'package:material_ui/material_ui.dart';

/// Hỏi lại trước khi thoát form đang nhập dở.
class UnsavedChangesGuard extends StatelessWidget {
  /// Các ô nhập cần theo dõi để biết form đã thay đổi hay chưa.
  final List<Listenable> watch;
  final bool Function() isDirty;
  final Widget child;

  const UnsavedChangesGuard({
    super.key,
    required this.watch,
    required this.isDirty,
    required this.child,
  });

  Future<void> _confirmLeave(BuildContext context) async {
    final leave = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Thoát mà chưa lưu?'),
        content: const Text('Nội dung và ảnh vừa thêm sẽ bị bỏ.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: TextButton.styleFrom(
              foregroundColor: Theme.of(dialogContext).colorScheme.error,
            ),
            child: const Text('Bỏ thay đổi'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Sửa tiếp'),
          ),
        ],
      ),
    );
    if (leave == true && context.mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge(watch),
      builder: (context, child) => PopScope<Object?>(
        canPop: !isDirty(),
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _confirmLeave(context);
        },
        child: child!,
      ),
      child: child,
    );
  }
}
