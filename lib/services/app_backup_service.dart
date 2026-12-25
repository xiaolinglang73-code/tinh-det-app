import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;

import '../models/ai_chat_message.dart';
import '../models/calculation_history.dart';
import '../models/clearer_tech.dart';
import '../models/note_item.dart';
import '../models/speed_entry.dart';
import '../models/technology_item.dart';
import 'ai_chat_storage.dart';
import 'calculation_history_storage.dart';
import 'clearer_tech_storage.dart';
import 'note_storage.dart';
import 'speed_storage.dart';
import 'technology_storage.dart';

class BackupPreview {
  final DateTime? exportedAt;
  final List<TechnologyItem> technologies;
  final List<NoteItem> notes;
  final SpeedDataset speedDataset;
  final List<CalculationHistoryItem> calcHistory;
  final List<AiChatSession> aiChatSessions;

  /// `false` khi bản sao lưu cũ chưa có mục này: khôi phục không được xóa mục
  /// đang có trong máy.
  final bool hasCalcHistory;
  final bool hasAiChat;
  final Map<String, Uint8List> techImages;
  final Map<String, Uint8List> noteImages;
  final Map<String, Uint8List> aiChatImages;

  /// `null` khi bản sao lưu được tạo trước khi app có kho công nghệ Excel.
  final ClearerLibrary? clearerLibrary;

  const BackupPreview({
    required this.exportedAt,
    required this.technologies,
    required this.notes,
    required this.speedDataset,
    this.calcHistory = const [],
    this.aiChatSessions = const [],
    this.hasCalcHistory = true,
    this.hasAiChat = true,
    required this.techImages,
    required this.noteImages,
    this.aiChatImages = const {},
    this.clearerLibrary,
  });

  int get techCount => technologies.length;
  int get noteCount => notes.length;
  int get speedCount => speedDataset.entries.length;
  int get calcHistoryCount => calcHistory.length;
  int get excelTechCount => clearerLibrary?.count ?? 0;
  int get aiChatCount => aiChatSessions.length;
  int get imageCount =>
      techImages.length + noteImages.length + aiChatImages.length;
}

class BackupRestoreResult {
  final int techCount;
  final int noteCount;
  final int speedCount;
  final int calcHistoryCount;
  final int aiChatCount;
  final int imageCount;

  const BackupRestoreResult({
    required this.techCount,
    required this.noteCount,
    required this.speedCount,
    this.calcHistoryCount = 0,
    this.aiChatCount = 0,
    required this.imageCount,
  });
}

Uint8List _encodeBackupZipIsolate(Map<String, Object?> payload) {
  final archive = Archive();
  final jsonEntries = payload['json']! as Map<String, Object?>;
  for (final entry in jsonEntries.entries) {
    final bytes = utf8.encode(jsonEncode(entry.value));
    archive.addFile(ArchiveFile(entry.key, bytes.length, bytes));
  }
  final binaryEntries = payload['files']! as Map<String, Uint8List>;
  for (final entry in binaryEntries.entries) {
    final data = entry.value;
    archive.addFile(ArchiveFile(entry.key, data.length, data));
  }
  final encoded = ZipEncoder().encode(archive, level: Deflate.BEST_SPEED);
  if (encoded == null) {
    throw StateError('Không thể tạo file nén sao lưu.');
  }
  return Uint8List.fromList(encoded);
}

