import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../models/note_item.dart';

/// Lưu trữ offline cho mục Ghi chú xưởng dệt.
class NoteStorage {
  NoteStorage._();

  static final NoteStorage instance = NoteStorage._();

  static const String _dataFileName = 'notes.json';

  Future<File> _getDataFile() async {
    final dir = await getApplicationDocumentsDirectory();
    return File(p.join(dir.path, _dataFileName));
  }

  Future<List<NoteItem>> loadAll() async {
    try {
      final file = await _getDataFile();
      if (!await file.exists()) return [];

      final content = await file.readAsString();
      if (content.trim().isEmpty) return [];

      final decoded = jsonDecode(content);
      if (decoded is! List) return [];

      final notes = decoded
          .whereType<Map>()
          .map((e) => NoteItem.fromJson(Map<String, dynamic>.from(e)))
          .toList();

      _sortNotes(notes);
      return notes;
    } catch (_) {
      return [];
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
    await file.writeAsString(jsonEncode(jsonList), flush: true);
  }

  Future<NoteItem> saveNote({
    NoteItem? existing,
    required String title,
    required String content,
    required int colorIndex,
    required bool isPinned,
  }) async {
    final now = DateTime.now();
    final id = existing?.id ?? 'note_${now.microsecondsSinceEpoch}';

    final note = NoteItem(
      id: id,
      title: title.trim(),
      content: content.trim(),
      colorIndex: colorIndex,
      isPinned: isPinned,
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
    return note;
  }

  Future<void> deleteNote(String id) async {
    final notes = await loadAll();
    notes.removeWhere((e) => e.id == id);
    await _writeAll(notes);
  }

  Future<void> togglePin(NoteItem note) async {
    await saveNote(
      existing: note,
      title: note.title,
      content: note.content,
      colorIndex: note.colorIndex,
      isPinned: !note.isPinned,
    );
  }
}
