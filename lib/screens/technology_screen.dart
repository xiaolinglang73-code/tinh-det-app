import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../models/technology_item.dart';
import '../services/technology_storage.dart';
import '../theme/app_theme.dart';
import '../utils/vietnamese_search.dart';
import '../widgets/cached_file_thumb.dart';
import '../widgets/liquid_glass.dart';
import '../widgets/modern_controls.dart';
import 'technology_detail_screen.dart';
import 'technology_form_screen.dart';

class TechnologyScreen extends StatefulWidget {
  final VoidCallback? onDataChanged;

  @visibleForTesting
  final List<TechnologyItem>? initialItems;

  const TechnologyScreen({
    super.key,
    this.onDataChanged,
    this.initialItems,
  });

  @override
  State<TechnologyScreen> createState() => TechnologyScreenState();
}

class TechnologyScreenState extends State<TechnologyScreen> {
  final TextEditingController _searchController = TextEditingController();

  List<TechnologyItem> _allItems = [];
  Directory? _imagesDir;
  bool _isLoading = true;
  bool _isGridView = false;
  bool _sortByName = false;
  String _query = '';
  String _selectedFilterTag = '';
  bool _onlyPinned = false;

  @override
  void initState() {
    super.initState();
    if (widget.initialItems != null) {
      _allItems = List<TechnologyItem>.from(widget.initialItems!);
      _isLoading = false;
    } else {
      _loadData();
    }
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

  Future<void> _loadData() async {
    try {
      final dir = await TechnologyStorage.instance.getImagesDir();
      final items = await TechnologyStorage.instance.loadAll();
      if (!mounted) return;
      setState(() {
        _imagesDir = dir;
        _allItems = items;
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

  Future<void> reloadData() => _loadData();

  /// Cho phép mở nhanh màn hình lưu công nghệ kèm bật Camera ngay từ Menu.
  Future<void> openQuickCameraCapture() async {
    final created = await Navigator.of(context).push<TechnologyItem>(
      MaterialPageRoute(
        builder: (_) => const TechnologyFormScreen(autoOpenCamera: true),
      ),
    );
    if (created != null) {
      await _loadData();
    }
  }

  Future<void> _openAddForm({bool autoCamera = false}) async {
    final created = await Navigator.of(context).push<TechnologyItem>(
      MaterialPageRoute(
        builder: (_) => TechnologyFormScreen(autoOpenCamera: autoCamera),
      ),
    );

    if (created != null) {
      await _loadData();
    }
  }

  Future<void> _openDetail(TechnologyItem item) async {
    final dir = _imagesDir ?? await TechnologyStorage.instance.getImagesDir();
    if (!mounted) return;

    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => TechnologyDetailScreen(item: item, imagesDir: dir),
      ),
    );

    if (mounted) {
      await _loadData();
    }
  }

  Future<void> _togglePin(TechnologyItem item) async {
    await TechnologyStorage.instance.togglePin(item);
    await _loadData();
  }

  List<String> get _availableTags {
    final set = <String>{};
    for (final item in _allItems) {
      if (item.tag.isNotEmpty) set.add(item.tag);
    }
    return set.toList();
  }

  List<TechnologyItem> get _filteredItems {
    var base = _allItems;
    if (_onlyPinned) {
      base = base.where((e) => e.isPinned).toList();
    }
    if (_selectedFilterTag.isNotEmpty) {
      base = base.where((e) => e.tag == _selectedFilterTag).toList();
    }

    if (_query.trim().isEmpty) {
      if (!_sortByName) return base;
      final sorted = List<TechnologyItem>.from(base);
      sorted.sort((a, b) {
        if (a.isPinned != b.isPinned) {
          return a.isPinned ? -1 : 1;
        }
        return VietnameseSearch.compareNatural(a.name, b.name);
      });
      return sorted;
    }

    final qNorm = VietnameseSearch.normalize(_query);
    final compactQ = qNorm.replaceAll(RegExp(r'[\s\-_/]+'), '');
    final tokens = qNorm.split(' ').where((t) => t.isNotEmpty).toList();

    final scored = <MapEntry<TechnologyItem, int>>[];
    for (final item in base) {
      final score = VietnameseSearch.scorePrepared(
        normalizedQuery: qNorm,
        compactQuery: compactQ,
        tokens: tokens,
        normalizedName: item.normalizedName,
        normalizedNote: item.normalizedMeta,
      );
      if (score > 0) {
        scored.add(MapEntry(item, score));
      }
    }

    scored.sort((a, b) {
      final byScore = b.value.compareTo(a.value);
      if (byScore != 0) return byScore;
      if (a.key.isPinned != b.key.isPinned) {
        return a.key.isPinned ? -1 : 1;
      }
      return b.key.updatedAt.compareTo(a.key.updatedAt);
    });

    return scored.map((e) => e.key).toList();
  }

  File? _firstImageFile(TechnologyItem item) {
    if (_imagesDir == null || item.imageFileNames.isEmpty) return null;
    return File(
      '${_imagesDir!.path}${Platform.pathSeparator}${item.imageFileNames.first}',
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final items = _filteredItems;
    final tags = _availableTags;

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
                  'Công nghệ dệt',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (_allItems.isNotEmpty) ...[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: AppTheme.violetAccent.withAlpha(32),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    '${_allItems.length}',
                    style: TextStyle(
                      color: AppTheme.violetAccent,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ],
          ),
          actions: [
            // Nút chụp nhanh mở thẳng Camera xin quyền & chụp CN
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: IconButton(
                tooltip: 'Mở Camera chụp nhanh CN',
                onPressed: () => _openAddForm(autoCamera: true),
                style: IconButton.styleFrom(
                  backgroundColor: AppTheme.violetAccent.withAlpha(32),
                  foregroundColor: AppTheme.violetAccent,
                ),
                icon: const Icon(Icons.camera_alt_rounded, size: 20),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: GradientPillButton(
                label: 'Lưu CN',
                icon: Icons.add_rounded,
                gradient: AppTheme.techGradient,
                compact: true,
                onPressed: () => _openAddForm(),
              ),
            ),
          ],
        ),
        body: Column(
          children: [
            // Thanh tìm kiếm Spotlight + Nút đổi chế độ Lưới gọn / Danh sách gọn
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: Row(
                children: [
                  Expanded(
                    child: LiquidGlassSurface(
                      enableBlur: true,
                      borderRadius: 17,
                      tintColor: AppTheme.violetAccent,
                      child: TextField(
                        controller: _searchController,
                        textInputAction: TextInputAction.search,
                        decoration: InputDecoration(
                          hintText: 'Gõ tên công nghệ để ra ảnh...',
                          prefixIcon: const Icon(Icons.search_rounded),
                          fillColor: Colors.transparent,
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          suffixIcon: _query.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(Icons.clear_rounded),
                                  tooltip: 'Xóa',
                                  onPressed: () => _searchController.clear(),
                                )
                              : null,
                        ),
                      ),
                    ),
                  ),
                  if (_allItems.isNotEmpty) ...[
                    const SizedBox(width: 8),
                    LiquidGlassPressable(
                      onTap: () {
                        setState(() {
                          _isGridView = !_isGridView;
                        });
                      },
                      child: LiquidGlassSurface(
                        enableBlur: true,
                        borderRadius: 16,
                        tintColor: AppTheme.violetAccent,
                        child: SizedBox(
                          width: 48,
                          height: 48,
                          child: Icon(
                            _isGridView
                                ? Icons.view_agenda_outlined
                                : Icons.grid_view_rounded,
                            size: 21,
                            color: AppTheme.violetAccent,
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),

            // Dải lọc nhanh theo Ghim, Sắp xếp & Tag (tự xuống dòng, không cần lướt ngang)
            if (_allItems.isNotEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Wrap(
                    spacing: 7,
                    runSpacing: 7,
                    children: [
                      _FilterMiniChip(
                        label: 'Tất cả',
                        selected: !_onlyPinned && _selectedFilterTag.isEmpty,
                        onTap: () {
                          setState(() {
                            _onlyPinned = false;
                            _selectedFilterTag = '';
                          });
                        },
                      ),
                      _FilterMiniChip(
                        label: '★ Đã ghim',
                        selected: _onlyPinned,
                        onTap: () {
                          setState(() {
                            _onlyPinned = !_onlyPinned;
                          });
                        },
                      ),
                      _FilterMiniChip(
                        label: '↕ Tên A–Z',
                        selected: _sortByName,
                        onTap: () {
                          setState(() {
                            _sortByName = !_sortByName;
                          });
                        },
                      ),
                      for (final tag in tags)
                        _FilterMiniChip(
                          label: tag,
                          selected: _selectedFilterTag == tag,
                          onTap: () {
                            setState(() {
                              _selectedFilterTag =
                                  _selectedFilterTag == tag ? '' : tag;
                            });
                          },
                        ),
                    ],
                  ),
                ),
              ),

            const SizedBox(height: 6),

            // Danh sách công nghệ đã lưu (Lưới 2 cột gọn hoặc Danh sách thu gọn)
            Expanded(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : _allItems.isEmpty
                      ? _EmptyTechnologyState(
                          onCaptureCamera: () => _openAddForm(autoCamera: true),
                          onAddGallery: () => _openAddForm(),
                        )
                      : items.isEmpty
                          ? Center(
                              child: Padding(
                                padding: const EdgeInsets.all(24),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.search_off_rounded,
                                      size: 44,
                                      color: colorScheme.onSurfaceVariant,
                                    ),
                                    const SizedBox(height: 10),
                                    Text(
                                      'Không tìm thấy công nghệ phù hợp',
                                      textAlign: TextAlign.center,
                                      style:
                                          theme.textTheme.titleSmall?.copyWith(
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            )
                          : _isGridView
                              ? GridView.builder(
                                  padding: const EdgeInsets.fromLTRB(
                                    16,
                                    4,
                                    16,
                                    108,
                                  ),
                                  gridDelegate:
                                      const SliverGridDelegateWithFixedCrossAxisCount(
                                    crossAxisCount: 2,
                                    crossAxisSpacing: 11,
                                    mainAxisSpacing: 11,
                                    childAspectRatio: 0.88,
                                  ),
                                  itemCount: items.length,
                                  itemBuilder: (context, index) {
                                    final item = items[index];
                                    return _CompactTechGridCard(
                                      item: item,
                                      coverFile: _firstImageFile(item),
                                      onTap: () => _openDetail(item),
                                      onTogglePin: () => _togglePin(item),
                                    );
                                  },
                                )
                              : ListView.separated(
                                  padding: const EdgeInsets.fromLTRB(
                                    16,
                                    4,
                                    16,
                                    108,
                                  ),
                                  itemCount: items.length,
                                  separatorBuilder: (context, index) =>
                                      const SizedBox(height: 9),
                                  itemBuilder: (context, index) {
                                    final item = items[index];
                                    return _CompactTechListRow(
                                      item: item,
                                      coverFile: _firstImageFile(item),
                                      isDark: isDark,
                                      onTap: () => _openDetail(item),
                                      onTogglePin: () => _togglePin(item),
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

class _FilterMiniChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _FilterMiniChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          gradient: selected ? AppTheme.techGradient : null,
          color: selected
              ? null
              : (isDark
                    ? AppTheme.spec.darkTintSurface.withValues(alpha: 0.70)
                    : Colors.white.withValues(alpha: 0.70)),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected
                ? const Color.fromRGBO(255, 255, 255, 0.36)
                : (isDark
                      ? const Color.fromRGBO(255, 255, 255, 0.14)
                      : const Color.fromRGBO(255, 255, 255, 0.90)),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            letterSpacing: -0.1,
            fontWeight: FontWeight.w600,
            color: selected
                ? Colors.white
                : (isDark
                    ? const Color(0xFFCBD5E1)
                    : const Color(0xFF48484A)),
          ),
        ),
      ),
    );
  }
}

/// Thẻ lưới 2 cột gọn gàng, sang trọng kiểu Apple Photos / Bento.
class _CompactTechGridCard extends StatelessWidget {
  final TechnologyItem item;
  final File? coverFile;
  final VoidCallback onTap;
  final VoidCallback onTogglePin;

  const _CompactTechGridCard({
    required this.item,
    required this.coverFile,
    required this.onTap,
    required this.onTogglePin,
  });

  @override
  Widget build(BuildContext context) {
    final photoCount = item.imageFileNames.length;

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        boxShadow: const [
          BoxShadow(
            color: Color.fromRGBO(15, 23, 42, 0.08),
            blurRadius: 14,
            offset: Offset(0, 5),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (coverFile != null)
            CachedFileThumb(
              file: coverFile!,
              decodeHintLogicalSize: 220,
              fit: BoxFit.cover,
              fallback: Container(
                color: const Color(0xFF1E293B),
                child: const Icon(
                  Icons.broken_image_outlined,
                  color: Colors.white54,
                  size: 32,
                ),
              ),
            )
          else
            Container(
              decoration: BoxDecoration(gradient: AppTheme.techGradient),
            ),

          // Lớp phủ gradient dưới đáy để đọc tên công nghệ sắc nét
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  Color.fromRGBO(15, 23, 42, 0.12),
                  Color.fromRGBO(15, 23, 42, 0.05),
                  Color.fromRGBO(15, 23, 42, 0.86),
                ],
                stops: [0.0, 0.45, 1.0],
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
              ),
            ),
          ),

          // Chạm mở xem chi tiết & phóng to ảnh
          Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.all(11),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        if (item.tag.isNotEmpty)
                          Flexible(
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: AppTheme.violetAccent.withAlpha(220),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                item.tag,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          )
                        else
                          const SizedBox.shrink(),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (photoCount > 1)
                              Container(
                                margin: const EdgeInsets.only(right: 5),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color.fromRGBO(0, 0, 0, 0.55),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  '+${photoCount - 1}',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            GestureDetector(
                              onTap: onTogglePin,
                              child: Container(
                                padding: const EdgeInsets.all(5),
                                decoration: const BoxDecoration(
                                  color: Color.fromRGBO(0, 0, 0, 0.48),
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(
                                  item.isPinned
                                      ? Icons.star_rounded
                                      : Icons.star_border_rounded,
                                  size: 15,
                                  color: item.isPinned
                                      ? AppTheme.amberAccent
                                      : Colors.white,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const Spacer(),
                    Text(
                      item.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        height: 1.2,
                      ),
                    ),
                    if (item.note.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        item.note,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Color(0xFFCBD5E1),
                          fontSize: 11.5,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Hàng danh sách siêu gọn cho trường hợp lưu nhiều công nghệ (8-9 mục/màn hình).
class _CompactTechListRow extends StatelessWidget {
  final TechnologyItem item;
  final File? coverFile;
  final bool isDark;
  final VoidCallback onTap;
  final VoidCallback onTogglePin;

  const _CompactTechListRow({
    required this.item,
    required this.coverFile,
    required this.isDark,
    required this.onTap,
    required this.onTogglePin,
  });

  @override
  Widget build(BuildContext context) {
    return LiquidGlassSurface(
      borderRadius: 19,
      tintColor: AppTheme.violetAccent,
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(19),
        child: InkWell(
          borderRadius: BorderRadius.circular(19),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(13),
                  child: SizedBox(
                    width: 58,
                    height: 58,
                    child: coverFile != null
                        ? CachedFileThumb(
                            file: coverFile!,
                            width: 58,
                            height: 58,
                            fallback: Container(
                              color: const Color(0xFF1E293B),
                              child: const Icon(
                                Icons.broken_image_outlined,
                                color: Colors.white54,
                                size: 22,
                              ),
                            ),
                          )
                        : Container(
                            decoration: BoxDecoration(
                              gradient: AppTheme.techGradient,
                            ),
                          ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              item.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                letterSpacing: -0.2,
                              ),
                            ),
                          ),
                          if (item.tag.isNotEmpty) ...[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: AppTheme.violetAccent.withAlpha(34),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                item.tag,
                                style: TextStyle(
                                  color: AppTheme.violetAccent,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        item.note.isNotEmpty
                            ? item.note
                            : '${item.imageFileNames.length} ảnh đính kèm',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12.5,
                          color: isDark
                              ? const Color(0xFF94A3B8)
                              : const Color(0xFF64748B),
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  onPressed: onTogglePin,
                  icon: Icon(
                    item.isPinned
                        ? Icons.star_rounded
                        : Icons.star_border_rounded,
                    size: 20,
                    color: item.isPinned
                        ? const Color(0xFFF59E0B)
                        : const Color(0xFF94A3B8),
                  ),
                ),
                const Icon(
                  Icons.chevron_right_rounded,
                  size: 20,
                  color: Color(0xFF94A3B8),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _EmptyTechnologyState extends StatelessWidget {
  final VoidCallback onCaptureCamera;
  final VoidCallback onAddGallery;

  const _EmptyTechnologyState({
    required this.onCaptureCamera,
    required this.onAddGallery,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 110),
      child: Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF131C2E) : Colors.white,
          borderRadius: BorderRadius.circular(26),
          border: Border.all(
            color: isDark
                ? const Color.fromRGBO(255, 255, 255, 0.08)
                : const Color.fromRGBO(15, 23, 42, 0.06),
          ),
          boxShadow: isDark
              ? null
              : const [
                  BoxShadow(
                    color: Color.fromRGBO(15, 23, 42, 0.05),
                    blurRadius: 18,
                    offset: Offset(0, 8),
                  ),
                ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                gradient: AppTheme.techGradient,
                borderRadius: BorderRadius.circular(22),
                boxShadow: const [
                  BoxShadow(
                    color: Color.fromRGBO(139, 92, 246, 0.32),
                    blurRadius: 16,
                    offset: Offset(0, 6),
                  ),
                ],
              ),
              child: const Icon(
                Icons.document_scanner_rounded,
                size: 38,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 18),
            Text(
              'Kho ảnh công nghệ thông minh',
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Mở Camera chụp trực tiếp tờ công nghệ kèm mã tên — lần sau chỉ cần gõ tên là hiện ảnh ngay.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colorScheme.onSurfaceVariant,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: GradientPillButton(
                    label: 'Chụp Camera',
                    icon: Icons.camera_alt_rounded,
                    gradient: AppTheme.techGradient,
                    compact: true,
                    onPressed: onCaptureCamera,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: onAddGallery,
                    icon: const Icon(Icons.photo_library_outlined, size: 18),
                    label: const Text('Chọn ảnh'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
