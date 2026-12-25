import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../models/note_item.dart';
import '../models/technology_item.dart';
import '../services/note_storage.dart';
import '../services/technology_storage.dart';
import '../theme/app_theme.dart';
import '../utils/vietnamese_search.dart';
import '../widgets/app_surface.dart';
import '../widgets/cached_file_thumb.dart';
import '../widgets/modern_controls.dart';
import 'note_form_screen.dart';
import 'technology_detail_screen.dart';
import 'technology_form_screen.dart';
import '../widgets/vivid.dart';

part 'notebook_cards.dart';

enum NotebookFilter {
  all('Tất cả'),
  technology('Ảnh CN'),
  notes('Ghi chú'),
  pinned('Đã ghim');

  final String label;
  const NotebookFilter(this.label);
}

/// Sổ tay: ảnh công nghệ và ghi chú chung một chỗ, tìm chung một ô.
class NotebookScreen extends StatefulWidget {
  final VoidCallback? onDataChanged;

  @visibleForTesting
  final List<TechnologyItem>? initialTechnologies;
  @visibleForTesting
  final List<NoteItem>? initialNotes;

  const NotebookScreen({
    super.key,
    this.onDataChanged,
    this.initialTechnologies,
    this.initialNotes,
  });

  @override
  State<NotebookScreen> createState() => NotebookScreenState();
}

class NotebookScreenState extends State<NotebookScreen> {
  final TextEditingController _searchController = TextEditingController();

  List<TechnologyItem> _technologies = const [];
  List<NoteItem> _notes = const [];
  Directory? _techImagesDir;
  Directory? _noteImagesDir;
  bool _isLoading = true;

  NotebookFilter _filter = NotebookFilter.all;
  String _query = '';
  String _tag = '';
  bool _sortByName = false;
  bool _isGridView = false;

