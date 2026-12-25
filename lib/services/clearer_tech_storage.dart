import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../models/clearer_tech.dart';
import 'safe_json_file.dart';

ClearerLibrary _decodeLibrary(String raw) {
  final decoded = jsonDecode(raw);
  if (decoded is! Map<String, dynamic>) {
    throw const FormatException('Dữ liệu công nghệ Excel không hợp lệ.');
  }
  return ClearerLibrary.fromJson(decoded);
}

String _encodeLibrary(ClearerLibrary library) => jsonEncode(library.toJson());

/// Lưu offline các công nghệ nhập từ file Excel.
class ClearerTechStorage {
  ClearerTechStorage._();

  static final ClearerTechStorage instance = ClearerTechStorage._();

  static const String _fileName = 'clearer_technologies.json';

  Directory? _baseDir;
  ClearerLibrary? _cache;

  @visibleForTesting
  void setBaseDirForTest(Directory? dir) {
    _baseDir = dir;
    _cache = null;
  }

  Future<File> _file() async {
    _baseDir ??= await getApplicationDocumentsDirectory();
    return File(p.join(_baseDir!.path, _fileName));
  }

  Future<ClearerLibrary> load() async {
    final cached = _cache;
    if (cached != null) return cached;
    return _cache = await SafeJsonFile.read<ClearerLibrary>(
          await _file(),
          (raw) => raw.length > 64 * 1024
              ? compute(_decodeLibrary, raw)
              : _decodeLibrary(raw),
        ) ??
        const ClearerLibrary();
  }

  Future<void> save(ClearerLibrary library) async {
    final encoded = library.count > 60
        ? await compute(_encodeLibrary, library)
        : _encodeLibrary(library);
    await SafeJsonFile.write(await _file(), encoded);
    _cache = library;
  }
}
