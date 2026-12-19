import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../models/calculation_history.dart';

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

  Future<List<CalculationHistoryItem>> loadAll() async {
    if (_useMemoryStore) {
      return List<CalculationHistoryItem>.from(_memoryItems);
    }
    try {
      final file = await _getDataFile();
      if (!await file.exists()) return [];
      final raw = await file.readAsString();
      if (raw.trim().isEmpty) return [];
      final decoded = jsonDecode(raw);
      if (decoded is! List) return [];
      return decoded
          .whereType<Map>()
          .map(
            (e) => CalculationHistoryItem.fromJson(
              Map<String, dynamic>.from(e),
            ),
          )
          .take(maxItems)
          .toList();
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
      await file.writeAsString(
        jsonEncode(capped.map((e) => e.toJson()).toList()),
        flush: true,
      );
    } catch (_) {
      // Bỏ qua trong môi trường test chưa cấu hình path_provider
    }
  }
}
