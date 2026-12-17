import 'dart:io';

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../models/technology_item.dart';
import '../services/camera_permission_service.dart';
import '../services/technology_storage.dart';
import '../theme/app_theme.dart';
import '../widgets/modern_controls.dart';
import 'tech_camera_screen.dart';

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
            'Hãy bật quyền Ảnh trong Cài đặt iPhone để chọn ảnh công nghệ lưu vào máy.',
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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final totalImages = _retainedFileNames.length + _newImagePaths.length;
    final cardBg = isDark ? const Color(0xFF131C2E) : Colors.white;
    final borderColor = isDark
        ? const Color.fromRGBO(255, 255, 255, 0.08)
        : const Color.fromRGBO(15, 23, 42, 0.06);

    return AdaptivePhoneFrame(
      child: GestureDetector(
        onTap: () => FocusScope.of(context).unfocus(),
        child: AmbientBackdrop(
          child: Scaffold(
            backgroundColor: Colors.transparent,
            appBar: AppBar(
              backgroundColor: Colors.transparent,
              title: Text(
                _isEditing ? 'Sửa công nghệ' : 'Lưu công nghệ mới',
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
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
                    _isPinned ? Icons.star_rounded : Icons.star_border_rounded,
                    color: _isPinned ? const Color(0xFFF59E0B) : null,
                    size: 25,
                  ),
                ),
                const SizedBox(width: 4),
              ],
            ),
            body: Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 28),
                children: [
                  // KHỐI 1: Dải ảnh công nghệ gọn gàng (Compact Filmstrip)
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: cardBg,
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: borderColor),
                      boxShadow: isDark
                          ? null
                          : const [
                              BoxShadow(
                                color: Color.fromRGBO(15, 23, 42, 0.04),
                                blurRadius: 16,
                                offset: Offset(0, 5),
                              ),
                            ],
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
                                      gradient: AppTheme.techGradient,
                                      borderRadius: BorderRadius.circular(9),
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
                                      style:
                                          theme.textTheme.titleSmall?.copyWith(
                                        fontWeight: FontWeight.w800,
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
                                    ? const Color.fromRGBO(139, 92, 246, 0.14)
                                    : (isDark
                                        ? const Color(0xFF1E293B)
                                        : const Color(0xFFF1F5F9)),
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
                                      ? AppTheme.violetAccent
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
                                  onTap: _isSaving ? null : _openInAppCamera,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: _CompactMediaTrigger(
                                  icon: Icons.photo_library_rounded,
                                  title: 'Chọn thư viện',
                                  subtitle: 'Chọn 1 hoặc nhiều ảnh',
                                  isPrimary: false,
                                  onTap: _isSaving ? null : _pickFromGallery,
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
                                    icon: Icons.add_photo_alternate_rounded,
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
                                    _newImagePaths[
                                        imgIdx - _retainedFileNames.length],
                                  );
                                }

                                return SizedBox(
                                  width: 104,
                                  height: 104,
                                  child: Stack(
                                    fit: StackFit.expand,
                                    children: [
                                      ClipRRect(
                                        borderRadius: BorderRadius.circular(16),
                                        child: file != null
                                            ? Image.file(
                                                file,
                                                fit: BoxFit.cover,
                                                errorBuilder: (context, error,
                                                        stackTrace) =>
                                                    Container(
                                                  color: colorScheme
                                                      .surfaceContainerHighest,
                                                  child: const Icon(
                                                    Icons.broken_image_outlined,
                                                  ),
                                                ),
                                              )
                                            : Container(
                                                color: colorScheme
                                                    .surfaceContainerHighest,
                                              ),
                                      ),
                                      if (imgIdx == 0)
                                        Positioned(
                                          left: 6,
                                          bottom: 6,
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 6,
                                              vertical: 2,
                                            ),
                                            decoration: BoxDecoration(
                                              color: const Color.fromRGBO(
                                                0,
                                                0,
                                                0,
                                                0.62,
                                              ),
                                              borderRadius:
                                                  BorderRadius.circular(6),
                                            ),
                                            child: const Text(
                                              'Bìa',
                                              style: TextStyle(
                                                color: Colors.white,
                                                fontSize: 10,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ),
                                        ),
                                      Positioned(
                                        top: 5,
                                        right: 5,
                                        child: GestureDetector(
                                          onTap: () {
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
                                          child: Container(
                                            padding: const EdgeInsets.all(4),
                                            decoration: const BoxDecoration(
                                              color: Color.fromRGBO(
                                                0,
                                                0,
                                                0,
                                                0.65,
                                              ),
                                              shape: BoxShape.circle,
                                            ),
                                            child: const Icon(
                                              Icons.close_rounded,
                                              color: Colors.white,
                                              size: 14,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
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
                      boxShadow: isDark
                          ? null
                          : const [
                              BoxShadow(
                                color: Color.fromRGBO(15, 23, 42, 0.04),
                                blurRadius: 16,
                                offset: Offset(0, 5),
                              ),
                            ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        TextFormField(
                          controller: _nameController,
                          textCapitalization: TextCapitalization.sentences,
                          textInputAction: TextInputAction.next,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                          decoration: const InputDecoration(
                            labelText: 'Tên / Mã công nghệ *',
                            hintText: 'VD: CN-01, Ne 40 Cotton, Chạy bông kết...',
                            prefixIcon: Icon(Icons.bookmark_outline_rounded),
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
                          children:
                              TechnologyFormScreen.presetTags.map((tagName) {
                            final selected = _selectedTag == tagName;
                            return QuickValuePill(
                              label: tagName,
                              selected: selected,
                              activeGradient: AppTheme.techGradient,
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
                          textCapitalization: TextCapitalization.sentences,
                          maxLines: 3,
                          minLines: 2,
                          style: const TextStyle(fontSize: 14.5),
                          decoration: const InputDecoration(
                            labelText: 'Ghi chú ngắn (tùy chọn)',
                            hintText: 'Số máy, chỉ số, tốc độ, lưu ý ca...',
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
                      gradient: AppTheme.techGradient,
                      onPressed: _isSaving ? null : _save,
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
        gradient: isPrimary ? AppTheme.techGradient : null,
        color: isPrimary
            ? null
            : (isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9)),
        borderRadius: BorderRadius.circular(16),
        border: isPrimary
            ? null
            : Border.all(
                color:
                    isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
              ),
        boxShadow: isPrimary
            ? const [
                BoxShadow(
                  color: Color.fromRGBO(139, 92, 246, 0.28),
                  blurRadius: 12,
                  offset: Offset(0, 4),
                ),
              ]
            : null,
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
                      : (isDark
                          ? const Color(0xFFC4B5FD)
                          : AppTheme.violetAccent),
                ),
                const SizedBox(height: 8),
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: isPrimary
                        ? Colors.white
                        : (isDark ? Colors.white : const Color(0xFF0F172A)),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    color: isPrimary
                        ? const Color(0xFFF3E8FF)
                        : (isDark
                            ? const Color(0xFF94A3B8)
                            : const Color(0xFF64748B)),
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
          gradient: isAccent ? AppTheme.techGradient : null,
          color: isAccent
              ? null
              : (isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9)),
          borderRadius: BorderRadius.circular(16),
          border: isAccent
              ? null
              : Border.all(
                  color: isDark
                      ? const Color(0xFF334155)
                      : const Color(0xFFE2E8F0),
                ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 22,
              color: isAccent
                  ? Colors.white
                  : (isDark ? const Color(0xFFC4B5FD) : AppTheme.violetAccent),
            ),
            const SizedBox(height: 6),
            Text(
              label,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: isAccent
                    ? Colors.white
                    : (isDark
                        ? const Color(0xFFE2E8F0)
                        : const Color(0xFF334155)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
