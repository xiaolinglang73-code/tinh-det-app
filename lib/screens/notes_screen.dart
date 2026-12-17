import 'package:material_ui/material_ui.dart';

import '../models/note_item.dart';
import '../services/note_storage.dart';
import '../theme/app_theme.dart';
import '../utils/vietnamese_search.dart';
import '../widgets/modern_controls.dart';
import 'note_form_screen.dart';

class NotesScreen extends StatefulWidget {
  final VoidCallback? onDataChanged;

  const NotesScreen({super.key, this.onDataChanged});

  @override
  State<NotesScreen> createState() => _NotesScreenState();
}

class _NotesScreenState extends State<NotesScreen> {
  final TextEditingController _searchController = TextEditingController();
  List<NoteItem> _notes = [];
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

  Future<void> _loadNotes() async {
    final notes = await NoteStorage.instance.loadAll();
    if (!mounted) return;
    setState(() {
      _notes = notes;
      _isLoading = false;
    });
    widget.onDataChanged?.call();
  }

  List<NoteItem> get _filteredNotes {
    if (_query.trim().isEmpty) return _notes;
    return _notes.where((note) {
      return VietnameseSearch.matchScore(
            query: _query,
            name: note.title,
            note: note.content,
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
    await NoteStorage.instance.deleteNote(note.id);
    await _loadNotes();
  }

  Future<void> _togglePin(NoteItem note) async {
    await NoteStorage.instance.togglePin(note);
    await _loadNotes();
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
          title: const Text(
            'Ghi chú xưởng dệt',
            style: TextStyle(fontWeight: FontWeight.w800),
          ),
          centerTitle: false,
          actions: [
            if (_notes.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(right: 16),
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: const Color.fromRGBO(249, 115, 22, 0.14),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      '${_notes.length} ghi chú',
                      style: const TextStyle(
                        color: AppTheme.orangeAccent,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
        floatingActionButton: Padding(
          padding: const EdgeInsets.only(bottom: 74),
          child: GradientPillButton(
            label: 'Thêm ghi chú',
            icon: Icons.edit_note_rounded,
            gradient: AppTheme.noteGradient,
            onPressed: () => _openForm(),
          ),
        ),
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
              child: TextField(
                controller: _searchController,
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  hintText: 'Tìm nhanh ghi chú (có dấu hoặc không dấu)...',
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: _query.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear_rounded),
                          onPressed: () => _searchController.clear(),
                        )
                      : null,
                  filled: true,
                  fillColor: isDark ? const Color(0xFF162033) : Colors.white,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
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
                                  decoration: const BoxDecoration(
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
                                  'Ghi lại thông số máy, lưu ý ca làm, công thức hay dùng để tra cứu nhanh bất cứ lúc nào.',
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
                                  const EdgeInsets.fromLTRB(16, 4, 16, 148),
                              itemCount: items.length,
                              separatorBuilder: (context, index) =>
                                  const SizedBox(height: 12),
                              itemBuilder: (context, index) {
                                final note = items[index];
                                final palette =
                                    NotePalette.byIndex(note.colorIndex);

                                return Card(
                                  color:
                                      isDark ? palette.darkBg : palette.lightBg,
                                  elevation: 0,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(18),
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
                                    borderRadius: BorderRadius.circular(18),
                                    onTap: () => _openForm(note),
                                    child: Padding(
                                      padding: const EdgeInsets.all(16),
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
                                          const SizedBox(height: 10),
                                          Row(
                                            children: [
                                              if (note.isPinned) ...[
                                                Icon(
                                                  Icons.star_rounded,
                                                  size: 14,
                                                  color: palette.accent,
                                                ),
                                                const SizedBox(width: 4),
                                                Text(
                                                  'Đã ghim • ',
                                                  style: theme
                                                      .textTheme.labelSmall
                                                      ?.copyWith(
                                                    color: palette.accent,
                                                    fontWeight: FontWeight.w700,
                                                  ),
                                                ),
                                              ],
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
