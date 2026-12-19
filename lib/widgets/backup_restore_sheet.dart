import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../services/app_backup_service.dart';
import '../theme/app_theme.dart';
import '../widgets/liquid_glass.dart';
import '../widgets/modern_controls.dart';

/// Mở hộp thoại Sao lưu & Khôi phục dữ liệu toàn bộ ứng dụng (.zip).
Future<void> showBackupRestoreModal(
  BuildContext context, {
  required int techCount,
  required int noteCount,
  required int speedCount,
  int aiChatCount = 0,
  int calcCount = 0,
  required VoidCallback onRestored,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (context) => BackupRestoreSheet(
      techCount: techCount,
      noteCount: noteCount,
      speedCount: speedCount,
      aiChatCount: aiChatCount,
      calcCount: calcCount,
      onRestored: onRestored,
    ),
  );
}

class BackupRestoreSheet extends StatefulWidget {
  final int techCount;
  final int noteCount;
  final int speedCount;
  final int aiChatCount;
  final int calcCount;
  final VoidCallback onRestored;

  @visibleForTesting
  final Future<bool> Function(String fileName, Uint8List bytes)?
      onSaveBackupOverride;
  @visibleForTesting
  final Future<Uint8List?> Function()? onPickBackupOverride;
  @visibleForTesting
  final Future<Uint8List> Function()? onExportBytesOverride;

  const BackupRestoreSheet({
    super.key,
    required this.techCount,
    required this.noteCount,
    required this.speedCount,
    this.aiChatCount = 0,
    this.calcCount = 0,
    required this.onRestored,
    this.onSaveBackupOverride,
    this.onPickBackupOverride,
    this.onExportBytesOverride,
  });

  @override
  State<BackupRestoreSheet> createState() => _BackupRestoreSheetState();
}

class _BackupRestoreSheetState extends State<BackupRestoreSheet> {
  bool _busy = false;
  BackupPreview? _pendingPreview;
  bool _replaceExisting = false;

  Future<void> _exportBackup() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final bytes = widget.onExportBytesOverride != null
          ? await widget.onExportBytesOverride!()
          : await AppBackupService.instance.exportZipBytes();
      final now = DateTime.now();
      final stamp =
          '${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}';
      final fileName = 'YIDOAN_backup_$stamp.zip';

      bool saved = false;
      if (widget.onSaveBackupOverride != null) {
        saved = await widget.onSaveBackupOverride!(fileName, bytes);
      } else {
        final uri = await FilePicker.saveFile(
          dialogTitle: 'Lưu file sao lưu YIDOAN (.zip)',
          fileName: fileName,
          bytes: bytes,
        );
        saved = uri != null;
      }

