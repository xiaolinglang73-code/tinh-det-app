import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data' show BytesBuilder;

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../models/clearer_tech.dart';
import '../models/speed_entry.dart';
import 'clearer_tech_storage.dart';
import 'safe_json_file.dart';
import 'speed_excel_parser.dart';
import 'speed_storage.dart';

/// Lỗi cập nhật từ Google Drive, câu chữ hiện thẳng cho người dùng.
class DriveSyncException implements Exception {
  final String message;

  const DriveSyncException(this.message);

  @override
  String toString() => message;
}

/// Link Google Drive đã lưu và lần cập nhật gần nhất.
class DriveSyncConfig {
  final String link;

  /// Lần cuối app xem file trên Drive thành công, dù file có đổi hay không.
  final DateTime? checkedAt;

  /// Dấu của file đã nhập, để không đọc lại khi file chưa đổi.
  final String fingerprint;

  /// Dấu của file ít dòng hơn mà người dùng đã chọn không lấy.
  final String declined;

  const DriveSyncConfig({
    this.link = '',
    this.checkedAt,
    this.fingerprint = '',
    this.declined = '',
  });

  bool get isOn => link.isNotEmpty;

  Map<String, dynamic> toJson() => {
        'link': link,
        if (checkedAt != null) 'checkedAt': checkedAt!.toIso8601String(),
        'fingerprint': fingerprint,
        'declined': declined,
      };

  factory DriveSyncConfig.fromJson(Map<String, dynamic> json) =>
      DriveSyncConfig(
        link: json['link']?.toString() ?? '',
        checkedAt: DateTime.tryParse(json['checkedAt']?.toString() ?? ''),
        fingerprint: json['fingerprint']?.toString() ?? '',
        declined: json['declined']?.toString() ?? '',
      );
}

enum DriveSyncStatus { off, unchanged, updated, declined }

typedef DriveSyncResult = ({DriveSyncStatus status, int count});

/// Hỏi trước khi thay bằng file ít dòng hơn; [lines] là các bảng bị giảm.
typedef ConfirmShrinking = Future<bool> Function(List<String> lines);

const DriveSyncException _brokenFile = DriveSyncException(
  'File trên Google Drive bị lỗi, chưa đọc được. Dữ liệu cũ vẫn giữ nguyên.',
);

/// Lấy một file Excel từ link chia sẻ Google Drive. Mỗi loại dữ liệu có link và
/// lần cập nhật riêng.
abstract class DriveSync {
  final String _fileName;

  /// Tên dữ liệu trong câu báo, ví dụ "công nghệ".
  final String unit;

  DriveSync._(this._fileName, this.unit);

  static final DriveSync tech = _DriveTechSync();
  static final DriveSync speed = _DriveSpeedSync();

  static const int _maxBytes = 30 * 1024 * 1024;

  /// Ngắn hơn nhịp 5 phút của app một chút để không lỡ nhịp.
  static const Duration autoInterval = Duration(minutes: 4);

  Directory? _baseDir;
  DateTime? _lastAutoTry;
  bool _isRunning = false;

  @visibleForTesting
  Future<Uint8List> Function(Uri uri)? onDownloadOverride;

  @visibleForTesting
  void setBaseDirForTest(Directory? dir) {
    _baseDir = dir;
    _lastAutoTry = null;
    _isRunning = false;
  }

  Future<File> _file() async {
    _baseDir ??= await getApplicationDocumentsDirectory();
    return File(p.join(_baseDir!.path, _fileName));
  }

  Future<DriveSyncConfig> load() async =>
      await SafeJsonFile.read<DriveSyncConfig>(
        await _file(),
        (raw) => DriveSyncConfig.fromJson(
          Map<String, dynamic>.from(jsonDecode(raw) as Map),
        ),
      ) ??
      const DriveSyncConfig();

  Future<void> _save(DriveSyncConfig config) async =>
      SafeJsonFile.write(await _file(), jsonEncode(config.toJson()));

