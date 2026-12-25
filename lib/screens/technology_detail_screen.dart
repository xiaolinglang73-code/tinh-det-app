import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../models/technology_item.dart';
import '../services/technology_storage.dart';
import '../theme/app_theme.dart';
import '../widgets/app_surface.dart';
import '../widgets/modern_controls.dart';
import '../widgets/zoomable_photo_gallery.dart';
import 'ai_chat_screen.dart';
import 'technology_form_screen.dart';
import '../widgets/vivid.dart';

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
  late List<ZoomablePhotoController> _previewZoomControllers;
  int _currentPage = 0;

  final Set<int> _previewPointers = {};
  bool _isPreviewZoomed = false;

  @override
  void initState() {
    super.initState();
    _item = widget.item;
    _pageController = PageController();
    _previewZoomControllers = List.generate(
      _item.imageFileNames.length,
      (_) => ZoomablePhotoController(),
    );
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  bool get _lockPreviewScroll =>
      _isPreviewZoomed || _previewPointers.length >= 2;

  ZoomablePhotoController? get _activePreviewZoomController {
    if (_previewZoomControllers.isEmpty ||
        _currentPage < 0 ||
        _currentPage >= _previewZoomControllers.length) {
      return null;
    }
    return _previewZoomControllers[_currentPage];
  }

  File _resolveFile(String fileName) {
    return File('${widget.imagesDir.path}${Platform.pathSeparator}$fileName');
  }

  Future<void> _editItem() async {
    final updated = await Navigator.of(context).push<TechnologyItem>(
      MaterialPageRoute(
        builder: (_) => SectionScope(
          section: AppSection.notebook,
          child: TechnologyFormScreen(existingItem: _item),
        ),
      ),
    );

    if (updated != null && mounted) {
      setState(() {
        _item = updated;
        _currentPage = 0;
        _isPreviewZoomed = false;
        _previewZoomControllers = List.generate(
          updated.imageFileNames.length,
          (_) => ZoomablePhotoController(),
        );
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
    try {
      await TechnologyStorage.instance.deleteItem(_item);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Chưa xóa được. Vui lòng thử lại.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  void _openFullScreenPhoto(int initialIndex) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ZoomablePhotoGallery(
          title: _item.name,
          files: _item.imageFileNames.map(_resolveFile).toList(),
          initialIndex: initialIndex,
        ),
      ),
    );
  }

  void _openAiCompare() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => AiChatScreen(
          initialTechnology: _item,
          initialTechImagesDir: widget.imagesDir,
        ),
      ),
    );
  }

  void _onPreviewPointerDown(PointerDownEvent event) {
    final wasLocked = _lockPreviewScroll;
    _previewPointers.add(event.pointer);
    if (!wasLocked && _lockPreviewScroll && mounted) {
      setState(() {});
    }
  }

  void _onPreviewPointerUpOrCancel(int pointerId) {
    final wasLocked = _lockPreviewScroll;
    _previewPointers.remove(pointerId);
    if (wasLocked && !_lockPreviewScroll && mounted) {
      setState(() {});
    }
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
          appBar: vividAppBar(
            context,
            automaticallyImplyLeading: true,
            titleSpacing: 0,
            title: Text(
              _item.name,
              style: const TextStyle(fontSize: 21),
              overflow: TextOverflow.ellipsis,
            ),
            actions: [
              IconButton(
                icon: Icon(
                  _item.isPinned
                      ? Icons.star_rounded
                      : Icons.star_border_rounded,
                  color: _item.isPinned ? AppTheme.thread : null,
                ),
                tooltip: _item.isPinned ? 'Bỏ ghim' : 'Ghim',
                onPressed: () async {
                  try {
                    await TechnologyStorage.instance.togglePin(_item);
                  } catch (_) {
                    return; // Chưa lưu được thì giữ nguyên dấu ghim.
                  }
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
            physics: _lockPreviewScroll
                ? const NeverScrollableScrollPhysics()
                : null,
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
            children: [
              // Khung ảnh bo góc gọn sang trọng: hỗ trợ chụm phóng to mọi góc tại chỗ
              // hoặc chạm 1 lần để mở trình xem toàn màn hình.
              if (imageCount > 0)
                ClipRRect(
                  borderRadius: BorderRadius.circular(22),
                  child: Stack(
                    children: [
                      SizedBox(
                        height: 330,
                        width: double.infinity,
                        child: Listener(
                          onPointerDown: _onPreviewPointerDown,
                          onPointerUp: (e) =>
                              _onPreviewPointerUpOrCancel(e.pointer),
                          onPointerCancel: (e) =>
                              _onPreviewPointerUpOrCancel(e.pointer),
                          child: PageView.builder(
                            controller: _pageController,
                            physics: (_lockPreviewScroll || imageCount <= 1)
                                ? const NeverScrollableScrollPhysics()
                                : const BouncingScrollPhysics(),
                            itemCount: imageCount,
                            onPageChanged: (idx) {
                              final prev = _currentPage;
                              setState(() {
                                _currentPage = idx;
                                _isPreviewZoomed = false;
                              });
                              if (prev != idx &&
                                  prev >= 0 &&
                                  prev < _previewZoomControllers.length) {
                                _previewZoomControllers[prev].reset();
                              }
                            },
                            itemBuilder: (context, index) {
                              final file =
                                  _resolveFile(_item.imageFileNames[index]);
                              return Container(
                                color: const Color(0xFF0B1120),
                                child: ZoomablePhotoView(
                                  file: file,
                                  controller: _previewZoomControllers[index],
                                  maxScale: 12.0,
                                  emptyIconSize: 56,
                                  enableDoubleTapZoom: false,
                                  onTap: _isPreviewZoomed
                                      ? null
                                      : () => _openFullScreenPhoto(index),
                                  onZoomStateChanged: (zoomed) {
                                    if (index != _currentPage || !mounted) {
                                      return;
                                    }
                                    if (_isPreviewZoomed != zoomed) {
                                      setState(() {
                                        _isPreviewZoomed = zoomed;
                                      });
                                    }
                                  },
                                ),
                              );
                            },
                          ),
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
                      if (_isPreviewZoomed)
                        Positioned(
                          bottom: 12,
                          left: 12,
                          child: FilledButton.tonalIcon(
                            onPressed: () =>
                                _activePreviewZoomController?.reset(),
                            icon:
                                const Icon(Icons.fit_screen_rounded, size: 17),
                            label: const Text('Thu về 1×'),
                            style: FilledButton.styleFrom(
                              backgroundColor:
                                  const Color.fromRGBO(0, 0, 0, 0.68),
                              foregroundColor: const Color(0xFF7DD3FC),
                              visualDensity: VisualDensity.compact,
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

              // Thẻ thông tin công nghệ gọn gàng chuẩn Liquid Glass
              SizedBox(
                width: double.infinity,
                child: AppSurface(
                  borderRadius: 22,
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              _item.name,
                              style: theme.textTheme.titleLarge?.copyWith(
                                fontWeight: FontWeight.w700,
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
                                gradient: SectionStyle.of(context).gradient,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                _item.tag,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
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
                          Expanded(
                            child: Text(
                              'Cập nhật: ${_formatDate(_item.updatedAt)}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colorScheme.onSurfaceVariant,
                              ),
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
              ),

              const SizedBox(height: 14),
              GradientPillButton(
                label: 'Đối chiếu ảnh máy bằng AI',
                icon: Icons.auto_awesome_rounded,
                gradient: SectionStyle.of(context).gradient,
                onPressed: _openAiCompare,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
