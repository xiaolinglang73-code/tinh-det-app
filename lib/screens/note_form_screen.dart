import 'dart:io';

import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../models/note_item.dart';
import '../services/camera_permission_service.dart';
import '../services/note_storage.dart';
import '../widgets/modern_controls.dart';
import '../widgets/photo_attachment_tile.dart';
import '../widgets/unsaved_changes_guard.dart';
import '../widgets/zoomable_photo_gallery.dart';
import 'tech_camera_screen.dart';

class NotePalette {
  final Color lightBg;
  final Color darkBg;
  final Color accent;
  final String label;

  const NotePalette({
    required this.lightBg,
    required this.darkBg,
    required this.accent,
    required this.label,
  });

  static const List<NotePalette> options = [
    NotePalette(
      lightBg: Color(0xFFFDF8EE),
      darkBg: Color(0xFF24221C),
      accent: Color(0xFFC49250),
      label: 'Vàng dịu',
    ),
    NotePalette(
      lightBg: Color(0xFFF2F7FD),
      darkBg: Color(0xFF172230),
      accent: Color(0xFF4C67F5),
      label: 'Xanh trời',
    ),
    NotePalette(
      lightBg: Color(0xFFF0FAF6),
      darkBg: Color(0xFF152721),
      accent: Color(0xFF499E83),
      label: 'Xanh ngọc',
    ),
    NotePalette(
      lightBg: Color(0xFFFBF3F7),
      darkBg: Color(0xFF291A22),
      accent: Color(0xFFB57294),
      label: 'Hồng phấn',
    ),
    NotePalette(
      lightBg: Color(0xFFF5F3FC),
      darkBg: Color(0xFF1F1C30),
      accent: Color(0xFF7B6DC2),
      label: 'Tím pastel',
    ),
  ];

  static NotePalette byIndex(int index) {
    if (index < 0 || index >= options.length) return options.first;
    return options[index];
  }
}

class NoteFormScreen extends StatefulWidget {
  final NoteItem? existingNote;

  const NoteFormScreen({super.key, this.existingNote});

  @override
  State<NoteFormScreen> createState() => _NoteFormScreenState();
}

