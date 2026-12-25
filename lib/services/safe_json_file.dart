import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// Đọc / ghi file dữ liệu JSON sao cho không bao giờ ghi đè mất dữ liệu cũ:
/// - Ghi ra file `.tmp` rồi mới đổi tên, bản liền trước được giữ lại ở `.bak`.
/// - File chính hỏng hoặc thiếu thì tự khôi phục từ `.bak`.
/// - File hỏng được đổi tên thành `.corrupt-<thời điểm>` chứ không bị xóa.
class SafeJsonFile {
  SafeJsonFile._();

  static final Map<String, Future<void>> _queues = {};

  /// Các lượt đọc/ghi trên cùng một file chạy lần lượt.
  static Future<T> _locked<T>(String path, Future<T> Function() action) async {
    final prev = _queues[path];
    final done = Completer<void>();
    final marker = done.future;
    _queues[path] = marker;
    try {
      if (prev != null) await prev;
      return await action();
    } finally {
      if (identical(_queues[path], marker)) _queues.remove(path);
      done.complete();
    }
  }

  static Future<void> write(File file, String content) {
    return _locked(file.path, () async {
      final tmp = File('${file.path}.tmp');
      await tmp.writeAsString(content, flush: true);
      if (await file.exists()) {
        await file.rename('${file.path}.bak');
      }
      await tmp.rename(file.path);
    });
  }

  /// Trả về `null` khi chưa có dữ liệu nào đọc được.
  ///
  /// Ném [FileSystemException] khi hệ thống tạm thời không cho đọc file: nơi gọi
  /// không được coi đó là "trống", nếu không lần lưu sau sẽ ghi đè dữ liệu thật.
  static Future<T?> read<T extends Object>(
    File file,
    FutureOr<T> Function(String raw) decode,
  ) {
    return _locked(file.path, () async {
      final main = await _tryDecode(file, decode);
      if (main.value != null) return main.value;

      final backup = File('${file.path}.bak');
      final restored = await _tryDecode(backup, decode);

      if (main.hasContent) {
        final stamp = DateTime.now().microsecondsSinceEpoch;
        await file.rename('${file.path}.corrupt-$stamp');
      }
      if (restored.value != null) {
        await backup.copy(file.path);
      }
      return restored.value;
    });
  }

  static Future<({T? value, bool hasContent})> _tryDecode<T extends Object>(
    File file,
    FutureOr<T> Function(String raw) decode,
  ) async {
    if (!await file.exists()) return (value: null, hasContent: false);
    final bytes = await file.readAsBytes();
    try {
      final raw = utf8.decode(bytes);
      if (raw.trim().isEmpty) return (value: null, hasContent: false);
      return (value: await decode(raw), hasContent: true);
    } catch (_) {
      return (value: null, hasContent: true);
    }
  }
}
