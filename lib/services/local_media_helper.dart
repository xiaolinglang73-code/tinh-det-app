import 'dart:io';

import 'package:path/path.dart' as p;

/// Tiện ích lưu & dọn ảnh cục bộ dùng chung cho Công nghệ và Ghi chú.
class LocalMediaHelper {
  LocalMediaHelper._();

  static Future<List<String>> copyNewImages({
    required Directory imagesDir,
    required String idPrefix,
    required List<String> newSourcePaths,
  }) async {
    final saved = <String>[];
    final nowMicros = DateTime.now().microsecondsSinceEpoch;
    for (var i = 0; i < newSourcePaths.length; i++) {
      final srcPath = newSourcePaths[i];
      final srcFile = File(srcPath);
      if (!await srcFile.exists()) continue;

      final ext = p.extension(srcPath).toLowerCase();
      final safeExt = (ext.isEmpty || ext.length > 6) ? '.jpg' : ext;
      final fileName = '${idPrefix}_${nowMicros}_$i$safeExt';
      final destPath = p.join(imagesDir.path, fileName);

      await srcFile.copy(destPath);
      saved.add(fileName);
    }
    return saved;
  }

  static Future<void> deleteRemovedImages({
    required Directory imagesDir,
    required List<String> oldFileNames,
    required List<String> retainedFileNames,
  }) async {
    for (final oldName in oldFileNames) {
      if (!retainedFileNames.contains(oldName)) {
        await deleteFileQuietly(imagesDir, oldName);
      }
    }
  }

  static Future<void> deleteFilesQuietly(
    Directory imagesDir,
    List<String> fileNames,
  ) async {
    for (final name in fileNames) {
      await deleteFileQuietly(imagesDir, name);
    }
  }

  static Future<void> deleteFileQuietly(
    Directory imagesDir,
    String fileName,
  ) async {
    try {
      final file = File(p.join(imagesDir.path, fileName));
      if (await file.exists()) {
        await file.delete();
      }
    } catch (_) {
      // Bỏ qua lỗi xóa file không quan trọng
    }
  }
}
