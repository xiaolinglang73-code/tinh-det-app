import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../models/note_item.dart';
import 'local_media_helper.dart';
import 'safe_json_file.dart';

List<NoteItem> _decodeNotesIsolate(String raw) {
  final decoded = jsonDecode(raw);
  if (decoded is! List) {
    throw const FormatException('Dữ liệu không phải danh sách.');
  }
  final notes = decoded
      .whereType<Map>()
      .map((e) => NoteItem.fromJson(Map<String, dynamic>.from(e)))
      .toList();
  notes.sort((a, b) {
    if (a.isPinned != b.isPinned) {
      return a.isPinned ? -1 : 1;
    }
    return b.updatedAt.compareTo(a.updatedAt);
  });
  return notes;
}

String _encodeNotesJsonIsolate(List<Map<String, dynamic>> payload) {
  return jsonEncode(payload);
}

/// Lưu trữ offline cho mục Ghi chú xưởng dệt (hỗ trợ đính kèm nhiều ảnh).
class NoteStorage {
  NoteStorage._();

  static final NoteStorage instance = NoteStorage._();

  static const String _dataFileName = 'notes.json';
  static const String _imagesFolderName = 'note_images';

  Directory? _cachedBaseDir;
  List<NoteItem>? _cachedDiskNotes;
  Future<List<NoteItem>?>? _inFlightLoad;
  Future<void>? _writeQueue;

  @visibleForTesting
  void setBaseDirForTest(Directory? dir) {
    _cachedBaseDir = dir;
    _cachedDiskNotes = null;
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

  Future<void> replaceAllNotes(List<NoteItem> notes) {
    return _serializeWrite(() async {
      final sorted = List<NoteItem>.from(notes);
      _sortNotes(sorted);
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

  Future<List<NoteItem>> loadAll() async {
    if (_cachedDiskNotes != null) {
      return List<NoteItem>.from(_cachedDiskNotes!);
    }
    if (_inFlightLoad != null) {
      final loaded = await _inFlightLoad!;
      return loaded == null ? [] : List<NoteItem>.from(loaded);
    }

    final future = _loadFromDisk();
    _inFlightLoad = future;
    try {
      final loaded = await future;
      if (loaded != null) {
        _cachedDiskNotes = List<NoteItem>.unmodifiable(loaded);
        return List<NoteItem>.from(loaded);
      }
      return [];
    } finally {
      if (identical(_inFlightLoad, future)) {
        _inFlightLoad = null;
      }
    }
  }

  Future<List<NoteItem>?> _loadFromDisk() async {
    try {
      return await SafeJsonFile.read(
            await _getDataFile(),
            (raw) => raw.length > 64 * 1024
                ? compute(_decodeNotesIsolate, raw)
                : _decodeNotesIsolate(raw),
          ) ??
          [];
    } on FileSystemException {
      // Tạm thời không đọc được: báo lỗi thay vì coi là trống để không ghi đè dữ liệu cũ.
      rethrow;
    } catch (_) {
      return null;
    }
  }

  void _sortNotes(List<NoteItem> notes) {
    notes.sort((a, b) {
      if (a.isPinned != b.isPinned) {
        return a.isPinned ? -1 : 1;
      }
      return b.updatedAt.compareTo(a.updatedAt);
    });
  }

  Future<void> _writeAll(List<NoteItem> notes) async {
    final file = await _getDataFile();
    final jsonList = notes.map((e) => e.toJson()).toList();
    final encoded = notes.length > 120
        ? await compute(_encodeNotesJsonIsolate, jsonList)
        : jsonEncode(jsonList);
    await SafeJsonFile.write(file, encoded);
    _cachedDiskNotes = List<NoteItem>.unmodifiable(notes);
  }

  Future<NoteItem> saveNote({
    NoteItem? existing,
    required String title,
    required String content,
    required int colorIndex,
    required bool isPinned,
    List<String> retainedFileNames = const [],
    List<String> newSourcePaths = const [],
  }) {
    return _serializeWrite(() async {
      final imagesDir = await getImagesDir();
      final now = DateTime.now();
      final id = existing?.id ?? 'note_${now.microsecondsSinceEpoch}';

      final savedFileNames = [
        ...retainedFileNames,
        ...await LocalMediaHelper.copyNewImages(
          imagesDir: imagesDir,
          idPrefix: id,
          newSourcePaths: newSourcePaths,
        ),
      ];

      final note = NoteItem(
        id: id,
        title: title.trim(),
        content: content.trim(),
        colorIndex: colorIndex,
        isPinned: isPinned,
        imageFileNames: savedFileNames,
        createdAt: existing?.createdAt ?? now,
        updatedAt: now,
      );

      final notes = await loadAll();
      final idx = notes.indexWhere((e) => e.id == note.id);
      if (idx >= 0) {
        notes[idx] = note;
      } else {
        notes.insert(0, note);
      }

      _sortNotes(notes);
      await _writeAll(notes);
      // Lưu xong mới xóa ảnh cũ, để lỗi giữa chừng không làm mất ảnh.
      if (existing != null) {
        await LocalMediaHelper.deleteRemovedImages(
          imagesDir: imagesDir,
          oldFileNames: existing.imageFileNames,
          retainedFileNames: savedFileNames,
        );
      }
      return note;
    });
  }

  Future<void> deleteNote(NoteItem note) {
    return _serializeWrite(() async {
      final notes = await loadAll();
      notes.removeWhere((e) => e.id == note.id);
      await _writeAll(notes);

      try {
        final imagesDir = await getImagesDir();
        await LocalMediaHelper.deleteFilesQuietly(imagesDir, note.imageFileNames);
      } catch (_) {
        // Bỏ qua lỗi xóa file không quan trọng
      }
    });
  }

  /// Ghim không phải là sửa nội dung nên giữ nguyên thời điểm cập nhật.
  Future<void> togglePin(NoteItem note) {
    return _serializeWrite(() async {
      final notes = await loadAll();
      final idx = notes.indexWhere((e) => e.id == note.id);
      if (idx < 0) return;
      notes[idx] = notes[idx].copyWith(isPinned: !note.isPinned);
      _sortNotes(notes);
      await _writeAll(notes);
    });
  }
}
