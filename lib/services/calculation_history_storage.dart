import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../models/calculation_history.dart';
import 'safe_json_file.dart';

/// Lưu trữ offline danh sách phép tính gần đây để không bị mất khi đóng app.
class CalculationHistoryStorage {
  CalculationHistoryStorage._();

  static final CalculationHistoryStorage instance =
      CalculationHistoryStorage._();

  static const String _fileName = 'calculation_history.json';
  static const int maxItems = 100;

  Directory? _cachedBaseDir;
  bool _useMemoryStore = false;
  List<CalculationHistoryItem> _memoryItems = const [];

  @visibleForTesting
  void setBaseDirForTest(Directory? dir) {
    _cachedBaseDir = dir;
  }

  @visibleForTesting
  void setMemoryStoreForTest({
    bool enabled = true,
    List<CalculationHistoryItem>? initial,
  }) {
    _useMemoryStore = enabled;
    _memoryItems = List<CalculationHistoryItem>.from(initial ?? const []);
  }

  Future<File> _getDataFile() async {
    _cachedBaseDir ??= await getApplicationDocumentsDirectory();
    return File(p.join(_cachedBaseDir!.path, _fileName));
  }

  static List<CalculationHistoryItem> _decode(String raw) {
    final decoded = jsonDecode(raw);
    if (decoded is! List) {
      throw const FormatException('Dữ liệu không phải danh sách.');
    }
    return decoded
        .whereType<Map>()
        .map(
          (e) => CalculationHistoryItem.fromJson(Map<String, dynamic>.from(e)),
        )
        .take(maxItems)
        .toList();
  }

  Future<List<CalculationHistoryItem>> loadAll() async {
    if (_useMemoryStore) {
      return List<CalculationHistoryItem>.from(_memoryItems);
    }
    try {
      final file = await _getDataFile();
      return await SafeJsonFile.read(file, _decode) ?? [];
    } on FileSystemException {
      // Tạm thời không đọc được: không coi là trống, tránh ghi đè lịch sử cũ.
      rethrow;
    } catch (_) {
      return [];
    }
  }

  Future<void> saveAll(List<CalculationHistoryItem> items) async {
    final capped = items.take(maxItems).toList();
    if (_useMemoryStore) {
      _memoryItems = capped;
      return;
    }
    try {
      final file = await _getDataFile();
      await SafeJsonFile.write(
        file,
        jsonEncode(capped.map((e) => e.toJson()).toList()),
      );
    } on FileSystemException {
      rethrow;
    } catch (_) {
      // Bỏ qua trong môi trường test chưa cấu hình path_provider
    }
  }
}
