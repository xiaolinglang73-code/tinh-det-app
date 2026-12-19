import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../models/note_item.dart';
import '../services/note_storage.dart';
import '../theme/app_theme.dart';
import '../utils/vietnamese_search.dart';
import '../widgets/cached_file_thumb.dart';
import '../widgets/liquid_glass.dart';
import '../widgets/modern_controls.dart';
import 'note_form_screen.dart';

class NotesScreen extends StatefulWidget {
  final VoidCallback? onDataChanged;

  const NotesScreen({super.key, this.onDataChanged});

  @override
  State<NotesScreen> createState() => NotesScreenState();
}

class NotesScreenState extends State<NotesScreen> {
  final TextEditingController _searchController = TextEditingController();
  List<NoteItem> _notes = [];
  Directory? _imagesDir;
  bool _isLoading = true;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _loadNotes();
    _searchController.addListener(() {
      setState(() {
        _query = _searchController.text;
      });
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> reloadData() => _loadNotes();

  Future<void> _loadNotes() async {
    try {
      final dir = await NoteStorage.instance.getImagesDir();
      final notes = await NoteStorage.instance.loadAll();
      if (!mounted) return;
      setState(() {
        _imagesDir = dir;
        _notes = notes;
        _isLoading = false;
      });
      widget.onDataChanged?.call();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
      });
    }
  }

  List<NoteItem> get _filteredNotes {
    final qNorm = VietnameseSearch.normalize(_query);
    if (qNorm.isEmpty) return _notes;
    final compactQ = qNorm.replaceAll(RegExp(r'[\s\-_/]+'), '');
    final tokens = qNorm.split(' ').where((t) => t.isNotEmpty).toList();
    return _notes.where((note) {
      return VietnameseSearch.scorePrepared(
            normalizedQuery: qNorm,
            compactQuery: compactQ,
            tokens: tokens,
            normalizedName: note.normalizedTitle,
            normalizedNote: note.normalizedContent,
          ) >
          0;
    }).toList();
  }

  Future<void> _openForm([NoteItem? existing]) async {
    final saved = await Navigator.of(context).push<NoteItem>(
      MaterialPageRoute(
        builder: (_) => NoteFormScreen(existingNote: existing),
      ),
    );
    if (saved != null) {
      await _loadNotes();
    }
  }

  Future<void> _deleteNote(NoteItem note) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Xóa ghi chú?'),
        content: Text('Bạn có chắc muốn xóa ghi chú "${note.title}" không?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(dialogContext).colorScheme.error,
              foregroundColor: Theme.of(dialogContext).colorScheme.onError,
            ),
            child: const Text('Xóa'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;
    await NoteStorage.instance.deleteNote(note);
    await _loadNotes();
  }

  Future<void> _togglePin(NoteItem note) async {
    await NoteStorage.instance.togglePin(note);
    await _loadNotes();
  }