  Future<void> turnOff() => _save(const DriveSyncConfig());

  static final RegExp _idInPath = RegExp(r'/d/([\w-]{20,})');
  static final RegExp _id = RegExp(r'^[\w-]{20,}$');

  /// Các địa chỉ tải của một link chia sẻ, `null` nếu không phải link file.
  /// Chỉ ghép mã file vào địa chỉ của Google, không tải từ trang khác.
  static List<Uri>? downloadUris(String link) {
    final uri = Uri.tryParse(link.trim());
    if (uri == null ||
        (uri.host != 'drive.google.com' && uri.host != 'docs.google.com') ||
        uri.path.contains('/folders/')) {
      return null;
    }
    final id =
        _idInPath.firstMatch(uri.path)?.group(1) ?? uri.queryParameters['id'];
    if (id == null || !_id.hasMatch(id)) return null;
    final key = uri.queryParameters['resourcekey'];
    return [
      Uri.https('drive.google.com', '/uc', {
        'export': 'download',
        'id': id,
        if (key != null) 'resourcekey': key,
      }),
      // File đã được đổi thành Google Trang tính thì phải xuất ra .xlsx.
      if (uri.path.contains('/spreadsheets/'))
        Uri.https('docs.google.com', '/spreadsheets/d/$id/export', {
          'format': 'xlsx',
          if (key != null) 'resourcekey': key,
        }),
    ];
  }

  static bool _isXlsx(Uint8List b) =>
      b.length > 4 && b[0] == 0x50 && b[1] == 0x4B && b[2] == 3 && b[3] == 4;

  /// Dấu của nội dung file (FNV-1a 32 bit kèm độ dài), chỉ để biết có đổi không.
  static String _fingerprint(Uint8List bytes) {
    var hash = 0x811C9DC5;
    for (final b in bytes) {
      hash = ((hash ^ b) * 0x01000193) & 0xFFFFFFFF;
    }
    return '${bytes.length}-${hash.toRadixString(16)}';
  }

