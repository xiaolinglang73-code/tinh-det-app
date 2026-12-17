import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../models/technology_item.dart';

/// Quản lý lưu trữ offline cho danh sách Công nghệ dệt và ảnh đính kèm.
class TechnologyStorage {
  TechnologyStorage._();

  static final TechnologyStorage instance = TechnologyStorage._();

  static const String _dataFileName = 'technologies.json';
  static const String _imagesFolderName = 'tech_images';

  Directory? _cachedBaseDir;

  Future<Directory> _getBaseDir() async {
    if (_cachedBaseDir != null) return _cachedBaseDir!;
    _cachedBaseDir = await getApplicationDocumentsDirectory();
    return _cachedBaseDir!;
  }

  Future<Directory> getImagesDir() async {
    final baseDir = await _getBaseDir();
    final dir = Directory(p.join(baseDir.path, _imagesFolderName));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  Future<File> _getDataFile() async {
    final baseDir = await _getBaseDir();
    return File(p.join(baseDir.path, _dataFileName));
  }

  Future<File> resolveImageFile(String fileName) async {
    final dir = await getImagesDir();
    return File(p.join(dir.path, fileName));
  }

  void _sortItems(List<TechnologyItem> items) {
    items.sort((a, b) {
      if (a.isPinned != b.isPinned) {
        return a.isPinned ? -1 : 1;
      }
      return b.updatedAt.compareTo(a.updatedAt);
    });
  }

  Future<List<TechnologyItem>> loadAll() async {
    final file = await _getDataFile();
    if (!await file.exists()) {
      return [];
    }

    try {
      final content = await file.readAsString();
      if (content.trim().isEmpty) return [];
      final decoded = jsonDecode(content);
      if (decoded is! List) return [];

      final items = decoded
          .whereType<Map>()
          .map((e) => TechnologyItem.fromJson(Map<String, dynamic>.from(e)))
          .toList();

      _sortItems(items);
      return items;
    } catch (_) {
      return [];
    }
  }

  Future<void> _writeAll(List<TechnologyItem> items) async {
    final file = await _getDataFile();
    final jsonList = items.map((e) => e.toJson()).toList();
    await file.writeAsString(jsonEncode(jsonList), flush: true);
  }

  /// Lưu mới hoặc cập nhật một mục Công nghệ dệt.
  Future<TechnologyItem> saveItem({
    TechnologyItem? existing,
    required String name,
    required String note,
    String tag = '',
    bool isPinned = false,
    required List<String> retainedFileNames,
    required List<String> newSourcePaths,
  }) async {
    final imagesDir = await getImagesDir();
    final now = DateTime.now();
    final id = existing?.id ?? 'tech_${now.microsecondsSinceEpoch}';

    final savedFileNames = List<String>.from(retainedFileNames);

    for (var i = 0; i < newSourcePaths.length; i++) {
      final srcPath = newSourcePaths[i];
      final srcFile = File(srcPath);
      if (!await srcFile.exists()) continue;

      final ext = p.extension(srcPath).toLowerCase();
      final safeExt = (ext.isEmpty || ext.length > 6) ? '.jpg' : ext;
      final fileName = '${id}_${now.microsecondsSinceEpoch}_$i$safeExt';
      final destPath = p.join(imagesDir.path, fileName);

      await srcFile.copy(destPath);
      savedFileNames.add(fileName);
    }

    if (existing != null) {
      for (final oldName in existing.imageFileNames) {
        if (!savedFileNames.contains(oldName)) {
          await _deleteImageQuietly(oldName);
        }
      }
    }

    final item = TechnologyItem(
      id: id,
      name: name.trim(),
      note: note.trim(),
      tag: tag.trim(),
      isPinned: isPinned,
      imageFileNames: savedFileNames,
      createdAt: existing?.createdAt ?? now,
      updatedAt: now,
    );

    final items = await loadAll();
    final index = items.indexWhere((e) => e.id == item.id);
    if (index >= 0) {
      items[index] = item;
    } else {
      items.insert(0, item);
    }

    _sortItems(items);
    await _writeAll(items);
    return item;
  }

  Future<void> togglePin(TechnologyItem item) async {
    final items = await loadAll();
    final idx = items.indexWhere((e) => e.id == item.id);
    if (idx < 0) return;
    items[idx] = item.copyWith(isPinned: !item.isPinned);
    _sortItems(items);
    await _writeAll(items);
  }

  Future<void> deleteItem(TechnologyItem item) async {
    final items = await loadAll();
    items.removeWhere((e) => e.id == item.id);
    await _writeAll(items);

    for (final fileName in item.imageFileNames) {
      await _deleteImageQuietly(fileName);
    }
  }

  Future<void> _deleteImageQuietly(String fileName) async {
    try {
      final file = await resolveImageFile(fileName);
      if (await file.exists()) {
        await file.delete();
      }
    } catch (_) {
      // Bỏ qua lỗi xóa file không quan trọng
    }
  }
}