      if (!mounted) return;
      if (saved) {
        Navigator.pop(context);
        _showToast(
          context,
          'Đã xuất bản sao lưu ($fileName). Hãy giữ ở Tệp / iCloud Drive để tránh mất khi cài lại app.',
        );
      }
    } catch (e) {
      if (!mounted) return;
      _showToast(context, 'Không thể sao lưu: $e', isError: true);
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _pickRestoreFile() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      Uint8List? bytes;
      if (widget.onPickBackupOverride != null) {
        bytes = await widget.onPickBackupOverride!();
      } else {
        final picked = await FilePicker.pickFile(
          dialogTitle: 'Chọn file sao lưu YIDOAN (.zip)',
          type: FileType.custom,
          allowedExtensions: const ['zip'],
        );
        if (picked != null) {
          bytes = await picked.readAsBytes();
        }
      }

      if (!mounted || bytes == null || bytes.isEmpty) return;

      final preview = await AppBackupService.instance.inspectZipBytesAsync(bytes);
      if (!mounted) return;
      setState(() {
        _pendingPreview = preview;
      });
    } catch (e) {
      if (!mounted) return;
      _showToast(context, '$e', isError: true);
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _confirmRestore() async {
    final preview = _pendingPreview;
    if (preview == null || _busy) return;
    setState(() => _busy = true);
    try {
      final res = await AppBackupService.instance.restoreFromPreview(
        preview,
        replaceExisting: _replaceExisting,
      );
      if (!mounted) return;
      widget.onRestored();
      Navigator.pop(context);
      _showToast(
        context,
        'Đã khôi phục: ${res.techCount} công nghệ, ${res.noteCount} ghi chú, ${res.speedCount} mã tốc độ, ${res.aiChatCount} chat AI.',
      );
    } catch (e) {
      if (!mounted) return;
      _showToast(context, 'Lỗi khôi phục: $e', isError: true);
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  void _showToast(BuildContext ctx, String msg, {bool isError = false}) {
    ScaffoldMessenger.of(ctx)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor:
              isError ? const Color(0xFFD14B4B) : const Color(0xFF2B6B68),
          content: Text(msg),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final preview = _pendingPreview;

    return LiquidGlassSheetFrame(
      borderRadius: 26,
      child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey.withAlpha(90),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      gradient: AppTheme.brandGradient,
                      borderRadius: BorderRadius.circular(13),
                      border: Border.all(
                        color: const Color.fromRGBO(255, 255, 255, 0.34),
                        width: 0.85,
                      ),
                    ),
                    child: const Icon(
                      Icons.cloud_sync_rounded,
                      color: Colors.white,
                      size: 21,
                    ),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Sao lưu & Khôi phục',
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          'Giữ an toàn công nghệ, ghi chú, tốc độ & lịch sử AI',
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(13),
                decoration: BoxDecoration(
                  color: isDark
                      ? const Color(0xFF222A3B)
                      : const Color(0xFFF5F7FB),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Dữ liệu hiện có trên máy',
                      style: theme.textTheme.labelMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        _MiniStatChip(
                          label: '${widget.techCount} công nghệ ảnh',
                        ),
                        _MiniStatChip(label: '${widget.noteCount} ghi chú'),
                        _MiniStatChip(
                          label: '${widget.speedCount} mã tốc độ',
                        ),
                        _MiniStatChip(
                          label: '${widget.aiChatCount} chat AI',
                        ),
                        _MiniStatChip(
                          label: '${widget.calcCount} phép tính',
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              if (preview == null) ...[
                GradientPillButton(
                  label: _busy ? 'Đang xử lý...' : 'Xuất bản sao lưu (.zip)',
                  icon: Icons.download_rounded,
                  gradient: AppTheme.brandGradient,
                  onPressed: _busy ? null : _exportBackup,
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: _busy ? null : _pickRestoreFile,
                  icon: const Icon(Icons.restore_page_rounded),
                  label: const Text('Khôi phục từ file sao lưu (.zip)'),
                ),
              ] else ...[
                Container(
                  padding: const EdgeInsets.all(13),
                  decoration: BoxDecoration(
                    color: isDark
                        ? const Color(0xFF1E2D36)
                        : const Color(0xFFEEF7F6),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: AppTheme.speedGradient.colors.first.withAlpha(80),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Tìm thấy trong file sao lưu:',
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '• ${preview.techCount} công nghệ (${preview.techImages.length} ảnh)\n'
                        '• ${preview.noteCount} ghi chú (${preview.noteImages.length} ảnh)\n'
                        '• ${preview.speedCount} dòng bảng tốc độ\n'
                        '• ${preview.aiChatCount} cuộc trò chuyện AI (${preview.aiChatImages.length} ảnh)\n'
                        '• ${preview.calcHistoryCount} lịch sử tính công thức',
                        style: theme.textTheme.bodyMedium,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                IosSegmentedSwitch<bool>(
                  selectedValue: _replaceExisting,
                  activeGradient: AppTheme.speedGradient,
                  onChanged: (val) => setState(() => _replaceExisting = val),
                  options: const [
                    IosSegmentOption(value: false, label: 'Gộp thêm vào máy'),
                    IosSegmentOption(value: true, label: 'Thay thế toàn bộ'),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: _busy
                            ? null
                            : () => setState(() => _pendingPreview = null),
                        child: const Text('Quay lại'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 2,
                      child: GradientPillButton(
                        label: _busy ? 'Đang khôi phục...' : 'Xác nhận khôi phục',
                        icon: Icons.check_circle_outline_rounded,
                        gradient: AppTheme.speedGradient,
                        onPressed: _busy ? null : _confirmRestore,
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
    );
  }
}

class _MiniStatChip extends StatelessWidget {
  final String label;

  const _MiniStatChip({required this.label});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF2B354B) : Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: isDark ? const Color(0xFF394662) : const Color(0xFFE0E6F0),
        ),
      ),
      child: Text(
        label,
        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
      ),
    );
  }
}
