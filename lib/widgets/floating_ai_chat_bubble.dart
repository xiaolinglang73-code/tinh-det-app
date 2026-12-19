import 'dart:ui';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import 'liquid_glass.dart';

/// Nút Trợ lý AI nổi chuẩn Apple Liquid Glass (vòng thấu kính ngoài + lõi phát sáng iOS).
class FloatingAiChatBubbleLayer extends StatefulWidget {
  final Size bounds;
  final double topInset;
  final double bottomInset;
  final int chatCount;
  final VoidCallback onTap;

  const FloatingAiChatBubbleLayer({
    super.key,
    required this.bounds,
    required this.topInset,
    required this.bottomInset,
    required this.chatCount,
    required this.onTap,
  });

  @override
  State<FloatingAiChatBubbleLayer> createState() =>
      _FloatingAiChatBubbleLayerState();
}

class _FloatingAiChatBubbleLayerState extends State<FloatingAiChatBubbleLayer> {
  static const double _bubbleSize = 56;
  static const double _edgeMargin = 14;
  static const double _dockClearance = 90;

  Offset? _offset;
  bool _isDragging = false;

  double get _minLeft => _edgeMargin;
  double get _maxLeft =>
      (widget.bounds.width - _bubbleSize - _edgeMargin).clamp(_minLeft, 9999);
  double get _minTop => widget.topInset + 12;
  double get _maxTop =>
      (widget.bounds.height -
              widget.bottomInset -
              _dockClearance -
              _bubbleSize)
          .clamp(_minTop, 9999);

  Offset _defaultOffset() => Offset(_maxLeft, _maxTop);

  Offset _clampOffset(Offset raw) {
    return Offset(
      raw.dx.clamp(_minLeft, _maxLeft),
      raw.dy.clamp(_minTop, _maxTop),
    );
  }

  @override
  void didUpdateWidget(covariant FloatingAiChatBubbleLayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_offset != null && oldWidget.bounds != widget.bounds) {
      final wasOnRight =
          _offset!.dx > (oldWidget.bounds.width - _bubbleSize) / 2;
      _offset = _clampOffset(
        Offset(wasOnRight ? _maxLeft : _minLeft, _offset!.dy),
      );
    }
  }

  void _handlePanStart(DragStartDetails _) {
    setState(() {
      _isDragging = true;
      _offset ??= _defaultOffset();
    });
  }

  void _handlePanUpdate(DragUpdateDetails details) {
    setState(() {
      final current = _offset ?? _defaultOffset();
      _offset = _clampOffset(current + details.delta);
    });
  }

  void _handlePanEnd(DragEndDetails _) {
    final current = _clampOffset(_offset ?? _defaultOffset());
    final midX = (widget.bounds.width - _bubbleSize) / 2;
    final snappedX = current.dx >= midX ? _maxLeft : _minLeft;
    setState(() {
      _isDragging = false;
      _offset = Offset(snappedX, current.dy);
    });
  }

  @override
  Widget build(BuildContext context) {
    if (widget.bounds.width <= 0 || widget.bounds.height <= 0) {
      return const SizedBox.shrink();
    }

    final current = _clampOffset(_offset ?? _defaultOffset());
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final aiGrad = AppTheme.aiGradient;
    final accent = aiGrad.colors.first;

    return AnimatedPositioned(
      duration: _isDragging
          ? Duration.zero
          : const Duration(milliseconds: 240),
      curve: Curves.easeOutCubic,
      left: current.dx,
      top: current.dy,
      child: GestureDetector(
        key: const ValueKey('floating_ai_chat_bubble'),
        behavior: HitTestBehavior.opaque,
        onTap: () {
          HapticFeedback.lightImpact();
          widget.onTap();
        },
        onPanStart: _handlePanStart,
        onPanUpdate: _handlePanUpdate,
        onPanEnd: _handlePanEnd,
        child: Tooltip(
          message: 'Trợ lý AI (kéo để di chuyển)',
          child: SizedBox(
            width: _bubbleSize,
            height: _bubbleSize,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                AnimatedScale(
                  scale: _isDragging ? 1.08 : 1.0,
                  duration: const Duration(milliseconds: 140),
                  curve: Curves.easeOutBack,
                  child: Container(
                    width: _bubbleSize,
                    height: _bubbleSize,
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: accent.withValues(alpha: isDark ? 0.44 : 0.30),
                          blurRadius: 18,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: ClipOval(
                      child: BackdropFilter(
                        filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
                        child: CustomPaint(
                          foregroundPainter: LiquidGlassRimPainter(
                            borderRadius: _bubbleSize / 2,
                            isDark: isDark,
                            tintColor: accent,
                            strokeWidth: 1.1,
                          ),
                          child: Container(
                            padding: const EdgeInsets.all(3),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: isDark
                                  ? const Color.fromRGBO(255, 255, 255, 0.14)
                                  : const Color.fromRGBO(255, 255, 255, 0.65),
                            ),
                            child: Container(
                              decoration: BoxDecoration(
                                gradient: aiGrad,
                                shape: BoxShape.circle,
                              ),
                              child: const Stack(
                                alignment: Alignment.center,
                                children: [
                                  Positioned(
                                    top: 2,
                                    left: 8,
                                    right: 8,
                                    height: 14,
                                    child: DecoratedBox(
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.vertical(
                                          top: Radius.circular(24),
                                        ),
                                        gradient: LinearGradient(
                                          colors: [
                                            Color.fromRGBO(255, 255, 255, 0.36),
                                            Color.fromRGBO(255, 255, 255, 0.0),
                                          ],
                                          begin: Alignment.topCenter,
                                          end: Alignment.bottomCenter,
                                        ),
                                      ),
                                    ),
                                  ),
                                  Icon(
                                    Icons.auto_awesome_rounded,
                                    color: Colors.white,
                                    size: 23,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                if (widget.chatCount > 0)
                  Positioned(
                    right: -2,
                    top: -2,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFF2D55),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: isDark
                              ? AppTheme.spec.darkScaffoldBg
                              : Colors.white,
                          width: 1.5,
                        ),
                      ),
                      child: Text(
                        '${widget.chatCount}',
                        style: const TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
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