  @override
  void initState() {
    super.initState();
    _searchController.addListener(() {
      if (_searchController.text != _query) {
        setState(() => _query = _searchController.text);
      }
    });
    if (widget.initialTechnologies != null || widget.initialNotes != null) {
      _technologies = widget.initialTechnologies ?? const [];
      _notes = widget.initialNotes ?? const [];
      _isLoading = false;
    } else {
      reloadData();
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> reloadData() async {
    try {
      final techDir = await TechnologyStorage.instance.getImagesDir();
      final noteDir = await NoteStorage.instance.getImagesDir();
      final techs = await TechnologyStorage.instance.loadAll();
      final notes = await NoteStorage.instance.loadAll();
      if (!mounted) return;
      setState(() {
        _techImagesDir = techDir;
        _noteImagesDir = noteDir;
        _technologies = techs;
        _notes = notes;
        _isLoading = false;
        if (_tag.isNotEmpty && !techs.any((t) => t.tag == _tag)) _tag = '';
      });
      widget.onDataChanged?.call();
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _push(Widget screen) async {
    await Navigator.of(context).push<Object?>(
      MaterialPageRoute<Object?>(
        builder: (_) => SectionScope(
          section: AppSection.notebook,
          child: screen,
        ),
      ),
    );
    if (mounted) await reloadData();
  }

  Future<void> _openTechnology(TechnologyItem item) async {
    final dir =
        _techImagesDir ?? await TechnologyStorage.instance.getImagesDir();
    if (!mounted) return;
    await _push(TechnologyDetailScreen(item: item, imagesDir: dir));
  }

  Future<void> _add() async {
    switch (_filter) {
      case NotebookFilter.technology:
        return _push(const TechnologyFormScreen());
      case NotebookFilter.notes:
        return _push(const NoteFormScreen());
      case NotebookFilter.all:
      case NotebookFilter.pinned:
        final screen = await showModalBottomSheet<Widget>(
          context: context,
          backgroundColor: Colors.transparent,
          builder: (_) => const _AddSheet(),
        );
        if (screen != null && mounted) await _push(screen);
    }
  }

  Future<void> _write(Future<void> Function() action) async {
    try {
      await action();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Chưa lưu được thay đổi. Vui lòng thử lại.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    await reloadData();
  }

  Future<void> _toggleTechnologyPin(TechnologyItem item) async {
    await _write(() => TechnologyStorage.instance.togglePin(item));
  }

  Future<void> _toggleNotePin(NoteItem note) async {
    await _write(() => NoteStorage.instance.togglePin(note));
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
    await _write(() => NoteStorage.instance.deleteNote(note));
  }

  File? _imageFile(Directory? dir, String name) =>
      dir == null ? null : File('${dir.path}${Platform.pathSeparator}$name');

  void _openNotePhotos(NoteItem note, int index) {
    final dir = _noteImagesDir;
    if (dir == null || note.imageFileNames.isEmpty) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => NotePhotoGalleryScreen(
          title: note.title,
          files: [for (final n in note.imageFileNames) _imageFile(dir, n)!],
          initialIndex: index,
        ),
      ),
    );
  }

  /// Lọc theo ô tìm kiếm; có từ khóa thì mục khớp nhất đứng trước.
  List<T> _search<T>(
    List<T> items,
    String Function(T) name,
    String Function(T) detail,
  ) {
    final q = VietnameseSearch.normalize(_query);
    if (q.isEmpty) return items;
    final compact = q.replaceAll(RegExp(r'[\s\-_/]+'), '');
    final tokens = q.split(' ').where((t) => t.isNotEmpty).toList();
    final scored = <({T item, int score, int order})>[];
    for (var i = 0; i < items.length; i++) {
      final score = VietnameseSearch.scorePrepared(
        normalizedQuery: q,
        compactQuery: compact,
        tokens: tokens,
        normalizedName: name(items[i]),
        normalizedNote: detail(items[i]),
      );
      if (score > 0) scored.add((item: items[i], score: score, order: i));
    }
    scored.sort((a, b) {
      final byScore = b.score.compareTo(a.score);
      return byScore != 0 ? byScore : a.order.compareTo(b.order);
    });
    return [for (final s in scored) s.item];
  }

  List<TechnologyItem> get _visibleTechnologies {
    if (_filter == NotebookFilter.notes) return const [];
    var items = _technologies;
    if (_filter == NotebookFilter.pinned) {
      items = items.where((e) => e.isPinned).toList();
    }
    if (_filter == NotebookFilter.technology) {
      if (_tag.isNotEmpty) items = items.where((e) => e.tag == _tag).toList();
      if (_sortByName) {
        items = [...items]..sort((a, b) {
            if (a.isPinned != b.isPinned) return a.isPinned ? -1 : 1;
            return VietnameseSearch.compareNatural(a.name, b.name);
          });
      }
    }
    return _search(items, (e) => e.normalizedName, (e) => e.normalizedMeta);
  }

  List<NoteItem> get _visibleNotes {
    if (_filter == NotebookFilter.technology) return const [];
    final items = _filter == NotebookFilter.pinned
        ? _notes.where((e) => e.isPinned).toList()
        : _notes;
    return _search(items, (e) => e.normalizedTitle, (e) => e.normalizedContent);
  }

  @override
  Widget build(BuildContext context) {
    final techs = _visibleTechnologies;
    final notes = _visibleNotes;

    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: vividAppBar(
          context,
          title: const Text('Sổ tay'),
          actions: [
            RoundIconButton(
              icon: Icons.photo_camera_outlined,
              tooltip: 'Chụp công nghệ',
              onPressed: () =>
                  _push(const TechnologyFormScreen(autoOpenCamera: true)),
            ),
            const SizedBox(width: 4),
            RoundIconButton(
              key: const ValueKey('notebook_add_button'),
              icon: Icons.add_rounded,
              tooltip: 'Thêm mới',
              primary: true,
              onPressed: _add,
            ),
            const SizedBox(width: 16),
          ],
          search: TextField(
            key: const ValueKey('notebook_search_field'),
            controller: _searchController,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: 'Tên ảnh công nghệ hoặc ghi chú',
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: _query.isEmpty
                  ? null
                  : IconButton(
                      icon: const Icon(Icons.clear_rounded),
                      tooltip: 'Xóa',
                      onPressed: _searchController.clear,
                    ),
            ),
          ),
        ),
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
              child: Wrap(
                spacing: 5,
                runSpacing: 5,
                children: [
                  for (final f in NotebookFilter.values)
                    QuickValuePill(
                      label: f.label,
                      selected: _filter == f,
                      onTap: () => setState(() => _filter = f),
                    ),
                ],
              ),
            ),
            Expanded(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : techs.isEmpty && notes.isEmpty
                      ? _buildEmpty()
                      : _buildContent(techs, notes),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmpty() {
    if (_query.trim().isNotEmpty) {
      return _EmptyMessage(title: 'Không tìm thấy "${_query.trim()}"');
    }
    return switch (_filter) {
      NotebookFilter.pinned => const _EmptyMessage(
          title: 'Chưa ghim mục nào',
          detail: 'Bấm biểu tượng ghim trên một mục để đưa vào đây.',
        ),
      NotebookFilter.notes => _EmptyMessage(
          title: 'Chưa có ghi chú nào',
          detail: 'Ghi thông số máy, bàn giao ca kèm ảnh chụp thực tế.',
          actionLabel: 'Thêm ghi chú',
          onAction: () => _push(const NoteFormScreen()),
        ),
      _ => _EmptyMessage(
          title: 'Chưa có ảnh công nghệ nào',
          detail: 'Chụp tờ công nghệ và đặt tên, lần sau gõ tên là hiện ảnh.',
          actionLabel: 'Chụp công nghệ',
          onAction: () =>
              _push(const TechnologyFormScreen(autoOpenCamera: true)),
        ),
    };
  }

  Widget _buildContent(List<TechnologyItem> techs, List<NoteItem> notes) {
    const side = EdgeInsets.symmetric(horizontal: 20);
    return CustomScrollView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      slivers: [
        if (_filter == NotebookFilter.technology)
          SliverPadding(
            padding: side.copyWith(bottom: 12),
            sliver: SliverToBoxAdapter(child: _buildTechnologyTools()),
          ),
        if (techs.isNotEmpty)
          SliverPadding(
            padding: side,
            sliver: _isGridView
                ? SliverGrid.builder(
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      crossAxisSpacing: 12,
                      mainAxisSpacing: 14,
                      mainAxisExtent: 176,
                    ),
                    itemCount: techs.length,
                    itemBuilder: (_, i) => _TechnologyGridCard(
                      item: techs[i],
                      cover: _cover(techs[i]),
                      onTap: () => _openTechnology(techs[i]),
                      onTogglePin: () => _toggleTechnologyPin(techs[i]),
                    ),
                  )
                : SliverList.builder(
                    itemCount: techs.length,
                    itemBuilder: (_, i) => _TechnologyRow(
                      item: techs[i],
                      cover: _cover(techs[i]),
                      onTap: () => _openTechnology(techs[i]),
                      onTogglePin: () => _toggleTechnologyPin(techs[i]),
                    ),
                  ),
          ),
        if (techs.isNotEmpty && notes.isNotEmpty)
          const SliverToBoxAdapter(child: SizedBox(height: 16)),
        SliverPadding(
          padding: side,
          sliver: SliverList.separated(
            itemCount: notes.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (_, i) {
              final note = notes[i];
              return _NoteCard(
                note: note,
                photos: [
                  if (_noteImagesDir != null)
                    for (final n in note.imageFileNames)
                      _imageFile(_noteImagesDir, n)!,
                ],
                onTap: () => _push(NoteFormScreen(existingNote: note)),
                onTogglePin: () => _toggleNotePin(note),
                onDelete: () => _deleteNote(note),
                onOpenPhoto: (index) => _openNotePhotos(note, index),
              );
            },
          ),
        ),
        SliverToBoxAdapter(
          child: SizedBox(height: 24 + MediaQuery.paddingOf(context).bottom),
        ),
      ],
    );
  }

  File? _cover(TechnologyItem item) => item.imageFileNames.isEmpty
      ? null
      : _imageFile(_techImagesDir, item.imageFileNames.first);

  Widget _buildTechnologyTools() {
    final tags = {
      for (final t in _technologies)
        if (t.tag.isNotEmpty) t.tag,
    };
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              QuickValuePill(
                label: 'Tên A–Z',
                selected: _sortByName,
                onTap: () => setState(() => _sortByName = !_sortByName),
              ),
              for (final tag in tags)
                QuickValuePill(
                  label: tag,
                  selected: _tag == tag,
                  onTap: () => setState(() => _tag = _tag == tag ? '' : tag),
                ),
            ],
          ),
        ),
        RoundIconButton(
          key: const ValueKey('notebook_view_toggle'),
          icon: _isGridView
              ? Icons.view_agenda_outlined
              : Icons.grid_view_rounded,
          tooltip: _isGridView ? 'Xem dạng danh sách' : 'Xem dạng lưới',
          onPressed: () => setState(() => _isGridView = !_isGridView),
        ),
      ],
    );
  }
}
