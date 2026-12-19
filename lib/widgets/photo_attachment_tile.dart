import 'dart:io';

import 'package:material_ui/material_ui.dart';

import 'cached_file_thumb.dart';

/// Ô ảnh thu gọn dùng chung (bo góc mượt, hiển thị nhãn tùy chọn & nút xóa `×`).
class PhotoAttachmentTile extends StatelessWidget {
  final File? file;
  final double size;
  final double borderRadius;
  final String? badgeLabel;
  final VoidCallback? onTap;
  final VoidCallback onRemove;

  const PhotoAttachmentTile({
    super.key,
    required this.file,
    this.size = 96,
    this.borderRadius = 14,
    this.badgeLabel,
    this.onTap,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final fallbackBg =
        Theme.of(context).colorScheme.surfaceContainerHighest;

    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        fit: StackFit.expand,
        children: [
          GestureDetector(
            onTap: onTap,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(borderRadius),
              child: file != null
                  ? CachedFileThumb(
                      file: file!,
                      width: size,
                      height: size,
                      fallback: Container(
                        color: fallbackBg,
                        child: const Icon(Icons.broken_image_outlined),
                      ),
                    )
                  : Container(color: fallbackBg),
            ),
          ),
          if (badgeLabel != null && badgeLabel!.isNotEmpty)
            Positioned(
              left: 6,
              bottom: 6,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: const Color.fromRGBO(0, 0, 0, 0.62),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  badgeLabel!,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          Positioned(
            top: 4,
            right: 4,
            child: GestureDetector(
              onTap: onRemove,
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: const BoxDecoration(
                  color: Color.fromRGBO(0, 0, 0, 0.65),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.close_rounded,
                  color: Colors.white,
                  size: 13,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
