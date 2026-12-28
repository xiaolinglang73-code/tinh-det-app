import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:permission_handler/permission_handler.dart';

enum MediaPermissionResult {
  granted,
  denied,
  permanentlyDenied,
}

/// Quản lý xin quyền Camera & Thư viện ảnh chuẩn iOS / Android.
class CameraPermissionService {
  /// Kiểm tra và chủ động hiện hộp thoại hệ thống xin quyền Camera.
  static Future<MediaPermissionResult> requestCamera() async {
    if (!Platform.isIOS && !Platform.isAndroid) {
      return MediaPermissionResult.granted;
    }

    try {
      var status = await Permission.camera.status;
      if (status.isGranted) {
        return MediaPermissionResult.granted;
      }

      if (status.isPermanentlyDenied || status.isRestricted) {
        return MediaPermissionResult.permanentlyDenied;
      }

      status = await Permission.camera.request();
      if (status.isGranted) {
        return MediaPermissionResult.granted;
      }
      if (status.isPermanentlyDenied || status.isRestricted) {
        return MediaPermissionResult.permanentlyDenied;
      }
      return MediaPermissionResult.denied;
    } catch (_) {
      // Fallback để plugin camera/image_picker tự kích hoạt quyền gốc của OS
      return MediaPermissionResult.granted;
    }
  }

  /// Kiểm tra và xin quyền Thư viện ảnh (chấp nhận cả quyền chọn giới hạn ảnh trên iOS 14+).
  static Future<MediaPermissionResult> requestPhotos() async {
    // Bộ chọn ảnh của Android không cần quyền; xin quyền ở đó sẽ bị từ chối.
    if (!Platform.isIOS) {
      return MediaPermissionResult.granted;
    }

    try {
      var status = await Permission.photos.status;
      if (status.isGranted || status.isLimited) {
        return MediaPermissionResult.granted;
      }

      if (status.isPermanentlyDenied || status.isRestricted) {
        return MediaPermissionResult.permanentlyDenied;
      }

      status = await Permission.photos.request();
      if (status.isGranted || status.isLimited) {
        return MediaPermissionResult.granted;
      }
      if (status.isPermanentlyDenied || status.isRestricted) {
        return MediaPermissionResult.permanentlyDenied;
      }
      return MediaPermissionResult.denied;
    } catch (_) {
      return MediaPermissionResult.granted;
    }
  }

  static Future<void> showOpenSettingsDialog(
    BuildContext context, {
    required String title,
    required String message,
  }) async {
    final shouldOpen = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
        ),
        title: Text(
          title,
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Để sau'),
          ),
          FilledButton.icon(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            icon: const Icon(Icons.settings_outlined, size: 18),
            label: const Text('Mở Cài đặt'),
          ),
        ],
      ),
    );

    if (shouldOpen == true) {
      await openAppSettings();
    }
  }
}
