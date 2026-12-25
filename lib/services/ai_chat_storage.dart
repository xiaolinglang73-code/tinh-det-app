import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../models/ai_chat_message.dart';
import 'safe_json_file.dart';
import 'technology_storage.dart';

List<AiChatSession> _decodeChatSessionsIsolate(String raw) {
  final decoded = jsonDecode(raw);
  if (decoded is! List) {
    throw const FormatException('Dữ liệu không phải danh sách.');
  }
  final sessions = decoded
      .whereType<Map>()
      .map((e) => AiChatSession.fromJson(Map<String, dynamic>.from(e)))
      .where((s) => s.id.trim().isNotEmpty && s.messages.isNotEmpty)
      .toList();
  sessions.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
  return sessions;
}

String _encodeChatSessionsIsolate(List<Map<String, dynamic>> payload) {
  return jsonEncode(payload);
}

/// Lưu trữ offline toàn bộ lịch sử trò chuyện AI & ảnh chụp đối chiếu máy
/// để người dùng mở lại app vẫn còn nguyên ngữ cảnh và ảnh đã gửi.
class AiChatStorage {
  AiChatStorage._();

  static final AiChatStorage instance = AiChatStorage._();

  static const String _dataFileName = 'ai_chat_history.json';
  static const String _imagesDirName = 'ai_chat_images';
  static const int maxSessions = 60;

  /// Cuộc kiểm còn mới thì luôn giữ, kể cả khi vượt [maxSessions].
  static const Duration keepAllWithin = Duration(days: 3);

  Directory? _cachedBaseDir;
  bool _useMemoryStore = false;
  List<AiChatSession> _memorySessions = const [];
  List<AiChatSession>? _cachedDiskSessions;
  Future<List<AiChatSession>?>? _inFlightLoad;
  Future<void>? _writeQueue;
  int _seed = 0;

  @visibleForTesting
  void setBaseDirForTest(Directory? dir) {
    _cachedBaseDir = dir;
    _cachedDiskSessions = null;
    _inFlightLoad = null;
    _writeQueue = null;
  }