  Future<Uint8List> _get(Uri uri) async {
    if (onDownloadOverride != null) return onDownloadOverride!(uri);
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 15);
    try {
      final request = await client.getUrl(uri);
      final response = await request.close();
      if (response.statusCode != 200) return Uint8List(0);
      final bytes = BytesBuilder(copy: false);
      await for (final chunk in response) {
        bytes.add(chunk);
        if (bytes.length > _maxBytes) {
          throw const DriveSyncException('File trên Google Drive quá lớn.');
        }
      }
      return bytes.takeBytes();
    } finally {
      client.close(force: true);
    }
  }

  Future<Uint8List> _download(List<Uri> uris) async {
    try {
      for (final uri in uris) {
        final bytes = await _get(uri).timeout(const Duration(seconds: 60));
        if (_isXlsx(bytes)) return bytes;
      }
    } on DriveSyncException {
      rethrow;
    } on TimeoutException {
      throw const DriveSyncException(
        'Mạng chậm quá, chưa tải được file từ Google Drive.',
      );
    } catch (_) {
      throw const DriveSyncException(
        'Không tải được từ Google Drive. Kiểm tra mạng rồi thử lại.',
      );
    }
    // Google trả về trang web thay cho file khi link chưa được chia sẻ.
    throw const DriveSyncException(
      'Chưa mở được file. Kiểm tra link đã để "Bất kỳ ai có đường liên kết" và đúng là file Excel .xlsx.',
    );
  }

  /// Số dòng của từng bảng giảm hơn một phần mười, có thể là lưu nhầm bản cũ.
  static bool _isShrinking(int before, int after) =>
      (before - after) * 10 > before;

  /// Đọc file và ghi vào kho, trả về số dòng đã nhập; `null` khi người dùng
  /// không đồng ý thay bằng bản ít dòng hơn.
  Future<int?> _import(Uint8List bytes, ConfirmShrinking onShrinking);

  /// Xem file trên Drive và nhập nếu có thay đổi.
  ///
  /// [link] khác `null` là đang nối link mới: chỉ lưu link khi tải được.
  /// [force] nhập lại kể cả khi file chưa đổi.
  Future<DriveSyncResult> sync({
    required ConfirmShrinking onShrinking,
    String? link,
    bool force = false,
  }) async {
    if (_isRunning) return (status: DriveSyncStatus.unchanged, count: 0);
    _isRunning = true;
    try {
      final saved = await load();
      final config = link == null ? saved : DriveSyncConfig(link: link.trim());
      if (!config.isOn) return (status: DriveSyncStatus.off, count: 0);
      final uris = downloadUris(config.link);
      if (uris == null) {
        throw const DriveSyncException(
          'Đây không phải link file Google Drive. Trên Drive, bấm Chia sẻ rồi Sao chép đường liên kết của file Excel.',
        );
      }

      final bytes = await _download(uris);
      final fingerprint = _fingerprint(bytes);
      Future<void> remember({String? imported, String? declined}) => _save(
            DriveSyncConfig(
              link: config.link,
              checkedAt: DateTime.now(),
              fingerprint: imported ?? config.fingerprint,
              declined: declined ?? '',
            ),
          );

      if (!force && fingerprint == config.fingerprint) {
        await remember();
        return (status: DriveSyncStatus.unchanged, count: 0);
      }
      if (!force && fingerprint == config.declined) {
        await remember(declined: fingerprint);
        return (status: DriveSyncStatus.declined, count: 0);
      }

      final count = await _import(bytes, onShrinking);
      if (count == null) {
        await remember(declined: fingerprint);
        return (status: DriveSyncStatus.declined, count: 0);
      }
      await remember(imported: fingerprint);
      return (status: DriveSyncStatus.updated, count: count);
    } finally {
      _isRunning = false;
    }
  }

  /// Gọi khi mở app hoặc quay lại app. Lỗi mạng thì im lặng, dùng dữ liệu cũ.
  Future<DriveSyncResult?> autoSync({
    required ConfirmShrinking onShrinking,
  }) async {
    final now = DateTime.now();
    final last = _lastAutoTry;
    if (last != null && now.difference(last) < autoInterval) return null;
    _lastAutoTry = now;
    try {
      return await sync(onShrinking: onShrinking);
    } on DriveSyncException {
      _lastAutoTry = null; // Lần mở app sau thử lại ngay.
      return null;
    } catch (_) {
      return null;
    }
  }
}

List<ClearerSheet> _parseTech(Uint8List bytes) =>
    ClearerTechParser.parse(bytes, sourceFile: 'Google Drive');

class _DriveTechSync extends DriveSync {
  _DriveTechSync() : super._('drive_sync.json', 'công nghệ');

  @override
  Future<int?> _import(Uint8List bytes, ConfirmShrinking onShrinking) async {
    final List<ClearerSheet> sheets;
    try {
      sheets = await compute(_parseTech, bytes);
    } catch (_) {
      throw _brokenFile;
    }
    if (sheets.isEmpty) {
      throw const DriveSyncException(
        'File này không có bảng công nghệ. Nếu là bảng tốc độ, hãy dán link ở tab Tốc độ.',
      );
    }
    final storage = ClearerTechStorage.instance;
    final before = {
      for (final s in (await storage.load()).sheets) s.name: s.items.length,
    };
    final shrinking = [
      for (final s in sheets)
        if (DriveSync._isShrinking(before[s.name] ?? 0, s.items.length))
          '${s.shortName}: đang có ${before[s.name]}, file này có ${s.items.length}',
    ];
    if (shrinking.isNotEmpty && !await onShrinking(shrinking)) return null;
    // Đọc lại: trong lúc hỏi, người dùng có thể đã nhập file khác.
    await storage.save((await storage.load()).withSheets(sheets));
    return sheets.fold<int>(0, (sum, s) => sum + s.items.length);
  }
}