class _NoteFormScreenState extends State<NoteFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _contentController = TextEditingController();
  final _picker = ImagePicker();

  int _colorIndex = 0;
  bool _isPinned = false;
  bool _isSaving = false;

  late List<String> _retainedFileNames;
  final List<String> _newImagePaths = [];
  Directory? _imagesDir;

  bool get _isEditing => widget.existingNote != null;

  @override
  void initState() {
    super.initState();
    final note = widget.existingNote;
    if (note != null) {
      _titleController.text = note.title;
      _contentController.text = note.content;
      _colorIndex = note.colorIndex;
      _isPinned = note.isPinned;
      _retainedFileNames = List<String>.from(note.imageFileNames);
    } else {
      _retainedFileNames = [];
    }
    _loadImagesDir();
  }

  bool get _isDirty {
    final note = widget.existingNote;
    return _titleController.text.trim() != (note?.title ?? '') ||
        _contentController.text.trim() != (note?.content ?? '') ||
        _newImagePaths.isNotEmpty ||
        _retainedFileNames.length != (note?.imageFileNames.length ?? 0) ||
        (note != null &&
            (_colorIndex != note.colorIndex || _isPinned != note.isPinned));
  }

  Future<void> _loadImagesDir() async {
    try {
      final dir = await NoteStorage.instance.getImagesDir();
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
    _titleController.dispose();
    _contentController.dispose();
    super.dispose();
  }

  Future<void> _openCamera() async {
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
            'Hãy bật quyền Ảnh trong Cài đặt điện thoại để đính kèm ảnh vào ghi chú.',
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

    setState(() {
      _isSaving = true;
    });

    try {
      final saved = await NoteStorage.instance.saveNote(
        existing: widget.existingNote,
        title: _titleController.text,
        content: _contentController.text,
        colorIndex: _colorIndex,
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
          content: Text('Không thể lưu ghi chú. Vui lòng thử lại.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  void _openPreview(List<File> files, int initialIndex) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => NotePhotoGalleryScreen(
          title: _titleController.text.trim().isEmpty
              ? 'Ảnh ghi chú'
              : _titleController.text.trim(),
          files: files,
          initialIndex: initialIndex,
        ),
      ),
    );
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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final palette = NotePalette.byIndex(_colorIndex);
    final totalImages = _retainedFileNames.length + _newImagePaths.length;
    final imageFiles = _currentImageFiles();

    return UnsavedChangesGuard(
      watch: [_titleController, _contentController],
      isDirty: () => _isDirty,
      child: AdaptivePhoneFrame(
        child: GestureDetector(
          onTap: () => FocusScope.of(context).unfocus(),
          child: Scaffold(
            backgroundColor: isDark ? palette.darkBg : palette.lightBg,
            appBar: AppBar(
              backgroundColor: Colors.transparent,
              title: Text(_isEditing ? 'Sửa ghi chú' : 'Ghi chú mới'),
              actions: [
                IconButton(
                  icon: Icon(
                    _isPinned
                        ? Icons.push_pin_rounded
                        : Icons.push_pin_outlined,
                    color: _isPinned ? palette.accent : null,
                  ),
                  tooltip: _isPinned ? 'Bỏ ghim' : 'Ghim lên đầu',
                  onPressed: () {
                    setState(() {
                      _isPinned = !_isPinned;
                    });
                  },
                ),
                Padding(
                  padding: const EdgeInsets.only(right: 10),
                  child: FilledButton(
                    onPressed: _isSaving ? null : _save,
                    style: FilledButton.styleFrom(
                      backgroundColor: palette.accent,
                      foregroundColor: Colors.white,
                    ),
                    child: const Text('Lưu'),
                  ),
                ),
              ],
            ),
            body: Stack(
              children: [
                Form(
                  key: _formKey,
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                    children: [
                      // Chọn màu thẻ ghi chú
                      Text(
                        'Chọn màu thẻ:',
                        style: theme.textTheme.labelMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children:
                            List.generate(NotePalette.options.length, (idx) {
                          final opt = NotePalette.options[idx];
                          final selected = idx == _colorIndex;
                          return Padding(
                            padding: const EdgeInsets.only(right: 12),
                            child: GestureDetector(
                              onTap: () {
                                setState(() {
                                  _colorIndex = idx;
                                });
                              },
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 160),
                                width: 34,
                                height: 34,
                                decoration: BoxDecoration(
                                  color: opt.accent,
                                  shape: BoxShape.circle,
                                  border: selected
                                      ? Border.all(
                                          color: isDark
                                              ? Colors.white
                                              : Colors.black87,
                                          width: 2.5,
                                        )
                                      : null,
                                ),
                                child: selected
                                    ? const Icon(
                                        Icons.check_rounded,
                                        color: Colors.white,
                                        size: 18,
                                      )
                                    : null,
                              ),
                            ),
                          );
                        }),
                      ),
                      const SizedBox(height: 16),

                      TextFormField(
                        controller: _titleController,
                        textCapitalization: TextCapitalization.sentences,
                        textInputAction: TextInputAction.next,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                        decoration: InputDecoration(
                          labelText: 'Tiêu đề ghi chú *',
                          hintText: 'Ví dụ: Lưu ý máy dệt số 3, Lô sợi mới...',
                          fillColor: isDark
                              ? const Color.fromRGBO(255, 255, 255, 0.06)
                              : const Color.fromRGBO(255, 255, 255, 0.90),
                        ),
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'Vui lòng nhập tiêu đề ghi chú';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 14),

                      // Khu vực đính kèm ảnh vào ghi chú (Chụp Camera hoặc Thư viện)
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: isDark
                              ? const Color.fromRGBO(255, 255, 255, 0.06)
                              : const Color.fromRGBO(255, 255, 255, 0.88),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: Color.fromRGBO(
                              (palette.accent.r * 255).round(),
                              (palette.accent.g * 255).round(),
                              (palette.accent.b * 255).round(),
                              0.32,
                            ),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Icon(
                                  Icons.photo_library_outlined,
                                  size: 18,
                                  color: palette.accent,
                                ),
                                Text(
                                  totalImages == 0
                                      ? 'Đính kèm ảnh (tùy chọn)'
                                      : 'Ảnh đính kèm ($totalImages)',
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                FilledButton.tonalIcon(
                                  onPressed: _isSaving ? null : _openCamera,
                                  style: FilledButton.styleFrom(
                                    backgroundColor: palette.accent,
                                    foregroundColor: Colors.white,
                                    visualDensity: VisualDensity.compact,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 11,
                                      vertical: 6,
                                    ),
                                  ),
                                  icon: const Icon(
                                    Icons.camera_alt_rounded,
                                    size: 16,
                                  ),
                                  label: const Text('Chụp ảnh'),
                                ),
                                OutlinedButton.icon(
                                  onPressed:
                                      _isSaving ? null : _pickFromGallery,
                                  style: OutlinedButton.styleFrom(
                                    visualDensity: VisualDensity.compact,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 11,
                                      vertical: 6,
                                    ),
                                  ),
                                  icon: const Icon(
                                    Icons.add_photo_alternate_outlined,
                                    size: 16,
                                  ),
                                  label: const Text('Thư viện'),
                                ),
                              ],
                            ),
                            if (totalImages > 0) ...[
                              const SizedBox(height: 12),
                              SizedBox(
                                height: 92,
                                child: ListView.separated(
                                  scrollDirection: Axis.horizontal,
                                  itemCount: totalImages,
                                  separatorBuilder: (context, index) =>
                                      const SizedBox(width: 9),
                                  itemBuilder: (context, index) {
                                    final isExisting =
                                        index < _retainedFileNames.length;
                                    File? file;
                                    if (isExisting && _imagesDir != null) {
                                      file = File(
                                        '${_imagesDir!.path}${Platform.pathSeparator}${_retainedFileNames[index]}',
                                      );
                                    } else if (!isExisting) {
                                      file = File(
                                        _newImagePaths[
                                            index - _retainedFileNames.length],
                                      );
                                    }

                                    return PhotoAttachmentTile(
                                      file: file,
                                      size: 92,
                                      borderRadius: 14,
                                      onTap: imageFiles.isNotEmpty &&
                                              index < imageFiles.length
                                          ? () =>
                                              _openPreview(imageFiles, index)
                                          : null,
                                      onRemove: () {
                                        HapticFeedback.selectionClick();
                                        setState(() {
                                          if (isExisting) {
                                            _retainedFileNames.removeAt(index);
                                          } else {
                                            _newImagePaths.removeAt(
                                              index - _retainedFileNames.length,
                                            );
                                          }
                                        });
                                      },
                                    );
                                  },
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),

                      const SizedBox(height: 14),

                      TextFormField(
                        controller: _contentController,
                        textCapitalization: TextCapitalization.sentences,
                        maxLines: 10,
                        minLines: 5,
                        style: theme.textTheme.bodyLarge?.copyWith(height: 1.5),
                        decoration: InputDecoration(
                          labelText: 'Nội dung ghi chú',
                          hintText:
                              'Nhập thông số máy, lưu ý ca làm, công thức cần nhớ...',
                          alignLabelWithHint: true,
                          fillColor: isDark
                              ? const Color.fromRGBO(255, 255, 255, 0.06)
                              : const Color.fromRGBO(255, 255, 255, 0.90),
                        ),
                      ),
                      const SizedBox(height: 20),

                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          onPressed: _isSaving ? null : _save,
                          icon: const Icon(Icons.check_rounded),
                          label: Text(
                              _isEditing ? 'Cập nhật ghi chú' : 'Lưu ghi chú'),
                          style: FilledButton.styleFrom(
                            backgroundColor: palette.accent,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 15),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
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
    );
  }
}

/// Màn hình xem phóng to ảnh đính kèm trong Ghi chú.
class NotePhotoGalleryScreen extends StatelessWidget {
  final String title;
  final List<File> files;
  final int initialIndex;

  const NotePhotoGalleryScreen({
    super.key,
    required this.title,
    required this.files,
    required this.initialIndex,
  });

  @override
  Widget build(BuildContext context) {
    return ZoomablePhotoGallery(
      title: title,
      files: files,
      initialIndex: initialIndex,
      emptyIconSize: 56,
    );
  }
}
