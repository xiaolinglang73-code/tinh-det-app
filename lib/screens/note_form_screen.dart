import 'package:material_ui/material_ui.dart';

import '../models/note_item.dart';
import '../services/note_storage.dart';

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
      lightBg: Color(0xFFFFFBEB),
      darkBg: Color(0xFF2B2412),
      accent: Color(0xFFF59E0B),
      label: 'Vàng nắng',
    ),
    NotePalette(
      lightBg: Color(0xFFF0F9FF),
      darkBg: Color(0xFF102536),
      accent: Color(0xFF0EA5E9),
      label: 'Xanh trời',
    ),
    NotePalette(
      lightBg: Color(0xFFECFDF5),
      darkBg: Color(0xFF102A22),
      accent: Color(0xFF10B981),
      label: 'Xanh ngọc',
    ),
    NotePalette(
      lightBg: Color(0xFFFDF2F8),
      darkBg: Color(0xFF2E1425),
      accent: Color(0xFFEC4899),
      label: 'Hồng san hô',
    ),
    NotePalette(
      lightBg: Color(0xFFF5F3FF),
      darkBg: Color(0xFF1F1638),
      accent: Color(0xFF8B5CF6),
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

  int _colorIndex = 0;
  bool _isPinned = false;
  bool _isSaving = false;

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
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _contentController.dispose();
    super.dispose();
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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final palette = NotePalette.byIndex(_colorIndex);

    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: Scaffold(
        backgroundColor: isDark ? palette.darkBg : palette.lightBg,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          title: Text(_isEditing ? 'Sửa ghi chú' : 'Ghi chú mới'),
          actions: [
            IconButton(
              icon: Icon(
                _isPinned ? Icons.push_pin_rounded : Icons.push_pin_outlined,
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
        body: Form(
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
                children: List.generate(NotePalette.options.length, (idx) {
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
                                  color: isDark ? Colors.white : Colors.black87,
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
              const SizedBox(height: 18),

              TextFormField(
                controller: _titleController,
                textCapitalization: TextCapitalization.sentences,
                textInputAction: TextInputAction.next,
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
                decoration: InputDecoration(
                  labelText: 'Tiêu đề ghi chú *',
                  hintText: 'Ví dụ: Lưu ý máy dệt số 3, Lô sợi mới...',
                  filled: true,
                  fillColor: isDark
                      ? const Color.fromRGBO(255, 255, 255, 0.06)
                      : const Color.fromRGBO(255, 255, 255, 0.85),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Vui lòng nhập tiêu đề ghi chú';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),

              TextFormField(
                controller: _contentController,
                textCapitalization: TextCapitalization.sentences,
                maxLines: 12,
                minLines: 6,
                style: theme.textTheme.bodyLarge?.copyWith(height: 1.5),
                decoration: InputDecoration(
                  labelText: 'Nội dung ghi chú',
                  hintText: 'Nhập thông số máy, lưu ý ca làm, công thức cần nhớ...',
                  alignLabelWithHint: true,
                  filled: true,
                  fillColor: isDark
                      ? const Color.fromRGBO(255, 255, 255, 0.06)
                      : const Color.fromRGBO(255, 255, 255, 0.85),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
              ),
              const SizedBox(height: 22),

              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _isSaving ? null : _save,
                  icon: const Icon(Icons.check_rounded),
                  label: Text(_isEditing ? 'Cập nhật ghi chú' : 'Lưu ghi chú'),
                  style: FilledButton.styleFrom(
                    backgroundColor: palette.accent,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 15),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
