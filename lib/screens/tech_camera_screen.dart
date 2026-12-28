import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:permission_handler/permission_handler.dart';

import '../services/camera_permission_service.dart';
import '../theme/app_theme.dart';
import '../widgets/modern_controls.dart';
import '../widgets/photo_attachment_tile.dart';

/// Màn hình Camera tích hợp sẵn trong app để xin quyền & chụp nhanh bảng công nghệ
/// (hỗ trợ chụp 1 hoặc nhiều tờ liên tiếp, bật đèn Flash, khung căn chỉnh tài liệu).
class TechCameraScreen extends StatefulWidget {
  const TechCameraScreen({super.key});

  @override
  State<TechCameraScreen> createState() => _TechCameraScreenState();
}

class _TechCameraScreenState extends State<TechCameraScreen>
    with WidgetsBindingObserver {
  CameraController? _controller;
  List<CameraDescription> _cameras = [];
  int _selectedCameraIndex = 0;

  bool _isInitializing = true;
  bool _isCapturing = false;
  bool _torchEnabled = false;
  bool _pausedByLifecycle = false;
  MediaPermissionResult _permissionState = MediaPermissionResult.granted;
  String? _noCameraMessage;

  final List<String> _capturedPaths = [];
  final ImagePicker _fallbackPicker = ImagePicker();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initCameraFlow();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller?.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused) {
      if (_isInitializing) return;
      final ctrl = _controller;
      if (ctrl != null) {
        _controller = null;
        _torchEnabled = false;
        _pausedByLifecycle = true;
        ctrl.dispose();
        if (mounted) {
          setState(() {});
        }
      }
    } else if (state == AppLifecycleState.resumed) {
      if (_isInitializing) return;
      if (_pausedByLifecycle ||
          _permissionState != MediaPermissionResult.granted) {
        _pausedByLifecycle = false;
        _initCameraFlow();
      }
    }
  }

  Future<void> _initCameraFlow() async {
    setState(() {
      _isInitializing = true;
      _noCameraMessage = null;
    });

    final perm = await CameraPermissionService.requestCamera();
    if (!mounted) return;

    if (perm != MediaPermissionResult.granted) {
      setState(() {
        _permissionState = perm;
        _isInitializing = false;
      });
      return;
    }

    try {
      final cameras = await availableCameras();
      if (!mounted) return;

      if (cameras.isEmpty) {
        setState(() {
          _permissionState = MediaPermissionResult.granted;
          _noCameraMessage = Platform.isIOS || Platform.isAndroid
              ? 'Không tìm thấy camera khả dụng trên thiết bị này.'
              : 'Máy tính hiện chưa gắn Webcam. Khi cài lên điện thoại, màn hình này sẽ xin quyền và mở trực tiếp Camera sau để chụp bảng công nghệ.';
          _isInitializing = false;
        });
        return;
      }

      // Ưu tiên chọn Camera sau (back) để chụp tài liệu công nghệ nét nhất
      var backIdx = cameras.indexWhere(
        (c) => c.lensDirection == CameraLensDirection.back,
      );
      if (backIdx < 0) backIdx = 0;

      _cameras = cameras;
      await _startController(backIdx);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _noCameraMessage =
            'Không thể khởi động Camera trực tiếp trên thiết bị này. Bạn có thể chọn ảnh từ thư viện bên dưới.';
        _isInitializing = false;
      });
    }
  }

  Future<void> _startController(int index) async {
    final prev = _controller;
    _controller = null;
    await prev?.dispose();

    final controller = CameraController(
      _cameras[index],
      // Màn hình máy nhiều số nhỏ: 1080p để AI và người đọc rõ hơn 720p.
      ResolutionPreset.veryHigh,
      enableAudio: false,
    );

    try {
      await controller.initialize();
      if (!mounted) {
        await controller.dispose();
        return;
      }
      setState(() {
        _selectedCameraIndex = index;
        _controller = controller;
        _torchEnabled = false;
        _permissionState = MediaPermissionResult.granted;
        _isInitializing = false;
      });
    } catch (_) {
      await controller.dispose();
      MediaPermissionResult nextPermission = MediaPermissionResult.granted;
      if (Platform.isIOS || Platform.isAndroid) {
        try {
          final status = await Permission.camera.status;
          if (status.isPermanentlyDenied || status.isRestricted) {
            nextPermission = MediaPermissionResult.permanentlyDenied;
          } else if (!status.isGranted) {
            nextPermission = MediaPermissionResult.denied;
          }
        } catch (_) {}
      }
      if (!mounted) return;
      setState(() {
        _permissionState = nextPermission;
        _noCameraMessage = nextPermission == MediaPermissionResult.granted
            ? 'Không thể khởi động ống kính Camera lúc này. Bạn có thể thử mở lại hoặc chọn ảnh từ máy.'
            : null;
        _isInitializing = false;
      });
    }
  }

  Future<void> _toggleTorch() async {
    final ctrl = _controller;
    if (ctrl == null || !ctrl.value.isInitialized) return;
    try {
      final next = !_torchEnabled;
      await ctrl.setFlashMode(next ? FlashMode.torch : FlashMode.off);
      if (!mounted) return;
      setState(() {
        _torchEnabled = next;
      });
    } catch (_) {
      // Một số camera trước hoặc webcam không hỗ trợ đèn Flash
    }
  }

  Future<void> _switchCamera() async {
    if (_cameras.length < 2 || _isInitializing) return;
    setState(() {
      _isInitializing = true;
    });
    final nextIndex = (_selectedCameraIndex + 1) % _cameras.length;
    await _startController(nextIndex);
  }

  Future<void> _takePhoto() async {
    final ctrl = _controller;
    if (ctrl == null || !ctrl.value.isInitialized || _isCapturing) return;

    HapticFeedback.mediumImpact();
    setState(() {
      _isCapturing = true;
    });

    try {
      final file = await ctrl.takePicture();
      if (!mounted) return;
      setState(() {
        _capturedPaths.add(file.path);
        _isCapturing = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isCapturing = false;
      });
    }
  }

  Future<void> _pickFallbackFromGallery() async {
    final perm = await CameraPermissionService.requestPhotos();
    if (!mounted) return;
    if (perm == MediaPermissionResult.permanentlyDenied) {
      await CameraPermissionService.showOpenSettingsDialog(
        context,
        title: 'Cần quyền Thư viện ảnh',
        message:
            'Vui lòng bật quyền Ảnh trong Cài đặt điện thoại để chọn ảnh công nghệ.',
      );
      return;
    }

    try {
      final files = await _fallbackPicker.pickMultiImage(
        imageQuality: 90,
        maxWidth: 2200,
      );
      if (!mounted || files.isEmpty) return;
      final all = [..._capturedPaths, ...files.map((e) => e.path)];
      Navigator.of(context).pop(all);
    } catch (_) {
      // Bỏ qua nếu người dùng hủy hộp thoại
    }
  }

  void _finishWithCaptured() {
    Navigator.of(context).pop(_capturedPaths);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF060911),
      body: SafeArea(
        child: Column(
          children: [
            // Thanh điều khiển phía trên kiểu Camera iOS
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
              child: Row(
                children: [
                  _RoundGlassIconButton(
                    icon: Icons.close_rounded,
                    onTap: () => Navigator.of(context).pop(_capturedPaths),
                  ),
                  const Expanded(
                    child: Column(
                      children: [
                        Text(
                          'Chụp bảng công nghệ',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 15.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          'Căn bảng công nghệ vào khung sáng',
                          style: TextStyle(
                            color: Color(0xFF8A90AB),
                            fontSize: 11.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (_controller != null && _controller!.value.isInitialized)
                    _RoundGlassIconButton(
                      icon: _torchEnabled
                          ? Icons.flash_on_rounded
                          : Icons.flash_off_rounded,
                      active: _torchEnabled,
                      onTap: _toggleTorch,
                    )
                  else
                    const SizedBox(width: 40),
                ],
              ),
            ),

            // Vùng Viewfinder / Xin quyền / Thông báo
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(26),
                  child: _buildCenterBody(),
                ),
              ),
            ),

            // Dải ảnh vừa chụp (nếu đã chụp >= 1 tấm)
            if (_capturedPaths.isNotEmpty)
              SizedBox(
                height: 74,
                child: ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                  scrollDirection: Axis.horizontal,
                  itemCount: _capturedPaths.length,
                  separatorBuilder: (context, index) =>
                      const SizedBox(width: 8),
                  itemBuilder: (context, index) {
                    return PhotoAttachmentTile(
                      file: File(_capturedPaths[index]),
                      size: 60,
                      borderRadius: 12,
                      onRemove: () {
                        HapticFeedback.selectionClick();
                        setState(() {
                          _capturedPaths.removeAt(index);
                        });
                      },
                    );
                  },
                ),
              ),

            // Cụm nút Chụp / Thư viện / Hoàn tất phía dưới
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  // Chọn nhanh từ thư viện
                  _BottomActionChip(
                    icon: Icons.photo_library_rounded,
                    label: 'Thư viện',
                    onTap: _pickFallbackFromGallery,
                  ),

                  // Nút bấm chụp hình tròn đôi chuẩn iPhone
                  GestureDetector(
                    onTap: (_controller != null &&
                            _controller!.value.isInitialized)
                        ? _takePhoto
                        : null,
                    child: Opacity(
                      opacity: (_controller != null &&
                              _controller!.value.isInitialized)
                          ? 1.0
                          : 0.35,
                      child: Container(
                        width: 74,
                        height: 74,
                        padding: const EdgeInsets.all(5),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 3.5),
                        ),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 120),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: _isCapturing
                                ? const Color(0xFF4C67F5)
                                : Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ),

                  // Nút Đổi cam hoặc Dùng ảnh đã chụp
                  if (_capturedPaths.isNotEmpty)
                    GradientPillButton(
                      label: 'Dùng (${_capturedPaths.length})',
                      icon: Icons.check_rounded,
                      gradient: AppTheme.techGradient,
                      compact: true,
                      onPressed: _finishWithCaptured,
                    )
                  else if (_cameras.length > 1)
                    _BottomActionChip(
                      icon: Icons.cameraswitch_rounded,
                      label: 'Đổi cam',
                      onTap: _switchCamera,
                    )
                  else
                    const SizedBox(width: 82),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCenterBody() {
    if (_isInitializing) {
      return Container(
        color: const Color(0xFF0F172A),
        child: const Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(color: Color(0xFF4C67F5)),
              SizedBox(height: 14),
              Text(
                'Đang kiểm tra quyền & mở Camera...',
                style: TextStyle(color: Colors.white70, fontSize: 13.5),
              ),
            ],
          ),
        ),
      );
    }

    if (_permissionState != MediaPermissionResult.granted) {
      final isPermanent =
          _permissionState == MediaPermissionResult.permanentlyDenied;
      return Container(
        padding: const EdgeInsets.all(24),
        decoration: const BoxDecoration(
          color: Color(0xFF0F172A),
        ),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  gradient: AppTheme.techGradient,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.camera_alt_rounded,
                  color: Colors.white,
                  size: 36,
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Cấp quyền mở Camera',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                isPermanent
                    ? 'Quyền Camera đang tắt trong Cài đặt điện thoại. Hãy bấm nút bên dưới để bật Camera cho ứng dụng YIDOAN.'
                    : 'Ứng dụng cần quyền Camera để chụp trực tiếp bảng công nghệ dệt lưu vào máy.',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Color(0xFF8A90AB),
                  fontSize: 13.5,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 20),
              GradientPillButton(
                label: isPermanent ? 'Mở Cài đặt bật Camera' : 'Cho phép Camera',
                icon: isPermanent
                    ? Icons.settings_rounded
                    : Icons.lock_open_rounded,
                gradient: AppTheme.techGradient,
                onPressed: () async {
                  if (isPermanent) {
                    await openAppSettings();
                  } else {
                    await _initCameraFlow();
                  }
                },
              ),
            ],
          ),
        ),
      );
    }

    if (_noCameraMessage != null ||
        _controller == null ||
        !_controller!.value.isInitialized) {
      return Container(
        padding: const EdgeInsets.all(24),
        color: const Color(0xFF0F172A),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: const Color.fromRGBO(56, 189, 248, 0.14),
                  borderRadius: BorderRadius.circular(22),
                ),
                child: const Icon(
                  Icons.linked_camera_rounded,
                  color: Color(0xFF4C67F5),
                  size: 40,
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Chế độ Camera Công Nghệ',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                _noCameraMessage ?? 'Đang chuẩn bị ống kính...',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Color(0xFF8A90AB),
                  fontSize: 13,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 20),
              GradientPillButton(
                label: 'Chọn ảnh từ máy',
                icon: Icons.photo_library_rounded,
                gradient: AppTheme.techGradient,
                onPressed: _pickFallbackFromGallery,
              ),
              const SizedBox(height: 10),
              TextButton.icon(
                onPressed: _initCameraFlow,
                icon: const Icon(
                  Icons.refresh_rounded,
                  size: 18,
                  color: Color(0xFF7DD3FC),
                ),
                label: const Text(
                  'Thử mở lại Camera',
                  style: TextStyle(color: Color(0xFF7DD3FC)),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        ColoredBox(
          color: Colors.black,
          child: Center(
            child: CameraPreview(_controller!),
          ),
        ),
        // Khung 4 góc căn bảng công nghệ hiện đại
        IgnorePointer(
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: CustomPaint(
              painter: _ScannerCornerPainter(),
            ),
          ),
        ),
      ],
    );
  }
}

