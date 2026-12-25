import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

/// Điều khiển bên ngoài cho [ZoomablePhotoView] (phóng to, thu nhỏ, xoay, đặt lại).
class ZoomablePhotoController {
  _ZoomablePhotoViewState? _state;

  void _attach(_ZoomablePhotoViewState state) {
    _state = state;
  }

  void _detach(_ZoomablePhotoViewState state) {
    if (_state == state) {
      _state = null;
    }
  }

  double get scale => _state?.currentScale ?? 1.0;

  void reset() => _state?.animateReset();

  void zoomBy(double factor) => _state?.zoomByFactor(factor);

  void toggleDefaultZoom() => _state?.toggleDefaultZoom();

  void rotateRight() => _state?.rotateRight();
}

/// Khung xem 1 ảnh cho phép:
/// - Chụm 2 ngón phóng to tới [maxScale] (mặc định 10×).
/// - Kéo tự do 1 ngón theo mọi hướng tới sát cả 4 góc ảnh.
/// - Chạm đúp đúng vào vị trí/góc muốn xem để phóng to ngay tại chỗ đó (nếu [enableDoubleTapZoom] = true).
/// - Cuộn con lăn chuột để phóng to/thu nhỏ đúng tại vị trí trỏ chuột trên máy tính.
class ZoomablePhotoView extends StatefulWidget {
  final File file;
  final ZoomablePhotoController? controller;
  final double maxScale;
  final double doubleTapScale;
  final double emptyIconSize;
  final bool enableDoubleTapZoom;
  final VoidCallback? onTap;
  final ValueChanged<double>? onScaleChanged;
  final ValueChanged<bool>? onZoomStateChanged;

  const ZoomablePhotoView({
    super.key,
    required this.file,
    this.controller,
    this.maxScale = 12.0,
    this.doubleTapScale = 3.0,
    this.emptyIconSize = 64,
    this.enableDoubleTapZoom = true,
    this.onTap,
    this.onScaleChanged,
    this.onZoomStateChanged,
  });

  @override
  State<ZoomablePhotoView> createState() => _ZoomablePhotoViewState();
}

