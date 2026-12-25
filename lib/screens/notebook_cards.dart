part of 'notebook_screen.dart';

/// Chip lọc chính: mục đang chọn dùng màu chữ đậm làm nền.
class _InkChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _InkChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Semantics(
      button: true,
      selected: selected,
      child: AppPressable(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
          decoration: BoxDecoration(
            color: selected ? AppTheme.inkOf(isDark) : AppTheme.fillOf(isDark),
            borderRadius: BorderRadius.circular(22),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: selected
                  ? (isDark ? AppTheme.night : AppTheme.paper)
                  : AppTheme.inkOf(isDark),
            ),
          ),
        ),
      ),
    );
  }
}

class _AddSheet extends StatelessWidget {
  const _AddSheet();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    Widget option(IconData icon, String title, String detail, Widget screen) {
      return ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 20),
        leading: Icon(icon, size: 26),
        title: Text(title, style: theme.textTheme.titleMedium),
        subtitle: Text(detail, style: theme.textTheme.bodySmall),
        onTap: () => Navigator.pop(context, screen),
      );
    }

    return AppSheetFrame(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          option(
            Icons.document_scanner_outlined,
            'Thêm công nghệ',
            'Ảnh tờ công nghệ kèm tên để tra lại',
            const TechnologyFormScreen(),
          ),
          option(
            Icons.edit_note_rounded,
            'Thêm ghi chú',
            'Thông số máy, bàn giao ca, ảnh thực tế',
            const NoteFormScreen(),
          ),
        ],
      ),
    );
  }
}

class _EmptyMessage extends StatelessWidget {
  final String title;
  final String? detail;
  final String? actionLabel;
  final VoidCallback? onAction;

  const _EmptyMessage({
    required this.title,
    this.detail,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(
          children: [
            Text(
              title,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleLarge,
            ),
            if (detail != null) ...[
              const SizedBox(height: 6),
              Text(
                detail!,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
            if (actionLabel != null) ...[
              const SizedBox(height: 18),
              GradientPillButton(
                label: actionLabel!,
                icon: Icons.add_rounded,
                gradient: AppTheme.brandGradient,
                onPressed: onAction,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

String _technologyMeta(TechnologyItem item) => [
      if (item.tag.isNotEmpty) item.tag,
      '${item.imageFileNames.length} ảnh',
    ].join(', ');

class _TechnologyCover extends StatelessWidget {
  final File? file;

  const _TechnologyCover({required this.file});

  @override
  Widget build(BuildContext context) {
    final placeholder = ColoredBox(
      color: AppTheme.spec.primary,
      child: const Center(
        child: Icon(Icons.image_outlined, color: Colors.white, size: 28),
      ),
    );
    if (file == null) return placeholder;
    return CachedFileThumb(
      file: file!,
      decodeHintLogicalSize: 200,
      fallback: placeholder,
    );
  }
}

class _TechnologyGridCard extends StatelessWidget {
  final TechnologyItem item;
  final File? cover;
  final VoidCallback onTap;
  final VoidCallback onTogglePin;

  const _TechnologyGridCard({
    required this.item,
    required this.cover,
    required this.onTap,
    required this.onTogglePin,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppPressable(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Stack(
              fit: StackFit.expand,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: _TechnologyCover(file: cover),
                ),
                Positioned(
                  top: 0,
                  right: 0,
                  child: IconButton(
                    tooltip: item.isPinned ? 'Bỏ ghim' : 'Ghim',
                    onPressed: onTogglePin,
                    icon: Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        color: item.isPinned
                            ? AppTheme.thread
                            : Colors.white.withValues(alpha: 0.88),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        item.isPinned
                            ? Icons.push_pin_rounded
                            : Icons.push_pin_outlined,
                        size: 16,
                        color: AppTheme.ink,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 7),
          Text(
            item.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.titleSmall?.copyWith(
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
          Text(
            _technologyMeta(item),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _TechnologyRow extends StatelessWidget {
  final TechnologyItem item;
  final File? cover;
  final VoidCallback onTap;
  final VoidCallback onTogglePin;

  const _TechnologyRow({
    required this.item,
    required this.cover,
    required this.onTap,
    required this.onTogglePin,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return AppPressable(
      onTap: onTap,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: AppTheme.lineOf(isDark))),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: SizedBox.square(
                  dimension: 56,
                  child: _TechnologyCover(file: cover),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      item.note.isNotEmpty ? item.note : _technologyMeta(item),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              _PinButton(isPinned: item.isPinned, onPressed: onTogglePin),
            ],
          ),
        ),
      ),
    );
  }
}

class _PinButton extends StatelessWidget {
  final bool isPinned;
  final VoidCallback onPressed;

  const _PinButton({required this.isPinned, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return IconButton(
      tooltip: isPinned ? 'Bỏ ghim' : 'Ghim lên đầu',
      onPressed: onPressed,
      icon: Icon(
        isPinned ? Icons.push_pin_rounded : Icons.push_pin_outlined,
        size: 20,
        color:
            isPinned ? AppTheme.primaryOf(isDark) : AppTheme.mutedOf(isDark),
      ),
    );
  }
}

class _NoteCard extends StatelessWidget {
  final NoteItem note;
  final List<File> photos;
  final VoidCallback onTap;
  final VoidCallback onTogglePin;
  final VoidCallback onDelete;
  final ValueChanged<int> onOpenPhoto;

  const _NoteCard({
    required this.note,
    required this.photos,
    required this.onTap,
    required this.onTogglePin,
    required this.onDelete,
    required this.onOpenPhoto,
  });

  static String _formatDate(DateTime dt) {
    String two(int v) => v.toString().padLeft(2, '0');
    return '${two(dt.day)}/${two(dt.month)}, ${two(dt.hour)}:${two(dt.minute)}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final palette = NotePalette.byIndex(note.colorIndex);

    return Material(
      color: isDark ? palette.darkBg : palette.lightBg,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 4, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      note.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  _PinButton(isPinned: note.isPinned, onPressed: onTogglePin),
                  IconButton(
                    tooltip: 'Xóa',
                    onPressed: onDelete,
                    icon: Icon(
                      Icons.delete_outline_rounded,
                      size: 20,
                      color: AppTheme.mutedOf(isDark),
                    ),
                  ),
                ],
              ),
              if (note.content.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(right: 12, bottom: 8),
                  child: Text(
                    note.content,
                    maxLines: 4,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium,
                  ),
                ),
              if (photos.isNotEmpty) ...[
                SizedBox(
                  height: 78,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: photos.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 8),
                    itemBuilder: (_, i) => GestureDetector(
                      onTap: () => onOpenPhoto(i),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: CachedFileThumb(
                          file: photos[i],
                          width: 78,
                          height: 78,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
              ],
              Text(
                _formatDate(note.updatedAt),
                style: theme.textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
