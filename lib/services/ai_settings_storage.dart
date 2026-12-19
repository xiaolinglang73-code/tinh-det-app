import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../models/ai_chat_message.dart';

/// Lưu trữ cục bộ cấu hình Gemini ngay trên thiết bị, ưu tiên key người dùng nhập
/// hoặc tự động dùng key đã đóng gói sẵn (compile-time `--dart-define` / asset cục bộ).
class AiSettingsStorage {
  AiSettingsStorage._();

  static final AiSettingsStorage instance = AiSettingsStorage._();

  static const String _fileName = 'ai_settings.json';
  static const String _localConfigAsset = 'assets/config/ai_local.json';

  Directory? _cachedBaseDir;
  bool _useMemoryStore = false;
  AiSettings _memorySettings = const AiSettings();
  String? _bundledKeyOverrideForTest;
  String? _cachedLocalAssetKey;

  @visibleForTesting
  void setBaseDirForTest(Directory? dir) {
    _cachedBaseDir = dir;
  }

  @visibleForTesting
  void setMemoryStoreForTest({bool enabled = true, AiSettings? initial}) {
    _useMemoryStore = enabled;
    _memorySettings = initial ?? const AiSettings();
  }

  @visibleForTesting
  void setBundledKeyForTest(String? key) {
    _bundledKeyOverrideForTest = key;
  }

  Future<String> resolveBundledApiKey() async {
    if (_bundledKeyOverrideForTest != null) {
      return _bundledKeyOverrideForTest!.trim();
    }
    const defined = AiSettings.compileTimeApiKey;
    if (defined.trim().isNotEmpty) {
      return defined.trim();
    }
    if (_cachedLocalAssetKey != null) {
      return _cachedLocalAssetKey!;
    }
    try {
      final raw = await rootBundle.loadString(_localConfigAsset);
      final decoded = jsonDecode(raw);
      if (decoded is Map && decoded['apiKey'] is String) {
        _cachedLocalAssetKey = (decoded['apiKey'] as String).trim();
        return _cachedLocalAssetKey!;
      }
    } catch (_) {
      // Không có file cục bộ trên repo công khai / CI là bình thường.
    }
    _cachedLocalAssetKey = '';
    return '';
  }

  Future<File> _getFile() async {
    _cachedBaseDir ??= await getApplicationDocumentsDirectory();
    return File(p.join(_cachedBaseDir!.path, _fileName));
  }

  Future<AiSettings> load() async {
    final bundledKey = await resolveBundledApiKey();
    if (_useMemoryStore) {
      if (_memorySettings.apiKey.trim().isEmpty && bundledKey.isNotEmpty) {
        return _memorySettings.copyWith(
          apiKey: bundledKey,
          isUsingBundledKey: true,
        );
      }
      return _memorySettings;
    }

    AiSettings stored = const AiSettings();
    try {
      final file = await _getFile();
      if (await file.exists()) {
        final raw = await file.readAsString();
        if (raw.trim().isNotEmpty) {
          final decoded = jsonDecode(raw);
          if (decoded is Map) {
            stored = AiSettings.fromJson(Map<String, dynamic>.from(decoded));
          }
        }
      }
    } catch (_) {
      stored = const AiSettings();
    }

    if (stored.apiKey.trim().isNotEmpty) {
      return stored.copyWith(isUsingBundledKey: false);
    }
    if (bundledKey.isNotEmpty) {
      return stored.copyWith(apiKey: bundledKey, isUsingBundledKey: true);
    }
    return stored;
  }

  Future<void> save(AiSettings settings) async {
    final bundledKey = await resolveBundledApiKey();
    final effective = settings.apiKey.trim().isEmpty && bundledKey.isNotEmpty
        ? settings.copyWith(apiKey: bundledKey, isUsingBundledKey: true)
        : settings;

    if (_useMemoryStore) {
      _memorySettings = effective;
      return;
    }
    final file = await _getFile();
    await file.writeAsString(jsonEncode(settings.toJson()), flush: true);
  }

  Future<void> clearKey() async {
    final current = await load();
    await save(
      current.copyWith(apiKey: '', isUsingBundledKey: false),
    );
  }
}