class _RoundGlassIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  final bool active;

  const _RoundGlassIconButton({
    required this.icon,
    required this.onTap,
    this.active = false,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: active
          ? const Color.fromRGBO(250, 204, 21, 0.25)
          : const Color.fromRGBO(255, 255, 255, 0.14),
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Icon(
            icon,
            size: 20,
            color: active ? const Color(0xFFFDE047) : Colors.white,
          ),
        ),
      ),
    );
  }
}

class _BottomActionChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _BottomActionChip({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color.fromRGBO(255, 255, 255, 0.12),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: Colors.white, size: 17),
              const SizedBox(width: 6),
              Text(
                label,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ScannerCornerPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color.fromRGBO(125, 211, 252, 0.78)
      ..strokeWidth = 3.0
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    const len = 26.0;
    const r = 14.0;
    final w = size.width;
    final h = size.height;

    // Top-left
    canvas.drawPath(
      Path()
        ..moveTo(0, len)
        ..lineTo(0, r)
        ..quadraticBezierTo(0, 0, r, 0)
        ..lineTo(len, 0),
      paint,
    );
    // Top-right
    canvas.drawPath(
      Path()
        ..moveTo(w - len, 0)
        ..lineTo(w - r, 0)
        ..quadraticBezierTo(w, 0, w, r)
        ..lineTo(w, len),
      paint,
    );
    // Bottom-left
    canvas.drawPath(
      Path()
        ..moveTo(0, h - len)
        ..lineTo(0, h - r)
        ..quadraticBezierTo(0, h, r, h)
        ..lineTo(len, h),
      paint,
    );
    // Bottom-right
    canvas.drawPath(
      Path()
        ..moveTo(w - len, h)
        ..lineTo(w - r, h)
        ..quadraticBezierTo(w, h, w, h - r)
        ..lineTo(w, h - len),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