class _ZoomablePhotoViewState extends State<ZoomablePhotoView>
    with SingleTickerProviderStateMixin {
  final TransformationController _transformController =
      TransformationController();
  late final AnimationController _animationController;
  Animation<Matrix4>? _matrixAnimation;

  Size _viewportSize = Size.zero;
  TapDownDetails? _doubleTapDetails;
  int _quarterTurns = 0;
  double _currentScale = 1.0;
  bool _isZoomed = false;

  static const double _zoomThreshold = 1.02;

  double get currentScale => _currentScale;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
    )..addListener(() {
        final anim = _matrixAnimation;
        if (anim == null) return;
        _transformController.value = anim.value;
        _syncScaleFromMatrix();
      });
    _transformController.addListener(_syncScaleFromMatrix);
    widget.controller?._attach(this);
  }

  @override
  void didUpdateWidget(covariant ZoomablePhotoView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller?._detach(this);
      widget.controller?._attach(this);
    }
    if (oldWidget.file.path != widget.file.path) {
      _resetImmediate();
    }
  }

  @override
  void dispose() {
    widget.controller?._detach(this);
    _transformController.removeListener(_syncScaleFromMatrix);
    _transformController.dispose();
    _animationController.dispose();
    super.dispose();
  }

  void _syncScaleFromMatrix() {
    final scale = _transformController.value.getMaxScaleOnAxis();
    final nextZoomed = scale > _zoomThreshold;
    final scaleChanged = (scale - _currentScale).abs() > 0.01;
    final zoomStateChanged = nextZoomed != _isZoomed;

    if (!scaleChanged && !zoomStateChanged) return;

    _currentScale = scale;
    _isZoomed = nextZoomed;

    if (zoomStateChanged) {
      if (mounted) {
        setState(() {});
      }
      widget.onZoomStateChanged?.call(nextZoomed);
    }
    if (scaleChanged) {
      widget.onScaleChanged?.call(scale);
    }
  }

  Matrix4 _clampedMatrix({
    required double scale,
    required double tx,
    required double ty,
  }) {
    final clampedScale = scale.clamp(1.0, widget.maxScale);
    if (clampedScale <= _zoomThreshold ||
        _viewportSize.width <= 0 ||
        _viewportSize.height <= 0) {
      return Matrix4.identity();
    }

    // Cho phép kéo cả 4 góc và mép ảnh vào tới tận chính giữa màn hình
    // (khớp với boundaryMargin = 0.5 * viewport).
    final halfW = _viewportSize.width * 0.5;
    final halfH = _viewportSize.height * 0.5;
    final minTx = halfW - _viewportSize.width * clampedScale;
    final maxTx = halfW;
    final minTy = halfH - _viewportSize.height * clampedScale;
    final maxTy = halfH;

    final clampedTx = tx.clamp(minTx, maxTx);
    final clampedTy = ty.clamp(minTy, maxTy);

    return Matrix4(
      clampedScale, 0, 0, 0,
      0, clampedScale, 0, 0,
      0, 0, 1, 0,
      clampedTx, clampedTy, 0, 1,
    );
  }

  Matrix4 _matrixFocusedOn({
    required double targetScale,
    required Offset focalPoint,
    Offset? anchorOnScreen,
  }) {
    final current = _transformController.value;
    final currentScale = current.getMaxScaleOnAxis();
    final currentTx = current.storage[12];
    final currentTy = current.storage[13];

    // Điểm ảnh gốc đang nằm dưới ngón tay / con trỏ chuột.
    final contentX = (focalPoint.dx - currentTx) / currentScale;
    final contentY = (focalPoint.dy - currentTy) / currentScale;

    final dest = anchorOnScreen ?? focalPoint;
    final nextTx = dest.dx - targetScale * contentX;
    final nextTy = dest.dy - targetScale * contentY;

    return _clampedMatrix(
      scale: targetScale,
      tx: nextTx,
      ty: nextTy,
    );
  }

  void _animateTo(Matrix4 target) {
    _animationController.stop();
    _matrixAnimation = Matrix4Tween(
      begin: _transformController.value,
      end: target,
    ).animate(
      CurvedAnimation(
        parent: _animationController,
        curve: Curves.easeOutCubic,
      ),
    );
    _animationController.forward(from: 0.0);
  }

  void _resetImmediate() {
    _animationController.stop();
    _transformController.value = Matrix4.identity();
    _currentScale = 1.0;
    if (_isZoomed) {
      _isZoomed = false;
      widget.onZoomStateChanged?.call(false);
    }
    widget.onScaleChanged?.call(1.0);
  }

  void animateReset() {
    _animateTo(Matrix4.identity());
  }

  void zoomByFactor(double factor) {
    if (_viewportSize.isEmpty) return;
    final center = Offset(_viewportSize.width / 2, _viewportSize.height / 2);
    final nextScale = (_currentScale * factor).clamp(1.0, widget.maxScale);
    if (nextScale <= _zoomThreshold) {
      animateReset();
      return;
    }
    _animateTo(_matrixFocusedOn(targetScale: nextScale, focalPoint: center));
  }

  void toggleDefaultZoom() {
    if (_isZoomed) {
      animateReset();
      return;
    }
    if (_viewportSize.isEmpty) return;
    final center = Offset(_viewportSize.width / 2, _viewportSize.height / 2);
    _animateTo(
      _matrixFocusedOn(
        targetScale: widget.doubleTapScale,
        focalPoint: center,
      ),
    );
  }

  void rotateRight() {
    setState(() {
      _quarterTurns = (_quarterTurns + 1) % 4;
    });
    _resetImmediate();
  }

  void _handleDoubleTap() {
    if (_isZoomed) {
      animateReset();
      return;
    }

    final center = Offset(_viewportSize.width / 2, _viewportSize.height / 2);
    final tapPos = _doubleTapDetails?.localPosition ?? center;
    // Phóng to điểm vừa chạm đúp và đưa thẳng điểm/góc đó vào giữa màn hình để xem rõ nhất.
    _animateTo(
      _matrixFocusedOn(
        targetScale: widget.doubleTapScale,
        focalPoint: tapPos,
        anchorOnScreen: center,
      ),
    );
  }

  void _handlePointerSignal(PointerSignalEvent event) {
    if (event is! PointerScrollEvent || _viewportSize.isEmpty) return;
    final scrollDelta = event.scrollDelta.dy;
    if (scrollDelta == 0) return;

    _animationController.stop();
    final factor = scrollDelta < 0 ? 1.2 : (1 / 1.2);
    final nextScale = (_currentScale * factor).clamp(1.0, widget.maxScale);
    final target = nextScale <= _zoomThreshold
        ? Matrix4.identity()
        : _matrixFocusedOn(
            targetScale: nextScale,
            focalPoint: event.localPosition,
          );
    _transformController.value = target;
    _syncScaleFromMatrix();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        _viewportSize = Size(constraints.maxWidth, constraints.maxHeight);
        final marginX = math.max(1.0, constraints.maxWidth * 0.5);
        final marginY = math.max(1.0, constraints.maxHeight * 0.5);

        Widget content = InteractiveViewer(
          transformationController: _transformController,
          minScale: 1.0,
          maxScale: widget.maxScale,
          panEnabled: _isZoomed,
          scaleEnabled: true,
          panAxis: PanAxis.free,
          boundaryMargin: EdgeInsets.symmetric(
            horizontal: marginX,
            vertical: marginY,
          ),
          clipBehavior: Clip.hardEdge,
          trackpadScrollCausesScale: true,
          onInteractionStart: (_) {
            _animationController.stop();
          },
          onInteractionEnd: (_) {
            // Đưa ảnh khít về chính giữa 1.0× nếu người dùng thu nhỏ sát ngưỡng 1×.
            final tx = _transformController.value.storage[12];
            final ty = _transformController.value.storage[13];
            if (_currentScale <= _zoomThreshold &&
                (_currentScale > 1.0 || tx.abs() > 0.5 || ty.abs() > 0.5)) {
              animateReset();
            }
          },
          child: SizedBox(
            width: constraints.maxWidth,
            height: constraints.maxHeight,
            child: RotatedBox(
              quarterTurns: _quarterTurns,
              child: Image.file(
                widget.file,
                fit: BoxFit.contain,
                alignment: Alignment.center,
                filterQuality: FilterQuality.medium,
                errorBuilder: (context, error, stackTrace) => Icon(
                  Icons.broken_image_outlined,
                  color: Colors.white54,
                  size: widget.emptyIconSize,
                ),
              ),
            ),
          ),
        );

        content = Listener(
          onPointerSignal: _handlePointerSignal,
          child: content,
        );

        if (widget.enableDoubleTapZoom || widget.onTap != null) {
          content = GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: widget.onTap,
            onDoubleTapDown: widget.enableDoubleTapZoom
                ? (details) => _doubleTapDetails = details
                : null,
            onDoubleTap: widget.enableDoubleTapZoom ? _handleDoubleTap : null,
            child: content,
          );
        }

        return content;
      },
    );
  }
}