BackupPreview _inspectBackupZipBytes(Uint8List bytes) {
  final Archive archive;
  try {
    archive = ZipDecoder().decodeBytes(bytes);
  } catch (_) {
    throw const FormatException('File sao lưu .zip không hợp lệ hoặc bị hỏng.');
  }

  Map<String, dynamic>? manifest;
  List<TechnologyItem> technologies = const [];
  List<NoteItem> notes = const [];
  SpeedDataset speedDataset = const SpeedDataset();
  List<CalculationHistoryItem> calcHistory = const [];
  List<AiChatSession> aiChatSessions = const [];
  final techImages = <String, Uint8List>{};
  final noteImages = <String, Uint8List>{};
  final aiChatImages = <String, Uint8List>{};
  ClearerLibrary? clearerLibrary;

  var hasKnownPayload = false;
  var hasCalcHistory = false;
  var hasAiChat = false;

  for (final file in archive.files) {
    if (!file.isFile) continue;
    final normalizedName = file.name.replaceAll('\\', '/');
    final rawContent = file.content;
    if (rawContent is! List<int>) continue;

    if (normalizedName == 'manifest.json') {
      final decoded = jsonDecode(utf8.decode(rawContent));
      if (decoded is Map<String, dynamic>) {
        manifest = decoded;
        if (decoded['app'] == 'YIDOAN') hasKnownPayload = true;
      }
    } else if (normalizedName == 'technologies.json') {
      final decoded = jsonDecode(utf8.decode(rawContent));
      if (decoded is List) {
        technologies = decoded
            .whereType<Map>()
            .map((e) => TechnologyItem.fromJson(Map<String, dynamic>.from(e)))
            .toList();
        hasKnownPayload = true;
      }
    } else if (normalizedName == 'notes.json') {
      final decoded = jsonDecode(utf8.decode(rawContent));
      if (decoded is List) {
        notes = decoded
            .whereType<Map>()
            .map((e) => NoteItem.fromJson(Map<String, dynamic>.from(e)))
            .toList();
        hasKnownPayload = true;
      }
    } else if (normalizedName == 'speed_table.json') {
      final decoded = jsonDecode(utf8.decode(rawContent));
      if (decoded is Map) {
        speedDataset = SpeedDataset.fromJson(
          Map<String, dynamic>.from(decoded),
        );
        hasKnownPayload = true;
      }
    } else if (normalizedName == 'calculation_history.json') {
      final decoded = jsonDecode(utf8.decode(rawContent));
      if (decoded is List) {
        hasCalcHistory = true;
        calcHistory = decoded
            .whereType<Map>()
            .map(
              (e) => CalculationHistoryItem.fromJson(
                Map<String, dynamic>.from(e),
              ),
            )
            .toList();
        hasKnownPayload = true;
      }
    } else if (normalizedName == 'ai_chat_history.json') {
      final decoded = jsonDecode(utf8.decode(rawContent));
      if (decoded is List) {
        hasAiChat = true;
        aiChatSessions = decoded
            .whereType<Map>()
            .map((e) => AiChatSession.fromJson(Map<String, dynamic>.from(e)))
            .toList();
        hasKnownPayload = true;
      }
    } else if (normalizedName == 'clearer_technologies.json') {
      final decoded = jsonDecode(utf8.decode(rawContent));
      if (decoded is Map) {
        clearerLibrary =
            ClearerLibrary.fromJson(Map<String, dynamic>.from(decoded));
        hasKnownPayload = true;
      }
    } else if (normalizedName.startsWith('tech_images/')) {
      final base = p.basename(normalizedName);
      if (base.isNotEmpty) {
        techImages[base] = Uint8List.fromList(rawContent);
      }
    } else if (normalizedName.startsWith('note_images/')) {
      final base = p.basename(normalizedName);
      if (base.isNotEmpty) {
        noteImages[base] = Uint8List.fromList(rawContent);
      }
    } else if (normalizedName.startsWith('ai_chat_images/')) {
      final base = p.basename(normalizedName);
      if (base.isNotEmpty) {
        aiChatImages[base] = Uint8List.fromList(rawContent);
      }
    }
  }

  if (!hasKnownPayload) {
    throw const FormatException(
      'File .zip này không phải bản sao lưu của ứng dụng YIDOAN.',
    );
  }

  return BackupPreview(
    exportedAt: DateTime.tryParse((manifest?['exportedAt'] as String?) ?? ''),
    technologies: technologies,
    notes: notes,
    speedDataset: speedDataset,
    calcHistory: calcHistory,
    aiChatSessions: aiChatSessions,
    hasCalcHistory: hasCalcHistory,
    hasAiChat: hasAiChat,
    techImages: techImages,
    noteImages: noteImages,
    aiChatImages: aiChatImages,
    clearerLibrary: clearerLibrary,
  );
}

/// Đóng gói và khôi phục toàn bộ dữ liệu offline (Công nghệ + ảnh, Ghi chú + ảnh,
/// Bảng tốc độ, Lịch sử tính toán & Lịch sử chat AI + ảnh chụp máy) thành file `.zip`.
/// Đóng gói và giải mã `.zip` được đẩy sang background isolate để tránh khựng UI.
class AppBackupService {
  AppBackupService._();

  static final AppBackupService instance = AppBackupService._();

