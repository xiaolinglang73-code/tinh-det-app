import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../models/technology_item.dart';
import 'local_media_helper.dart';
import 'safe_json_file.dart';

List<TechnologyItem> _decodeTechItemsIsolate(String raw) {
  final decoded = jsonDecode(raw);
  if (decoded is! List) {
    throw const FormatException('Dữ liệu không phải danh sách.');
  }
  final items = decoded
      .whereType<Map>()
      .map((e) => TechnologyItem.fromJson(Map<String, dynamic>.from(e)))
      .toList();
  items.sort((a, b) {
    if (a.isPinned != b.isPinned) {
      return a.isPinned ? -1 : 1;
    }
    return b.updatedAt.compareTo(a.updatedAt);
  });
  return items;
}

String _encodeTechJsonIsolate(List<Map<String, dynamic>> payload) {
  return jsonEncode(payload);
}

/// Quản lý lưu trữ offline cho danh sách Công nghệ dệt và ảnh đính kèm.
class TechnologyStorage {
  TechnologyStorage._();

  static final TechnologyStorage instance = TechnologyStorage._();

  static const String _dataFileName = 'technologies.json';
  static const String _imagesFolderName = 'tech_images';

  Directory? _cachedBaseDir;
  List<TechnologyItem>? _cachedDiskItems;
  Future<List<TechnologyItem>?>? _inFlightLoad;
  Future<void>? _writeQueue;

  @visibleForTesting
  void setBaseDirForTest(Directory? dir) {
    _cachedBaseDir = dir;
    _cachedDiskItems = null;
    _inFlightLoad = null;
    _writeQueue = null;
  }

  Future<T> _serializeWrite<T>(Future<T> Function() action) {
    final prev = _writeQueue;
    if (prev == null) {
      final current = action();
      final marker = current.then<void>((_) {}, onError: (_) {});
      _writeQueue = marker;
      marker.whenComplete(() {
        if (identical(_writeQueue, marker)) {
          _writeQueue = null;
        }
      });
      return current;
    }

    final completer = Completer<T>();
    late final Future<void> marker;
    marker = prev.whenComplete(() async {
      try {
        completer.complete(await action());
      } catch (e, st) {
        completer.completeError(e, st);
      } finally {
        if (identical(_writeQueue, marker)) {
          _writeQueue = null;
        }
      }
    });
    _writeQueue = marker;
    return completer.future;
  }

  Future<void> replaceAllItems(List<TechnologyItem> items) {
    return _serializeWrite(() async {
      final sorted = List<TechnologyItem>.from(items);
      _sortItems(sorted);
      await _writeAll(sorted);
    });
  }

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
    if (_cachedDiskItems != null) {
      return List<TechnologyItem>.from(_cachedDiskItems!);
    }
    if (_inFlightLoad != null) {
      final loaded = await _inFlightLoad!;
      return loaded == null ? [] : List<TechnologyItem>.from(loaded);
    }

    final future = _loadFromDisk();
    _inFlightLoad = future;
    try {
      final loaded = await future;
      if (loaded != null) {
        _cachedDiskItems = List<TechnologyItem>.unmodifiable(loaded);
        return List<TechnologyItem>.from(loaded);
      }
      return [];
    } finally {
      if (identical(_inFlightLoad, future)) {
        _inFlightLoad = null;
      }
    }
  }

  Future<List<TechnologyItem>?> _loadFromDisk() async {
    try {
      return await SafeJsonFile.read(
            await _getDataFile(),
            (raw) => raw.length > 64 * 1024
                ? compute(_decodeTechItemsIsolate, raw)
                : _decodeTechItemsIsolate(raw),
          ) ??
          [];
    } on FileSystemException {
      // Tạm thời không đọc được: báo lỗi thay vì coi là trống để không ghi đè dữ liệu cũ.
      rethrow;
    } catch (_) {
      return null;
    }
  }

  Future<void> _writeAll(List<TechnologyItem> items) async {
    final file = await _getDataFile();
    final jsonList = items.map((e) => e.toJson()).toList();
    final encoded = items.length > 120
        ? await compute(_encodeTechJsonIsolate, jsonList)
        : jsonEncode(jsonList);
    await SafeJsonFile.write(file, encoded);
    _cachedDiskItems = List<TechnologyItem>.unmodifiable(items);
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
  }) {
    return _serializeWrite(() async {
      final imagesDir = await getImagesDir();
      final now = DateTime.now();
      final id = existing?.id ?? 'tech_${now.microsecondsSinceEpoch}';

      final savedFileNames = [
        ...retainedFileNames,
        ...await LocalMediaHelper.copyNewImages(
          imagesDir: imagesDir,
          idPrefix: id,
          newSourcePaths: newSourcePaths,
        ),
      ];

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
      // Lưu xong mới xóa ảnh cũ, để lỗi giữa chừng không làm mất ảnh.
      if (existing != null) {
        await LocalMediaHelper.deleteRemovedImages(
          imagesDir: imagesDir,
          oldFileNames: existing.imageFileNames,
          retainedFileNames: savedFileNames,
        );
      }
      return item;
    });
  }

  Future<void> togglePin(TechnologyItem item) {
    return _serializeWrite(() async {
      final items = await loadAll();
      final idx = items.indexWhere((e) => e.id == item.id);
      if (idx < 0) return;
      items[idx] = items[idx].copyWith(isPinned: !item.isPinned);
      _sortItems(items);
      await _writeAll(items);
    });
  }

  Future<void> deleteItem(TechnologyItem item) {
    return _serializeWrite(() async {
      final items = await loadAll();
      items.removeWhere((e) => e.id == item.id);
      await _writeAll(items);

      try {
        final imagesDir = await getImagesDir();
        await LocalMediaHelper.deleteFilesQuietly(imagesDir, item.imageFileNames);
      } catch (_) {
        // Bỏ qua lỗi xóa file không quan trọng
      }
    });
  }
}