/// `null` khi là file công nghệ. Bảng ẩn hoặc bảng cũ chỉ đọc khi app đang có,
/// giống lựa chọn mặc định lúc nhập bằng tay.
ParsedSpeedWorkbook? _parseSpeed(({Uint8List bytes, Set<String> saved}) args) {
  if (ClearerTechParser.isTechWorkbook(args.bytes)) return null;
  final previews = SpeedExcelParser.inspectWorkbook(args.bytes);
  final workbook = SpeedExcelParser.parseSelectedSheets(
    args.bytes,
    selectedSheetNames: {
      for (final s in previews)
        if (!s.isLegacyHint || args.saved.contains(s.name)) s.name,
    },
  );
  for (final sheet in workbook.sheets) {
    for (final e in sheet.entries) {
      e.warmUp();
    }
  }
  return workbook;
}

class _DriveSpeedSync extends DriveSync {
  _DriveSpeedSync() : super._('drive_sync_speed.json', 'dòng tốc độ');

  @override
  Future<int?> _import(Uint8List bytes, ConfirmShrinking onShrinking) async {
    final storage = SpeedStorage.instance;
    final before = <String, int>{};
    for (final e in (await storage.loadDataset()).entries) {
      if (!e.isManual) before[e.sheetName] = (before[e.sheetName] ?? 0) + 1;
    }
    final ParsedSpeedWorkbook? workbook;
    try {
      workbook = await compute(
        _parseSpeed,
        (bytes: bytes, saved: before.keys.toSet()),
      );
    } catch (_) {
      throw _brokenFile;
    }
    if (workbook == null) {
      throw const DriveSyncException(
        'Đây là file công nghệ. Hãy dán link này ở tab Công nghệ.',
      );
    }
    final sheets = [
      for (final s in workbook.sheets)
        if (s.entries.isNotEmpty) s,
    ];
    if (sheets.isEmpty) {
      throw const DriveSyncException(
        'File này không có bảng tốc độ. Kiểm tra lại đúng file chưa.',
      );
    }
    final shrinking = [
      for (final s in sheets)
        if (DriveSync._isShrinking(before[s.name] ?? 0, s.entries.length))
          '${s.name}: đang có ${before[s.name]}, file này có ${s.entries.length}',
    ];
    if (shrinking.isNotEmpty && !await onShrinking(shrinking)) return null;
    await storage.saveDataset(
      _replaceSheets(await storage.loadDataset(), sheets),
    );
    return sheets.fold<int>(0, (sum, s) => sum + s.entries.length);
  }

  /// Thay trọn các bảng có trong file để dòng đã xóa trong Excel cũng mất theo.
  /// Dòng tự thêm hoặc sửa tay và các bảng khác giữ nguyên.
  static SpeedDataset _replaceSheets(
    SpeedDataset current,
    List<ParsedSpeedSheet> sheets,
  ) {
    final incoming = {for (final s in sheets) s.name};
    final entries = SpeedEntry.merge(
      [
        for (final e in SpeedEntry.withImportIds(current.entries))
          if (e.isManual || !incoming.contains(e.sheetName)) e,
      ],
      [for (final s in sheets) ...s.entries],
    );
    final counts = <String, int>{};
    for (final e in entries) {
      counts[e.sheetName] = (counts[e.sheetName] ?? 0) + 1;
    }
    final summaries = {
      for (final s in current.sheets) s.name: s,
      for (final s in sheets) s.name: s.toSummary(),
    };
    return SpeedDataset(
      sourceFileName: 'Google Drive',
      importedAt: DateTime.now(),
      sheets: [
        for (final s in summaries.values)
          if ((counts[s.name] ?? 0) > 0)
            SpeedSheetSummary(
              name: s.name,
              bannerNote: s.bannerNote,
              rowCount: counts[s.name]!,
              hasHeader: s.hasHeader,
            ),
      ],
      entries: entries,
    );
  }
}
