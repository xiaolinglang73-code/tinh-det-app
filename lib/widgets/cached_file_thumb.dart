import 'dart:io';

import 'package:material_ui/material_ui.dart';

/// Hiển thị ảnh thumbnail từ file cục bộ với `cacheWidth` tự động theo mật độ màn hình
/// giúp giảm mạnh RAM tiêu thụ khi cuộn danh sách dài chứa nhiều ảnh độ phân giải cao.
class CachedFileThumb extends StatelessWidget {
  final File file;
  final double? width;
  final double? height;
  final double decodeHintLogicalSize;
  final BoxFit fit;
  final Widget? fallback;

  const CachedFileThumb({
    super.key,
    required this.file,
    this.width,
    this.height,
    this.decodeHintLogicalSize = 180,
    this.fit = BoxFit.cover,
    this.fallback,
  });

  int _computeCacheWidth(BuildContext context) {
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final baseLogical = width ?? height ?? decodeHintLogicalSize;
    return (baseLogical * dpr).round().clamp(120, 640);
  }

  @override
  Widget build(BuildContext context) {
    return Image.file(
      file,
      width: width,
      height: height,
      fit: fit,
      cacheWidth: _computeCacheWidth(context),
      filterQuality: FilterQuality.medium,
      errorBuilder: (context, error, stackTrace) =>
          fallback ??
          Container(
            width: width,
            height: height,
            color: Colors.black12,
            child: const Icon(
              Icons.broken_image_outlined,
              color: Colors.white54,
              size: 22,
            ),
          ),
    );
  }
}
