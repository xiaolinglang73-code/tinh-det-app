import 'dart:io';

import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../models/technology_item.dart';
import '../services/camera_permission_service.dart';
import '../services/technology_storage.dart';
import '../theme/app_theme.dart';
import '../widgets/modern_controls.dart';
import '../widgets/photo_attachment_tile.dart';
import '../widgets/unsaved_changes_guard.dart';
import '../widgets/zoomable_photo_gallery.dart';
import 'tech_camera_screen.dart';
import '../widgets/vivid.dart';

class TechnologyFormScreen extends StatefulWidget {
  final TechnologyItem? existingItem;
  final bool autoOpenCamera;

  const TechnologyFormScreen({
    super.key,
    this.existingItem,
    this.autoOpenCamera = false,
  });

  static const List<String> presetTags = [
    'Máy ống',
    'USTER / KCS',
    'Kéo sợi',
    'Ghép / Thô',
    'Bông kết',
  ];

  @override
  State<TechnologyFormScreen> createState() => _TechnologyFormScreenState();
}

class _TechnologyFormScreenState extends State<TechnologyFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _noteController = TextEditingController();
  final _picker = ImagePicker();

  late List<String> _retainedFileNames;
  final List<String> _newImagePaths = [];
  String _selectedTag = '';
  bool _isPinned = false;

  Directory? _imagesDir;
  bool _isSaving = false;

  bool get _isEditing => widget.existingItem != null;

  @override
  void initState() {
    super.initState();
    final item = widget.existingItem;
    _nameController.text = item?.name ?? '';
    _noteController.text = item?.note ?? '';
    _selectedTag = item?.tag ?? '';
    _isPinned = item?.isPinned ?? false;
    _retainedFileNames = List<String>.from(item?.imageFileNames ?? []);
    _loadImagesDir();

    if (widget.autoOpenCamera) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _openInAppCamera();
        }
      });
    }
  }

  bool get _isDirty {
    final item = widget.existingItem;
    return _nameController.text.trim() != (item?.name ?? '') ||
        _noteController.text.trim() != (item?.note ?? '') ||
        _newImagePaths.isNotEmpty ||
        _retainedFileNames.length != (item?.imageFileNames.length ?? 0) ||
        (item != null &&
            (_selectedTag != item.tag || _isPinned != item.isPinned));
  }

  Future<void> _loadImagesDir() async {
    try {
      final dir = await TechnologyStorage.instance.getImagesDir();
      if (!mounted) return;
      setState(() {
        _imagesDir = dir;
      });
    } catch (_) {
      // Bỏ qua trong môi trường test
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _openInAppCamera() async {
    final captured = await Navigator.of(context).push<List<String>>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => const TechCameraScreen(),
      ),
    );

    if (captured != null && captured.isNotEmpty && mounted) {
      setState(() {
        _newImagePaths.addAll(captured);
      });
    }
  }

  Future<void> _pickFromGallery() async {
    final perm = await CameraPermissionService.requestPhotos();
    if (!mounted) return;

    if (perm == MediaPermissionResult.permanentlyDenied) {
      await CameraPermissionService.showOpenSettingsDialog(
        context,
        title: 'Cần quyền Thư viện ảnh',
        message:
            'Hãy bật quyền Ảnh trong Cài đặt điện thoại để chọn ảnh công nghệ lưu vào máy.',
      );
      return;
    }

    try {
      final picked = await _picker.pickMultiImage(
        imageQuality: 90,
        maxWidth: 2200,
      );
      if (picked.isEmpty || !mounted) return;
      setState(() {
        _newImagePaths.addAll(picked.map((x) => x.path));
      });
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Không thể mở thư viện ảnh. Vui lòng thử lại.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _save() async {
    if (_isSaving) return;
    if (!_formKey.currentState!.validate()) return;

    final totalImages = _retainedFileNames.length + _newImagePaths.length;
    if (totalImages == 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Hãy chụp hoặc chọn ít nhất 1 ảnh công nghệ.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    setState(() {
      _isSaving = true;
    });

    try {
      final saved = await TechnologyStorage.instance.saveItem(
        existing: widget.existingItem,
        name: _nameController.text,
        note: _noteController.text,
        tag: _selectedTag,
        isPinned: _isPinned,
        retainedFileNames: _retainedFileNames,
        newSourcePaths: _newImagePaths,
      );
      if (!mounted) return;
      Navigator.of(context).pop(saved);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isSaving = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Có lỗi khi lưu công nghệ. Vui lòng thử lại.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  List<File> _currentImageFiles() {
    final list = <File>[];
    if (_imagesDir != null) {
      for (final name in _retainedFileNames) {
        list.add(File('${_imagesDir!.path}${Platform.pathSeparator}$name'));
      }
    }
    for (final path in _newImagePaths) {
      list.add(File(path));
    }
    return list;
  }

  void _openPreview(int initialIndex) {
    final files = _currentImageFiles();
    if (files.isEmpty || initialIndex >= files.length) return;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ZoomablePhotoGallery(
          title: _nameController.text.trim().isEmpty
              ? 'Xem thử ảnh công nghệ'
              : _nameController.text.trim(),
          files: files,
          initialIndex: initialIndex,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final totalImages = _retainedFileNames.length + _newImagePaths.length;
    final cardBg = isDark ? AppTheme.night : AppTheme.paper;
    final borderColor = AppTheme.lineOf(isDark);

    return UnsavedChangesGuard(
      watch: [_nameController, _noteController],
      isDirty: () => _isDirty,
      child: AdaptivePhoneFrame(
        child: GestureDetector(
          onTap: () => FocusScope.of(context).unfocus(),
          child: AmbientBackdrop(
            child: Scaffold(
              backgroundColor: Colors.transparent,
              appBar: vividAppBar(
                context,
                automaticallyImplyLeading: true,
                titleSpacing: 0,
                title: Text(
                  _isEditing ? 'Sửa công nghệ' : 'Lưu công nghệ mới',
                  style: const TextStyle(
                    fontSize: 21,
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                actions: [
                  IconButton(
                    tooltip: _isPinned ? 'Bỏ ghim ưu tiên' : 'Ghim lên đầu',
                    onPressed: () {
                      setState(() {
                        _isPinned = !_isPinned;
                      });
                    },
                    icon: Icon(
                      _isPinned
                          ? Icons.star_rounded
                          : Icons.star_border_rounded,
                      color: _isPinned ? AppTheme.thread : null,
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: 4),
                ],
              ),
              body: Stack(
                children: [
                  Form(
                    key: _formKey,
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
                      children: [
                        // KHỐI 1: Dải ảnh công nghệ gọn gàng (Compact Filmstrip)
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: cardBg,
                            borderRadius: BorderRadius.circular(22),
                            border: Border.all(color: borderColor),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Row(
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.all(6),
                                          decoration: BoxDecoration(
                                            gradient: SectionStyle.of(context)
                                                .gradient,
                                            borderRadius:
                                                BorderRadius.circular(9),
                                          ),
                                          child: const Icon(
                                            Icons.photo_camera_rounded,
                                            color: Colors.white,
                                            size: 15,
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Flexible(
                                          child: Text(
                                            'Ảnh công nghệ',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: theme.textTheme.titleSmall
                                                ?.copyWith(
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 9,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: totalImages > 0
                                          ? SectionStyle.of(context)
                                              .tint
                                              .withAlpha(32)
                                          : AppTheme.fillOf(isDark),
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                    child: Text(
                                      totalImages == 0
                                          ? 'Chưa có ảnh'
                                          : '$totalImages ảnh đã chọn',
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w700,
                                        color: totalImages > 0
                                            ? SectionStyle.of(context).tint
                                            : colorScheme.onSurfaceVariant,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              if (totalImages == 0)
                                // Khung chụp/chọn gọn đẹp khi chưa có ảnh
                                Row(
                                  children: [
                                    Expanded(
                                      child: _CompactMediaTrigger(
                                        icon: Icons.camera_alt_rounded,
                                        title: 'Mở Camera chụp',
                                        subtitle: 'Xin quyền & chụp ngay',
                                        isPrimary: true,
                                        onTap:
                                            _isSaving ? null : _openInAppCamera,
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: _CompactMediaTrigger(
                                        icon: Icons.photo_library_rounded,
                                        title: 'Chọn thư viện',
                                        subtitle: 'Chọn 1 hoặc nhiều ảnh',
                                        isPrimary: false,
                                        onTap:
                                            _isSaving ? null : _pickFromGallery,
                                      ),
                                    ),
                                  ],
                                )
                              else
                                // Khi đã có ảnh: hiển thị dải cuộn ngang cực gọn (cao 104px)
                                SizedBox(
                                  height: 104,
                                  child: ListView.separated(
                                    scrollDirection: Axis.horizontal,
                                    itemCount: totalImages + 2,
                                    separatorBuilder: (context, index) =>
                                        const SizedBox(width: 9),
                                    itemBuilder: (context, index) {
                                      if (index == 0) {
                                        return _MiniAddPhotoTile(
                                          icon: Icons.camera_alt_rounded,
                                          label: 'Chụp thêm',
                                          isAccent: true,
                                          onTap: _openInAppCamera,
                                        );
                                      }
                                      if (index == 1) {
                                        return _MiniAddPhotoTile(
                                          icon:
                                              Icons.add_photo_alternate_rounded,
                                          label: 'Thư viện',
                                          isAccent: false,
                                          onTap: _pickFromGallery,
                                        );
                                      }

                                      final imgIdx = index - 2;
                                      final isExisting =
                                          imgIdx < _retainedFileNames.length;
                                      File? file;
                                      if (isExisting && _imagesDir != null) {
                                        file = File(
                                          '${_imagesDir!.path}${Platform.pathSeparator}${_retainedFileNames[imgIdx]}',
                                        );
                                      } else if (!isExisting) {
                                        file = File(
                                          _newImagePaths[imgIdx -
                                              _retainedFileNames.length],
                                        );
                                      }

                                      return PhotoAttachmentTile(
                                        file: file,
                                        size: 104,
                                        borderRadius: 16,
                                        badgeLabel: imgIdx == 0 ? 'Bìa' : null,
                                        onTap: () => _openPreview(imgIdx),
                                        onRemove: () {
                                          HapticFeedback.selectionClick();
                                          setState(() {
                                            if (isExisting) {
                                              _retainedFileNames
                                                  .removeAt(imgIdx);
                                            } else {
                                              _newImagePaths.removeAt(
                                                imgIdx -
                                                    _retainedFileNames.length,
                                              );
                                            }
                                          });
                                        },
                                      );
                                    },
                                  ),
                                ),
                            ],
                          ),
                        ),

                        const SizedBox(height: 14),

                        // KHỐI 2: Thông tin tên, nhãn phân loại & ghi chú trong 1 thẻ gọn
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: cardBg,
                            borderRadius: BorderRadius.circular(22),
                            border: Border.all(color: borderColor),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              TextFormField(
                                controller: _nameController,
                                textCapitalization:
                                    TextCapitalization.sentences,
                                textInputAction: TextInputAction.next,
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                ),
                                decoration: const InputDecoration(
                                  labelText: 'Tên / Mã công nghệ *',
                                  hintText:
                                      'VD: CN-01, Ne 40 Cotton, Chạy bông kết...',
                                  prefixIcon:
                                      Icon(Icons.bookmark_outline_rounded),
                                ),
                                validator: (value) {
                                  if (value == null || value.trim().isEmpty) {
                                    return 'Nhập tên công nghệ để gõ tìm ra ảnh ngay';
                                  }
                                  return null;
                                },
                              ),
                              const SizedBox(height: 14),
                              Text(
                                'Phân loại nhanh (chạm để chọn):',
                                style: theme.textTheme.labelMedium?.copyWith(
                                  color: colorScheme.onSurfaceVariant,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 7,
                                runSpacing: 7,
                                children: TechnologyFormScreen.presetTags
                                    .map((tagName) {
                                  final selected = _selectedTag == tagName;
                                  return QuickValuePill(
                                    label: tagName,
                                    selected: selected,
                                    activeGradient:
                                        SectionStyle.of(context).gradient,
                                    onTap: () {
                                      setState(() {
                                        _selectedTag = selected ? '' : tagName;
                                      });
                                    },
                                  );
                                }).toList(),
                              ),
                              const SizedBox(height: 14),
                              TextFormField(
                                controller: _noteController,
                                textCapitalization:
                                    TextCapitalization.sentences,
                                maxLines: 3,
                                minLines: 2,
                                style: const TextStyle(fontSize: 14.5),
                                decoration: const InputDecoration(
                                  labelText: 'Ghi chú ngắn (tùy chọn)',
                                  hintText:
                                      'Số máy, chỉ số, tốc độ, lưu ý ca...',
                                  alignLabelWithHint: true,
                                  prefixIcon: Padding(
                                    padding: EdgeInsets.only(bottom: 18),
                                    child: Icon(Icons.notes_rounded),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(height: 18),

                        // Nút Lưu nổi bật
                        SizedBox(
                          width: double.infinity,
                          child: GradientPillButton(
                            label: _isSaving
                                ? 'Đang lưu...'
                                : (_isEditing
                                    ? 'Cập nhật công nghệ'
                                    : 'Lưu công nghệ${totalImages > 0 ? " ($totalImages ảnh)" : ""}'),
                            icon: Icons.check_circle_outline_rounded,
                            gradient: SectionStyle.of(context).gradient,
                            onPressed: _isSaving ? null : _save,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CompactMediaTrigger extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final bool isPrimary;
  final VoidCallback? onTap;

  const _CompactMediaTrigger({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.isPrimary,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      decoration: BoxDecoration(
        gradient: isPrimary ? SectionStyle.of(context).gradient : null,
        color: isPrimary ? null : AppTheme.fillOf(isDark),
        borderRadius: BorderRadius.circular(16),
        border: isPrimary
            ? null
            : Border.all(
                color: AppTheme.lineOf(isDark),
              ),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  icon,
                  size: 22,
                  color: isPrimary
                      ? Colors.white
                      : (SectionStyle.of(context).tint),
                ),
                const SizedBox(height: 8),
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: isPrimary ? Colors.white : AppTheme.inkOf(isDark),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    color:
                        isPrimary ? Colors.white70 : AppTheme.mutedOf(isDark),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MiniAddPhotoTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool isAccent;
  final VoidCallback onTap;

  const _MiniAddPhotoTile({
    required this.icon,
    required this.label,
    required this.isAccent,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 78,
        height: 104,
        decoration: BoxDecoration(
          gradient: isAccent ? SectionStyle.of(context).gradient : null,
          color: isAccent ? null : AppTheme.fillOf(isDark),
          borderRadius: BorderRadius.circular(16),
          border: isAccent
              ? null
              : Border.all(
                  color: AppTheme.lineOf(isDark),
                ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 22,
              color: isAccent ? Colors.white : (SectionStyle.of(context).tint),
            ),
            const SizedBox(height: 6),
            Text(
              label,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: isAccent ? Colors.white : AppTheme.inkOf(isDark),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
