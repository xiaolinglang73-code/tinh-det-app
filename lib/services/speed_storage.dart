import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../models/speed_entry.dart';

SpeedDataset _decodeDatasetIsolate(String raw) {
  final decoded = jsonDecode(raw);
  if (decoded is! Map<String, dynamic>) {
    return const SpeedDataset();
  }
  return SpeedDataset.fromJson(decoded);
}

String _encodeDatasetIsolate(SpeedDataset dataset) {
  return jsonEncode(dataset.toJson());
}

/// Quản lý lưu trữ offline bảng tốc độ mã hàng đã nhập từ Excel hoặc thêm tay.
/// Tách giải mã/mã hóa JSON lớn sang isolate để không gây khựng UI khi có nhiều dòng.
class SpeedStorage {
  SpeedStorage._();

  static final SpeedStorage instance = SpeedStorage._();

  static const String _dataFileName = 'speed_table.json';

  Directory? _cachedBaseDir;
  bool _useMemoryStore = false;
  SpeedDataset _memoryDataset = const SpeedDataset();
  SpeedDataset? _cachedDiskDataset;
  Future<SpeedDataset>? _inFlightLoad;

  @visibleForTesting
  void setBaseDirForTest(Directory? dir) {
    _cachedBaseDir = dir;
    _cachedDiskDataset = null;
    _inFlightLoad = null;
  }

  @visibleForTesting
  void setMemoryStoreForTest({bool enabled = true, SpeedDataset? initial}) {
    _useMemoryStore = enabled;
    _memoryDataset = initial ?? const SpeedDataset();
    _cachedDiskDataset = null;
    _inFlightLoad = null;
  }

  Future<File> _getDataFile() async {
    _cachedBaseDir ??= await getApplicationDocumentsDirectory();
    return File(p.join(_cachedBaseDir!.path, _dataFileName));
  }

  Future<SpeedDataset> loadDataset() async {
    if (_useMemoryStore) {
      return _memoryDataset;
    }
    if (_cachedDiskDataset != null) {
      return _cachedDiskDataset!;
    }
    if (_inFlightLoad != null) {
      return _inFlightLoad!;
    }

    final future = _loadFromDisk();
    _inFlightLoad = future;
    try {
      final loaded = await future;
      _cachedDiskDataset = loaded;
      return loaded;
    } finally {
      if (identical(_inFlightLoad, future)) {
        _inFlightLoad = null;
      }
    }
  }

  Future<SpeedDataset> _loadFromDisk() async {
    final file = await _getDataFile();
    if (!await file.exists()) {
      return const SpeedDataset();
    }

    try {
      final raw = await file.readAsString();
      if (raw.trim().isEmpty) return const SpeedDataset();
      if (raw.length > 64 * 1024) {
        return await compute(_decodeDatasetIsolate, raw);
      }
      return _decodeDatasetIsolate(raw);
    } catch (_) {
      return const SpeedDataset();
    }
  }

  Future<void> saveDataset(SpeedDataset dataset) async {
    if (_useMemoryStore) {
      _memoryDataset = dataset;
      return;
    }
    final file = await _getDataFile();
    final encoded = dataset.entries.length > 250
        ? await compute(_encodeDatasetIsolate, dataset)
        : jsonEncode(dataset.toJson());
    // Ghi ra file tạm rồi đổi tên nguyên tử để dữ liệu lớn không bị hỏng nếu thoát app giữa chừng
    final tmpFile = File('${file.path}.tmp');
    try {
      await tmpFile.writeAsString(encoded, flush: true);
      if (Platform.isWindows && await file.exists()) {
        await file.delete();
      }
      await tmpFile.rename(file.path);
    } catch (_) {
      await file.writeAsString(encoded, flush: true);
      if (await tmpFile.exists()) {
        await tmpFile.delete();
      }
    }
    _cachedDiskDataset = dataset;
  }

  Future<SpeedDataset> clearAll() async {
    const empty = SpeedDataset();
    await saveDataset(empty);
    return empty;
  }

  Future<SpeedDataset> upsertEntry(SpeedEntry entry) async {
    final current = await loadDataset();
    final updated = List<SpeedEntry>.from(current.entries);
    final idx = updated.indexWhere((e) => e.id == entry.id);
    if (idx >= 0) {
      updated[idx] = entry;
    } else {
      updated.insert(0, entry);
    }

    final sheets = _rebuildSheetSummaries(current.sheets, updated);
    final next = current.copyWith(sheets: sheets, entries: updated);
    await saveDataset(next);
    return next;
  }

  Future<SpeedDataset> deleteEntry(String id) async {
    final current = await loadDataset();
    final updated = current.entries.where((e) => e.id != id).toList();
    final sheets = _rebuildSheetSummaries(current.sheets, updated);
    final next = current.copyWith(sheets: sheets, entries: updated);
    await saveDataset(next);
    return next;
  }

  List<SpeedSheetSummary> _rebuildSheetSummaries(
    List<SpeedSheetSummary> existingSheets,
    List<SpeedEntry> entries,
  ) {
    final byName = <String, SpeedSheetSummary>{
      for (final s in existingSheets) s.name: s,
    };
    final counts = <String, int>{};
    for (final entry in entries) {
      final name = entry.sheetName.trim().isEmpty ? 'Nhập tay' : entry.sheetName;
      counts[name] = (counts[name] ?? 0) + 1;
    }

    final result = <SpeedSheetSummary>[];
    for (final entry in counts.entries) {
      final prev = byName[entry.key];
      result.add(
        SpeedSheetSummary(
          name: entry.key,
          bannerNote: prev?.bannerNote ?? '',
          rowCount: entry.value,
          hasHeader: prev?.hasHeader ?? true,
        ),
      );
    }
    return result;
  }
}