  Future<Uint8List> exportZipBytes() async {
    final technologies = await TechnologyStorage.instance.loadAll();
    final notes = await NoteStorage.instance.loadAll();
    final speedDataset = await SpeedStorage.instance.loadDataset();
    final calcHistory = await CalculationHistoryStorage.instance.loadAll();
    final aiSessions = await AiChatStorage.instance.loadAllSessions();

    final clearerLibrary = await ClearerTechStorage.instance.load();

    final techDir = await TechnologyStorage.instance.getImagesDir();
    final noteDir = await NoteStorage.instance.getImagesDir();
    final aiChatDir = await AiChatStorage.instance.getImagesDir();

    final filesMap = <String, Uint8List>{};
    var imageCount = 0;

    for (final item in technologies) {
      for (final imgName in item.imageFileNames) {
        final safeName = p.basename(imgName);
        if (safeName.isEmpty) continue;
        final archivePath = 'tech_images/$safeName';
        if (filesMap.containsKey(archivePath)) continue;
        final file = File(p.join(techDir.path, safeName));
        if (await file.exists()) {
          filesMap[archivePath] = await file.readAsBytes();
          imageCount++;
        }
      }
    }

    for (final note in notes) {
      for (final imgName in note.imageFileNames) {
        final safeName = p.basename(imgName);
        if (safeName.isEmpty) continue;
        final archivePath = 'note_images/$safeName';
        if (filesMap.containsKey(archivePath)) continue;
        final file = File(p.join(noteDir.path, safeName));
        if (await file.exists()) {
          filesMap[archivePath] = await file.readAsBytes();
          imageCount++;
        }
      }
    }

    final exportedAiNames = <String>{};
    for (final session in aiSessions) {
      for (final msg in session.messages) {
        for (final att in msg.attachments) {
          if (att.isReference) continue;
          final safeName = att.effectiveFileName;
          if (safeName.isEmpty || !exportedAiNames.add(safeName)) continue;
          final file = File(p.join(aiChatDir.path, safeName));
          final targetFile =
              await file.exists() ? file : File(att.filePath);
          if (await targetFile.exists()) {
            filesMap['ai_chat_images/$safeName'] =
                await targetFile.readAsBytes();
            imageCount++;
          }
        }
      }
    }

    final jsonMap = <String, Object?>{
      'technologies.json': technologies.map((e) => e.toJson()).toList(),
      'notes.json': notes.map((e) => e.toJson()).toList(),
      'speed_table.json': speedDataset.toJson(),
      'calculation_history.json': calcHistory.map((e) => e.toJson()).toList(),
      'ai_chat_history.json': aiSessions.map((e) => e.toJson()).toList(),
      'clearer_technologies.json': clearerLibrary.toJson(),
      'manifest.json': {
        'app': 'YIDOAN',
        'version': 2,
        'exportedAt': DateTime.now().toIso8601String(),
        'techCount': technologies.length,
        'noteCount': notes.length,
        'speedCount': speedDataset.entries.length,
        'calcHistoryCount': calcHistory.length,
        'aiChatCount': aiSessions.length,
        'imageCount': imageCount,
      },
    };

    return compute(_encodeBackupZipIsolate, <String, Object?>{
      'json': jsonMap,
      'files': filesMap,
    });
  }

  /// Bảng có ở cả hai nơi thì giữ bản nhập sau cùng.
  static ClearerLibrary _mergeLibraries(
    ClearerLibrary current,
    ClearerLibrary restored,
  ) {
    final importedAt = {for (final s in current.sheets) s.name: s.importedAt};
    return current.withSheets([
      for (final s in restored.sheets)
        if (importedAt[s.name]?.isBefore(s.importedAt) ?? true) s,
    ]);
  }

  BackupPreview inspectZipBytes(Uint8List bytes) =>
      _inspectBackupZipBytes(bytes);

  Future<BackupPreview> inspectZipBytesAsync(Uint8List bytes) =>
      compute(_inspectBackupZipBytes, bytes);

