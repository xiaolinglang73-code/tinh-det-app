import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../models/technology_item.dart';
import '../services/technology_storage.dart';
import '../theme/app_theme.dart';
import '../widgets/modern_controls.dart';
import 'technology_form_screen.dart';

class TechnologyDetailScreen extends StatefulWidget {
  final TechnologyItem item;
  final Directory imagesDir;

  const TechnologyDetailScreen({
    super.key,
    required this.item,
    required this.imagesDir,
  });

  @override
  State<TechnologyDetailScreen> createState() => _TechnologyDetailScreenState();
}

class _TechnologyDetailScreenState extends State<TechnologyDetailScreen> {
  late TechnologyItem _item;
  late PageController _pageController;
  int _currentPage = 0;

  @override
  void initState() {
    super.initState();
    _item = widget.item;
    _pageController = PageController();
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  File _resolveFile(String fileName) {
    return File('${widget.imagesDir.path}${Platform.pathSeparator}$fileName');
  }

  Future<void> _editItem() async {
    final updated = await Navigator.of(context).push<TechnologyItem>(
      MaterialPageRoute(
        builder: (_) => TechnologyFormScreen(existingItem: _item),
      ),
    );

    if (updated != null && mounted) {
      setState(() {
        _item = updated;
        _currentPage = 0;
      });
      if (_pageController.hasClients) {
        _pageController.jumpToPage(0);
      }
    }
  }

  Future<void> _deleteItem() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Xóa công nghệ này?'),
        content: Text(
          'Bạn có chắc muốn xóa "${_item.name}" và toàn bộ ảnh đính kèm không?',
        ),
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
    await TechnologyStorage.instance.deleteItem(_item);
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  void _openFullScreenPhoto(int initialIndex) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => _FullScreenImageGallery(
          title: _item.name,
          files: _item.imageFileNames.map(_resolveFile).toList(),
          initialIndex: initialIndex,
        ),
      ),
    );
  }

  String _formatDate(DateTime dt) {
    final d = dt.day.toString().padLeft(2, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final y = dt.year;
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    return '$d/$m/$y • $hh:$mm';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final imageCount = _item.imageFileNames.length;

    return AdaptivePhoneFrame(
      child: AmbientBackdrop(
        child: Scaffold(
          backgroundColor: Colors.transparent,
          appBar: AppBar(
            backgroundColor: Colors.transparent,
            title: Text(
              _item.name,
              overflow: TextOverflow.ellipsis,
            ),
            actions: [
              IconButton(
                icon: Icon(
                  _item.isPinned
                      ? Icons.star_rounded
                      : Icons.star_border_rounded,
                  color: _item.isPinned ? const Color(0xFFF59E0B) : null,
                ),
                tooltip: _item.isPinned ? 'Bỏ ghim' : 'Ghim',
                onPressed: () async {
                  await TechnologyStorage.instance.togglePin(_item);
                  if (!mounted) return;
                  setState(() {
                    _item = _item.copyWith(isPinned: !_item.isPinned);
                  });
                },
              ),
              IconButton(
                icon: const Icon(Icons.edit_outlined),
                tooltip: 'Sửa',
                onPressed: _editItem,
              ),
              IconButton(
                icon: const Icon(Icons.delete_outline_rounded),
                tooltip: 'Xóa',
                onPressed: _deleteItem,
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 32),
            children: [
              // Khung ảnh bo góc gọn sang trọng
              if (imageCount > 0)
                ClipRRect(
                  borderRadius: BorderRadius.circular(22),
                  child: Stack(
                    children: [
                      SizedBox(
                        height: 310,
                        width: double.infinity,
                        child: PageView.builder(
                          controller: _pageController,
                          itemCount: imageCount,
                          onPageChanged: (idx) {
                            setState(() {
                              _currentPage = idx;
                            });
                          },
                          itemBuilder: (context, index) {
                            final file =
                                _resolveFile(_item.imageFileNames[index]);
                            return GestureDetector(
                              onTap: () => _openFullScreenPhoto(index),
                              child: Container(
                                color: const Color(0xFF0B1120),
                                child: InteractiveViewer(
                                  minScale: 1.0,
                                  maxScale: 4.0,
                                  child: Center(
                                    child: Image.file(
                                      file,
                                      fit: BoxFit.contain,
                                      errorBuilder:
                                          (context, error, stackTrace) =>
                                              const Icon(
                                        Icons.broken_image_outlined,
                                        color: Colors.white54,
                                        size: 56,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                      if (imageCount > 1)
                        Positioned(
                          top: 12,
                          right: 12,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.black54,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              '${_currentPage + 1} / $imageCount',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      Positioned(
                        bottom: 12,
                        right: 12,
                        child: FilledButton.tonalIcon(
                          onPressed: () => _openFullScreenPhoto(_currentPage),
                          icon: const Icon(Icons.zoom_in_rounded, size: 17),
                          label: const Text('Xem toàn màn hình'),
                          style: FilledButton.styleFrom(
                            backgroundColor:
                                const Color.fromRGBO(0, 0, 0, 0.62),
                            foregroundColor: Colors.white,
                            visualDensity: VisualDensity.compact,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

              const SizedBox(height: 14),

              // Thẻ thông tin công nghệ gọn gàng
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: theme.brightness == Brightness.dark
                      ? const Color(0xFF131C2E)
                      : Colors.white,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: colorScheme.outlineVariant),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            _item.name,
                            style: theme.textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        if (_item.tag.isNotEmpty)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              gradient: AppTheme.techGradient,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              _item.tag,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Icon(
                          Icons.schedule_rounded,
                          size: 14,
                          color: colorScheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          'Cập nhật: ${_formatDate(_item.updatedAt)}',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                    if (_item.note.isNotEmpty) ...[
                      const Divider(height: 22),
                      Text(
                        _item.note,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          height: 1.48,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FullScreenImageGallery extends StatefulWidget {
  final String title;
  final List<File> files;
  final int initialIndex;

  const _FullScreenImageGallery({
    required this.title,
    required this.files,
    required this.initialIndex,
  });

  @override
  State<_FullScreenImageGallery> createState() =>
      _FullScreenImageGalleryState();
}

class _FullScreenImageGalleryState extends State<_FullScreenImageGallery> {
  late PageController _controller;
  late int _currentIndex;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
    _controller = PageController(initialPage: widget.initialIndex);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text(
          widget.files.length > 1
              ? '${widget.title} (${_currentIndex + 1}/${widget.files.length})'
              : widget.title,
          overflow: TextOverflow.ellipsis,
        ),
      ),
      body: PageView.builder(
        controller: _controller,
        itemCount: widget.files.length,
        onPageChanged: (index) {
          setState(() {
            _currentIndex = index;
          });
        },
        itemBuilder: (context, index) {
          return InteractiveViewer(
            minScale: 0.8,
            maxScale: 6.0,
            child: Center(
              child: Image.file(
                widget.files[index],
                fit: BoxFit.contain,
                errorBuilder: (context, error, stackTrace) => const Icon(
                  Icons.broken_image_outlined,
                  color: Colors.white54,
                  size: 64,
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