/// Trình xem ảnh toàn màn hình dùng chung cho Công nghệ và Ghi chú:
/// - Tự khóa vuốt chuyển trang ([PageView]) ngay khi phóng to hoặc đặt 2 ngón tay,
///   giúp kéo xem mượt mọi góc trên, dưới, trái, phải.
/// - Thanh nút `-` | `1.0×` | `+` | `↻` nằm gọn phía dưới, không che mất bất kỳ góc ảnh nào.
class ZoomablePhotoGallery extends StatefulWidget {
  final String title;
  final List<File> files;
  final int initialIndex;
  final double emptyIconSize;

  const ZoomablePhotoGallery({
    super.key,
    required this.title,
    required this.files,
    required this.initialIndex,
    this.emptyIconSize = 64,
  });

  @override
  State<ZoomablePhotoGallery> createState() => _ZoomablePhotoGalleryState();
}

class _ZoomablePhotoGalleryState extends State<ZoomablePhotoGallery> {
  late PageController _pageController;
  late int _currentIndex;
  late final List<ZoomablePhotoController> _zoomControllers;

  final Set<int> _activePointers = {};
  double _currentScale = 1.0;
  bool _isZoomed = false;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex.clamp(
      0,
      widget.files.isEmpty ? 0 : widget.files.length - 1,
    );
    _pageController = PageController(initialPage: _currentIndex);
    _zoomControllers = List.generate(
      widget.files.length,
      (_) => ZoomablePhotoController(),
    );
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  ZoomablePhotoController? get _activeZoomController {
    if (_zoomControllers.isEmpty ||
        _currentIndex < 0 ||
        _currentIndex >= _zoomControllers.length) {
      return null;
    }
    return _zoomControllers[_currentIndex];
  }

  bool get _lockPageScroll =>
      widget.files.length <= 1 || _isZoomed || _activePointers.length >= 2;

  void _onPointerDown(PointerDownEvent event) {
    final wasLocked = _lockPageScroll;
    _activePointers.add(event.pointer);
    if (!wasLocked && _lockPageScroll && mounted) {
      setState(() {});
    }
  }

  void _onPointerUpOrCancel(int pointerId) {
    final wasLocked = _lockPageScroll;
    _activePointers.remove(pointerId);
    if (wasLocked && !_lockPageScroll && mounted) {
      setState(() {});
    }
  }

  void _handleZoomStateChanged(int index, bool zoomed) {
    if (index != _currentIndex || !mounted) return;
    if (_isZoomed == zoomed) return;
    setState(() {
      _isZoomed = zoomed;
    });
  }

  void _handleScaleChanged(int index, double scale) {
    if (index != _currentIndex || !mounted) return;
    if ((_currentScale - scale).abs() < 0.05) return;
    setState(() {
      _currentScale = scale;
    });
  }