  Future<BackupRestoreResult> restoreFromPreview(
    BackupPreview preview, {
    required bool replaceExisting,
  }) async {
    final techDir = await TechnologyStorage.instance.getImagesDir();
    final noteDir = await NoteStorage.instance.getImagesDir();
    final aiChatDir = await AiChatStorage.instance.getImagesDir();

    for (final entry in preview.techImages.entries) {
      final dest = File(p.join(techDir.path, p.basename(entry.key)));
      await dest.writeAsBytes(entry.value, flush: true);
    }
    for (final entry in preview.noteImages.entries) {
      final dest = File(p.join(noteDir.path, p.basename(entry.key)));
      await dest.writeAsBytes(entry.value, flush: true);
    }
    for (final entry in preview.aiChatImages.entries) {
      final dest = File(p.join(aiChatDir.path, p.basename(entry.key)));
      await dest.writeAsBytes(entry.value, flush: true);
    }

    late final List<TechnologyItem> nextTechs;
    late final List<NoteItem> nextNotes;
    late final SpeedDataset nextSpeed;
    late final List<CalculationHistoryItem> nextCalcHistory;
    late final List<AiChatSession> nextAiSessions;

    if (replaceExisting) {
      nextTechs = preview.technologies;
      nextNotes = preview.notes;
      nextSpeed = preview.speedDataset;
      nextCalcHistory = preview.hasCalcHistory
          ? preview.calcHistory
          : await CalculationHistoryStorage.instance.loadAll();
      nextAiSessions = preview.hasAiChat
          ? preview.aiChatSessions
          : await AiChatStorage.instance.loadAllSessions();
    } else {
      final curTechs = await TechnologyStorage.instance.loadAll();
      final techMap = <String, TechnologyItem>{
        for (final t in curTechs) t.id: t,
      };
      // Mục có ở cả hai nơi thì giữ bản sửa sau cùng.
      for (final t in preview.technologies) {
        final current = techMap[t.id];
        if (current == null || t.updatedAt.isAfter(current.updatedAt)) {
          techMap[t.id] = t;
        }
      }
      nextTechs = techMap.values.toList();

      final curNotes = await NoteStorage.instance.loadAll();
      final noteMap = <String, NoteItem>{for (final n in curNotes) n.id: n};
      for (final n in preview.notes) {
        final current = noteMap[n.id];
        if (current == null || n.updatedAt.isAfter(current.updatedAt)) {
          noteMap[n.id] = n;
        }
      }
      nextNotes = noteMap.values.toList();

      final curSpeed = await SpeedStorage.instance.loadDataset();
      final mergedEntries = SpeedEntry.merge(
        curSpeed.entries,
        preview.speedDataset.entries,
        keepExisting: (current, restored) =>
            !restored.updatedAt.isAfter(current.updatedAt),
      );
      final sheetMap = <String, SpeedSheetSummary>{
        for (final s in curSpeed.sheets) s.name: s,
        for (final s in preview.speedDataset.sheets) s.name: s,
      };
      nextSpeed = SpeedDataset(
        sourceFileName: preview.speedDataset.sourceFileName.isNotEmpty
            ? preview.speedDataset.sourceFileName
            : curSpeed.sourceFileName,
        importedAt: preview.speedDataset.importedAt ?? curSpeed.importedAt,
        sheets: sheetMap.values
            .map(
              (s) => SpeedSheetSummary(
                name: s.name,
                bannerNote: s.bannerNote,
                rowCount: mergedEntries
                    .where((e) => e.sheetName == s.name)
                    .length,
                hasHeader: s.hasHeader,
              ),
            )
            .where((s) => s.rowCount > 0)
            .toList(),
        entries: mergedEntries,
      );

      final curCalc = await CalculationHistoryStorage.instance.loadAll();
      final calcKeySet = <String>{};
      final mergedCalc = <CalculationHistoryItem>[];
      for (final item in [...curCalc, ...preview.calcHistory]) {
        final key =
            '${item.timestamp.toIso8601String()}|${item.formulaTitle}|${item.resultSummary}';
        if (calcKeySet.add(key)) {
          mergedCalc.add(item);
        }
      }
      mergedCalc.sort((a, b) => b.timestamp.compareTo(a.timestamp));
      nextCalcHistory = mergedCalc;

      final curAi = await AiChatStorage.instance.loadAllSessions();
      final aiMap = <String, AiChatSession>{
        for (final s in curAi) s.id: s,
      };
      for (final s in preview.aiChatSessions) {
        final current = aiMap[s.id];
        if (current == null || s.updatedAt.isAfter(current.updatedAt)) {
          aiMap[s.id] = s;
        }
      }
      nextAiSessions = aiMap.values.toList();
    }

    await TechnologyStorage.instance.replaceAllItems(nextTechs);
    await NoteStorage.instance.replaceAllNotes(nextNotes);
    await SpeedStorage.instance.saveDataset(nextSpeed);
    await CalculationHistoryStorage.instance.saveAll(nextCalcHistory);
    await AiChatStorage.instance.replaceAllSessions(nextAiSessions);
    final restoredLibrary = preview.clearerLibrary;
    if (restoredLibrary != null) {
      await ClearerTechStorage.instance.save(
        replaceExisting
            ? restoredLibrary
            : _mergeLibraries(
                await ClearerTechStorage.instance.load(),
                restoredLibrary,
              ),
      );
    }

    return BackupRestoreResult(
      techCount: nextTechs.length,
      noteCount: nextNotes.length,
      speedCount: nextSpeed.entries.length,
      calcHistoryCount: nextCalcHistory.length,
      aiChatCount: nextAiSessions.length,
      imageCount: preview.imageCount,
    );
  }
}