  @visibleForTesting
  void setMemoryStoreForTest({
    bool enabled = true,
    List<AiChatSession>? initial,
  }) {
    _useMemoryStore = enabled;
    _memorySessions = List<AiChatSession>.from(initial ?? const []);
    _cachedDiskSessions = null;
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

  Future<Directory> _getBaseDir() async {
    _cachedBaseDir ??= await getApplicationDocumentsDirectory();
    return _cachedBaseDir!;
  }

  Future<File> _getDataFile() async {
    final base = await _getBaseDir();
    return File(p.join(base.path, _dataFileName));
  }

  Future<Directory> getImagesDir() async {
    if (_useMemoryStore && _cachedBaseDir == null) {
      return Directory(p.join(Directory.systemTemp.path, _imagesDirName));
    }
    final base = await _getBaseDir();
    final dir = Directory(p.join(base.path, _imagesDirName));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  Future<List<AiChatSession>> loadAllSessions() async {
    if (_useMemoryStore) {
      final list = List<AiChatSession>.from(_memorySessions);
      list.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
      return list;
    }
    if (_cachedDiskSessions != null) {
      return List<AiChatSession>.from(_cachedDiskSessions!);
    }
    if (_inFlightLoad != null) {
      final loaded = await _inFlightLoad!;
      return loaded == null ? [] : List<AiChatSession>.from(loaded);
    }

    final future = _loadSessionsFromDisk();
    _inFlightLoad = future;
    try {
      final loaded = await future;
      if (loaded != null) {
        _cachedDiskSessions = List<AiChatSession>.unmodifiable(loaded);
        return List<AiChatSession>.from(loaded);
      }
      return [];
    } finally {
      if (identical(_inFlightLoad, future)) {
        _inFlightLoad = null;
      }
    }
  }

  Future<List<AiChatSession>?> _loadSessionsFromDisk() async {
    try {
      return await SafeJsonFile.read(
            await _getDataFile(),
            (raw) => raw.length > 64 * 1024
                ? compute(_decodeChatSessionsIsolate, raw)
                : _decodeChatSessionsIsolate(raw),
          ) ??
          [];
    } on FileSystemException {
      // Tạm thời không đọc được: báo lỗi thay vì coi là trống để không ghi đè dữ liệu cũ.
      rethrow;
    } catch (_) {
      return null;
    }
  }

  Future<List<AiChatSession>> _writeSessions(
    List<AiChatSession> sessions,
  ) async {
    final normalized = sessions
        .where((s) => s.id.trim().isNotEmpty && s.messages.isNotEmpty)
        .toList()
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    final recent = DateTime.now().subtract(keepAllWithin);
    final capped = [
      for (final (i, s) in normalized.indexed)
        if (i < maxSessions || s.updatedAt.isAfter(recent)) s,
    ];

    if (_useMemoryStore) {
      _memorySessions = capped;
      return List<AiChatSession>.from(capped);
    }

    final previous = _cachedDiskSessions ?? const <AiChatSession>[];
    _cachedDiskSessions = List<AiChatSession>.unmodifiable(capped);

    try {
      final file = await _getDataFile();
      final jsonList = capped.map((e) => e.toJson()).toList();
      final encoded = capped.length > 20
          ? await compute(_encodeChatSessionsIsolate, jsonList)
          : jsonEncode(jsonList);
      await SafeJsonFile.write(file, encoded);
      await _deleteUnusedImages(before: previous, after: capped);
    } on FileSystemException {
      // Hết dung lượng hoặc không ghi được: để màn hình báo cho người dùng.
      rethrow;
    } catch (_) {
      // Bỏ qua trong môi trường test chưa cấu hình path_provider
    }
    return List<AiChatSession>.from(capped);
  }

  static Set<String> _ownImageNames(Iterable<AiChatSession> sessions) => {
        for (final s in sessions)
          for (final m in s.messages)
            for (final a in m.attachments)
              if (!a.isReference && a.effectiveFileName.isNotEmpty)
                a.effectiveFileName,
      };

  /// Dọn ảnh của các cuộc trò chuyện vừa bị xóa hoặc bị loại vì quá [maxSessions].
  Future<void> _deleteUnusedImages({
    required List<AiChatSession> before,
    required List<AiChatSession> after,
  }) async {
    final keptIds = {for (final s in after) s.id};
    final removed = before.where((s) => !keptIds.contains(s.id));
    final unused = _ownImageNames(removed).difference(_ownImageNames(after));
    if (unused.isEmpty) return;
    try {
      final dir = await getImagesDir();
      for (final name in unused) {
        final file = File(p.join(dir.path, name));
        if (await file.exists()) await file.delete();
      }
    } catch (_) {
      // Không dọn được ảnh cũ thì bỏ qua, dữ liệu chính đã lưu xong.
    }
  }

  /// [onlyIfExists]: chỉ cập nhật, không tạo lại cuộc trò chuyện đã bị xóa.
  Future<List<AiChatSession>> saveSession(
    AiChatSession session, {
    bool onlyIfExists = false,
  }) {
    return _serializeWrite(() async {
      final existing = await loadAllSessions();
      final idx = existing.indexWhere((s) => s.id == session.id);
      if (idx < 0 && onlyIfExists) return existing;
      if (idx >= 0) {
        existing[idx] = session;
      } else {
        existing.insert(0, session);
      }
      return _writeSessions(existing);
    });
  }

  Future<List<AiChatSession>> replaceAllSessions(List<AiChatSession> sessions) {
    return _serializeWrite(() => _writeSessions(sessions));
  }

  Future<List<AiChatSession>> deleteSession(String sessionId) {
    return _serializeWrite(() async {
      final existing = await loadAllSessions();
      final targetIdx = existing.indexWhere((s) => s.id == sessionId);
      if (targetIdx < 0) return existing;

      existing.removeAt(targetIdx);
      return _writeSessions(existing);
    });
  }

  Future<void> clearAll() {
    return _serializeWrite(() async {
      await _writeSessions(const []);
      if (_useMemoryStore) return;
      try {
        final dir = await getImagesDir();
        if (await dir.exists()) {
          await for (final entity in dir.list()) {
            if (entity is File) {
              await entity.delete();
            }
          }
        }
      } catch (_) {}
    });
  }

  /// Sao chép ảnh chụp cài máy sang thư mục lâu dài của app để không bị iOS/Windows
  /// dọn cache tạm khi thoát app hoặc qua ngày.
  Future<({String filePath, String fileName})> persistSetupImage(
    String sourcePath,
  ) async {
    final cleanPath = sourcePath.trim();
    final baseName = p.basename(cleanPath);
    if (_useMemoryStore || cleanPath.isEmpty) {
      return (filePath: cleanPath, fileName: baseName);
    }

    try {
      final srcFile = File(cleanPath);
      if (!await srcFile.exists()) {
        return (filePath: cleanPath, fileName: baseName);
      }

      final imagesDir = await getImagesDir();
      final normSrc = p.normalize(cleanPath).toLowerCase();
      final normDir = p.normalize(imagesDir.path).toLowerCase();
      if (normSrc.startsWith(normDir)) {
        return (filePath: cleanPath, fileName: baseName);
      }

      final extRaw = p.extension(cleanPath).toLowerCase();
      final ext = extRaw.isEmpty ? '.jpg' : extRaw;
      _seed++;
      final destName =
          'chat_${DateTime.now().microsecondsSinceEpoch}_$_seed$ext';
      final destPath = p.join(imagesDir.path, destName);
      await srcFile.copy(destPath);
      return (filePath: destPath, fileName: destName);
    } catch (_) {
      return (filePath: cleanPath, fileName: baseName);
    }
  }

  /// Tìm đúng file ảnh ngay cả khi đường dẫn sandbox iOS thay đổi sau khi cập nhật/khôi phục backup.
  Future<File> resolveAttachmentFile(AiChatAttachment att) async {
    final direct = File(att.filePath);
    if (await direct.exists()) {
      return direct;
    }
    final name = att.effectiveFileName;
    if (name.isEmpty) return direct;

    try {
      if (att.isReference) {
        final refFile = await TechnologyStorage.instance.resolveImageFile(name);
        if (await refFile.exists()) return refFile;
      } else {
        final chatDir = await getImagesDir();
        final chatFile = File(p.join(chatDir.path, name));
        if (await chatFile.exists()) return chatFile;
      }
    } catch (_) {}

    return direct;
  }
}