  @override
  Widget build(BuildContext context) {
    final canZoomOut = _currentScale > 1.02;
    final canZoomIn = _currentScale < 11.9;
    final scaleText = '${_currentScale.toStringAsFixed(1)}×';

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        title: Text(
          widget.files.length > 1
              ? '${widget.title} (${_currentIndex + 1}/${widget.files.length})'
              : widget.title,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
        ),
        actions: [
          if (_isZoomed)
            TextButton.icon(
              onPressed: () => _activeZoomController?.reset(),
              style: TextButton.styleFrom(
                foregroundColor: const Color(0xFF7DD3FC),
              ),
              icon: const Icon(Icons.fit_screen_rounded, size: 18),
              label: const Text('Thu gọn'),
            ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: Listener(
              onPointerDown: _onPointerDown,
              onPointerUp: (e) => _onPointerUpOrCancel(e.pointer),
              onPointerCancel: (e) => _onPointerUpOrCancel(e.pointer),
              child: PageView.builder(
                controller: _pageController,
                physics: _lockPageScroll
                    ? const NeverScrollableScrollPhysics()
                    : const BouncingScrollPhysics(),
                itemCount: widget.files.length,
                onPageChanged: (index) {
                  final prev = _currentIndex;
                  setState(() {
                    _currentIndex = index;
                    _currentScale = _activeZoomController?.scale ?? 1.0;
                    _isZoomed = _currentScale > 1.02;
                  });
                  if (prev != index &&
                      prev >= 0 &&
                      prev < _zoomControllers.length) {
                    _zoomControllers[prev].reset();
                  }
                },
                itemBuilder: (context, index) {
                  return ZoomablePhotoView(
                    file: widget.files[index],
                    controller: _zoomControllers[index],
                    maxScale: 12.0,
                    doubleTapScale: 3.0,
                    emptyIconSize: widget.emptyIconSize,
                    onZoomStateChanged: (zoomed) =>
                        _handleZoomStateChanged(index, zoomed),
                    onScaleChanged: (scale) =>
                        _handleScaleChanged(index, scale),
                  );
                },
              ),
            ),
          ),

          // Thanh công cụ phóng to/xoay nằm ngoài vùng ảnh để không che mất góc nào.
          SafeArea(
            top: false,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
              decoration: const BoxDecoration(
                color: Color(0xFF0A0F1D),
                border: Border(
                  top: BorderSide(
                    color: Color.fromRGBO(255, 255, 255, 0.10),
                    width: 0.7,
                  ),
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    _isZoomed
                        ? 'Kéo tự do 1 ngón để soi mọi góc • Chạm đúp để về 1×'
                        : 'Chụm 2 ngón hoặc chạm đúp vào góc cần xem rõ',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Color(0xFF8A90AB),
                      fontSize: 11.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _GalleryControlButton(
                        icon: Icons.remove_rounded,
                        tooltip: 'Thu nhỏ',
                        enabled: canZoomOut,
                        onTap: () => _activeZoomController?.zoomBy(1 / 1.5),
                      ),
                      const SizedBox(width: 10),
                      GestureDetector(
                        onTap: () => _activeZoomController?.toggleDefaultZoom(),
                        child: Container(
                          constraints: const BoxConstraints(minWidth: 74),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: _isZoomed
                                ? const Color.fromRGBO(14, 165, 233, 0.24)
                                : const Color.fromRGBO(255, 255, 255, 0.10),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: _isZoomed
                                  ? const Color(0xFF4C67F5)
                                  : const Color.fromRGBO(255, 255, 255, 0.14),
                            ),
                          ),
                          child: Text(
                            scaleText,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: _isZoomed
                                  ? const Color(0xFF7DD3FC)
                                  : Colors.white,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      _GalleryControlButton(
                        icon: Icons.add_rounded,
                        tooltip: 'Phóng to',
                        enabled: canZoomIn,
                        onTap: () => _activeZoomController?.zoomBy(1.5),
                      ),
                      const SizedBox(width: 18),
                      _GalleryControlButton(
                        icon: Icons.rotate_right_rounded,
                        tooltip: 'Xoay ảnh 90°',
                        enabled: true,
                        onTap: () => _activeZoomController?.rotateRight(),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _GalleryControlButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final bool enabled;
  final VoidCallback onTap;

  const _GalleryControlButton({
    required this.icon,
    required this.tooltip,
    required this.enabled,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: enabled
            ? const Color.fromRGBO(255, 255, 255, 0.14)
            : const Color.fromRGBO(255, 255, 255, 0.05),
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: enabled ? onTap : null,
          child: Padding(
            padding: const EdgeInsets.all(9),
            child: Icon(
              icon,
              size: 20,
              color: enabled ? Colors.white : Colors.white30,
            ),
          ),
        ),
      ),
    );
  }
}