  void _openNotePhotos(NoteItem note, int initialIndex) {
    if (_imagesDir == null || note.imageFileNames.isEmpty) return;
    final files = note.imageFileNames
        .map((n) => File('${_imagesDir!.path}${Platform.pathSeparator}$n'))
        .toList();
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => NotePhotoGalleryScreen(
          title: note.title,
          files: files,
          initialIndex: initialIndex,
        ),
      ),
    );
  }

  String _formatDate(DateTime dt) {
    final d = dt.day.toString().padLeft(2, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    return '$d/$m • $hh:$mm';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final items = _filteredNotes;

    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          title: Row(
            children: [
              const Flexible(
                child: Text(
                  'Ghi chú xưởng dệt',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (_notes.isNotEmpty) ...[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: AppTheme.orangeAccent.withAlpha(32),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    '${_notes.length}',
                    style: TextStyle(
                      color: AppTheme.orangeAccent,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ],
          ),
          centerTitle: false,
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: GradientPillButton(
                label: 'Thêm ghi chú',
                icon: Icons.edit_note_rounded,
                gradient: AppTheme.noteGradient,
                compact: true,
                onPressed: () => _openForm(),
              ),
            ),
          ],
        ),
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
              child: LiquidGlassSurface(
                enableBlur: true,
                borderRadius: 17,
                tintColor: AppTheme.orangeAccent,
                child: TextField(
                  controller: _searchController,
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    hintText: 'Tìm nhanh ghi chú (có dấu hoặc không dấu)...',
                    prefixIcon: const Icon(Icons.search_rounded),
                    fillColor: Colors.transparent,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    suffixIcon: _query.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear_rounded),
                            onPressed: () => _searchController.clear(),
                          )
                        : null,
                  ),
                ),
              ),
            ),
            Expanded(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : _notes.isEmpty
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(32),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(20),
                                  decoration: BoxDecoration(
                                    gradient: AppTheme.noteGradient,
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(
                                    Icons.sticky_note_2_outlined,
                                    size: 42,
                                    color: Colors.white,
                                  ),
                                ),
                                const SizedBox(height: 16),
                                Text(
                                  'Chưa có ghi chú nào',
                                  style: theme.textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'Ghi lại thông số máy, đính kèm ảnh chụp thực tế để tra cứu nhanh bất cứ lúc nào.',
                                  textAlign: TextAlign.center,
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    color: colorScheme.onSurfaceVariant,
                                  ),
                                ),
                                const SizedBox(height: 20),
                                GradientPillButton(
                                  label: 'Tạo ghi chú đầu tiên',
                                  icon: Icons.add_rounded,
                                  gradient: AppTheme.noteGradient,
                                  onPressed: () => _openForm(),
                                ),
                              ],
                            ),
                          ),
                        )
                      : items.isEmpty
                          ? Center(
                              child: Text(
                                'Không tìm thấy ghi chú "$_query"',
                                style: theme.textTheme.titleSmall?.copyWith(
                                  color: colorScheme.onSurfaceVariant,
                                ),
                              ),
                            )
                          : ListView.separated(
                              padding:
                                  const EdgeInsets.fromLTRB(16, 4, 16, 108),
                              itemCount: items.length,
                              separatorBuilder: (context, index) =>
                                  const SizedBox(height: 12),
                              itemBuilder: (context, index) {
                                final note = items[index];
                                final palette =
                                    NotePalette.byIndex(note.colorIndex);
                                final hasPhotos =
                                    note.imageFileNames.isNotEmpty &&
                                        _imagesDir != null;

                                return Card(
                                  color:
                                      isDark ? palette.darkBg : palette.lightBg,
                                  elevation: 0,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(20),
                                    side: BorderSide(
                                      color: Color.fromRGBO(
                                        (palette.accent.r * 255).round(),
                                        (palette.accent.g * 255).round(),
                                        (palette.accent.b * 255).round(),
                                        0.35,
                                      ),
                                    ),
                                  ),
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(20),
                                    onTap: () => _openForm(note),
                                    child: Padding(
                                      padding: const EdgeInsets.all(15),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Container(
                                                width: 10,
                                                height: 10,
                                                margin: const EdgeInsets.only(
                                                  top: 6,
                                                  right: 10,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: palette.accent,
                                                  shape: BoxShape.circle,
                                                ),
                                              ),
                                              Expanded(
                                                child: Text(
                                                  note.title,
                                                  style: theme
                                                      .textTheme.titleMedium
                                                      ?.copyWith(
                                                    fontWeight: FontWeight.w700,
                                                  ),
                                                ),
                                              ),
                                              IconButton(
                                                visualDensity:
                                                    VisualDensity.compact,
                                                icon: Icon(
                                                  note.isPinned
                                                      ? Icons.push_pin_rounded
                                                      : Icons.push_pin_outlined,
                                                  size: 20,
                                                  color: note.isPinned
                                                      ? palette.accent
                                                      : colorScheme
                                                          .onSurfaceVariant,
                                                ),
                                                tooltip: note.isPinned
                                                    ? 'Bỏ ghim'
                                                    : 'Ghim lên đầu',
                                                onPressed: () =>
                                                    _togglePin(note),
                                              ),
                                              IconButton(
                                                visualDensity:
                                                    VisualDensity.compact,
                                                icon: Icon(
                                                  Icons.delete_outline_rounded,
                                                  size: 20,
                                                  color: colorScheme
                                                      .onSurfaceVariant,
                                                ),
                                                tooltip: 'Xóa',
                                                onPressed: () =>
                                                    _deleteNote(note),
                                              ),
                                            ],
                                          ),
                                          if (note.content.isNotEmpty) ...[
                                            const SizedBox(height: 6),
                                            Text(
                                              note.content,
                                              maxLines: 4,
                                              overflow: TextOverflow.ellipsis,
                                              style: theme.textTheme.bodyMedium
                                                  ?.copyWith(height: 1.45),
                                            ),
                                          ],
                                          if (hasPhotos) ...[
                                            const SizedBox(height: 10),
                                            SizedBox(
                                              height: 78,
                                              child: ListView.separated(
                                                scrollDirection:
                                                    Axis.horizontal,
                                                itemCount:
                                                    note.imageFileNames.length,
                                                separatorBuilder:
                                                    (context, imgIdx) =>
                                                        const SizedBox(
                                                          width: 8,
                                                        ),
                                                itemBuilder: (context, imgIdx) {
                                                  final imgFile = File(
                                                    '${_imagesDir!.path}${Platform.pathSeparator}${note.imageFileNames[imgIdx]}',
                                                  );
                                                  return GestureDetector(
                                                    onTap: () =>
                                                        _openNotePhotos(
                                                      note,
                                                      imgIdx,
                                                    ),
                                                    child: ClipRRect(
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                        12,
                                                      ),
                                                      child: CachedFileThumb(
                                                        file: imgFile,
                                                        width: 78,
                                                        height: 78,
                                                        fallback: Container(
                                                          width: 78,
                                                          height: 78,
                                                          color: Colors.black12,
                                                          child: const Icon(
                                                            Icons
                                                                .broken_image_outlined,
                                                            size: 20,
                                                          ),
                                                        ),
                                                      ),
                                                    ),
                                                  );
                                                },
                                              ),
                                            ),
                                          ],
                                          const SizedBox(height: 10),
                                          Wrap(
                                            spacing: 8,
                                            crossAxisAlignment:
                                                WrapCrossAlignment.center,
                                            children: [
                                              if (note.isPinned)
                                                Row(
                                                  mainAxisSize:
                                                      MainAxisSize.min,
                                                  children: [
                                                    Icon(
                                                      Icons.star_rounded,
                                                      size: 14,
                                                      color: palette.accent,
                                                    ),
                                                    const SizedBox(width: 3),
                                                    Text(
                                                      'Đã ghim',
                                                      style: theme
                                                          .textTheme.labelSmall
                                                          ?.copyWith(
                                                        color: palette.accent,
                                                        fontWeight:
                                                            FontWeight.w700,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              if (note
                                                  .imageFileNames.isNotEmpty)
                                                Row(
                                                  mainAxisSize:
                                                      MainAxisSize.min,
                                                  children: [
                                                    Icon(
                                                      Icons
                                                          .photo_camera_outlined,
                                                      size: 13,
                                                      color: palette.accent,
                                                    ),
                                                    const SizedBox(width: 3),
                                                    Text(
                                                      '${note.imageFileNames.length} ảnh',
                                                      style: theme
                                                          .textTheme.labelSmall
                                                          ?.copyWith(
                                                        color: palette.accent,
                                                        fontWeight:
                                                            FontWeight.w700,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              Text(
                                                _formatDate(note.updatedAt),
                                                style: theme
                                                    .textTheme.labelSmall
                                                    ?.copyWith(
                                                  color: colorScheme
                                                      .onSurfaceVariant,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
            ),
          ],
        ),
      ),
    );
  }
}
