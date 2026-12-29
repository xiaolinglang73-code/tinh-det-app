import 'package:material_ui/material_ui.dart';

import '../services/drive_sync.dart';
import '../theme/app_theme.dart';
import 'app_surface.dart';
import 'modern_controls.dart';
import 'vivid.dart';

/// File có ít dòng hơn bảng đang lưu thường là bản cũ: hỏi trước khi thay.
Future<bool> confirmFewerRows(BuildContext context, List<String> lines) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('File này ít dòng hơn'),
      scrollable: true,
      content: Text(
        '${lines.join('\n')}\n\nCó thể đây là bản Excel cũ. Thay bằng file này sẽ mất các dòng còn thiếu.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: const Text('Giữ bản đang có'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: const Text('Vẫn thay'),
        ),
      ],
    ),
  );
  return confirmed ?? false;
}

/// Mở bảng nối Google Drive, giữ màu của mục đang đứng.
Future<void> showDriveSyncSheet(BuildContext context, DriveSync sync) {
  final section = SectionStyle.of(context);
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (context) => Theme(
      data: Theme.of(context).copyWith(extensions: [section]),
      child: _DriveSyncSheet(sync),
    ),
  );
}

/// Nối file Excel trên Google Drive để dữ liệu tự cập nhật khi mở app.
class _DriveSyncSheet extends StatefulWidget {
  final DriveSync sync;

  const _DriveSyncSheet(this.sync);

  @override
  State<_DriveSyncSheet> createState() => _DriveSyncSheetState();
}

class _DriveSyncSheetState extends State<_DriveSyncSheet> {
  final TextEditingController _link = TextEditingController();
  DriveSyncConfig _config = const DriveSyncConfig();
  bool _isBusy = true;
  String? _message;
  bool _isError = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _link.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    var config = const DriveSyncConfig();
    try {
      config = await widget.sync.load();
    } catch (_) {
      // Chưa đọc được thì coi như chưa nối, người dùng dán lại link.
    }
    if (!mounted) return;
    setState(() {
      _config = config;
      _isBusy = false;
    });
  }

  Future<void> _sync({String? link}) async {
    if (_isBusy) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _isBusy = true;
      _message = null;
    });
    String message;
    var isError = false;
    try {
      final result = await widget.sync.sync(
        link: link,
        force: true,
        onShrinking: (lines) async =>
            mounted && await confirmFewerRows(context, lines),
      );
      message = switch (result.status) {
        DriveSyncStatus.updated =>
          'Đã cập nhật ${result.count} ${widget.sync.unit}.',
        DriveSyncStatus.declined => 'Đã giữ dữ liệu đang có.',
        DriveSyncStatus.unchanged => 'Đang cập nhật rồi, chờ một chút.',
        DriveSyncStatus.off => 'Chưa có link Google Drive.',
      };
    } on DriveSyncException catch (e) {
      message = e.message;
      isError = true;
    } catch (_) {
      message = 'Chưa cập nhật được. Dữ liệu cũ vẫn giữ nguyên.';
      isError = true;
    }
    if (!mounted) return;
    setState(() => _isBusy = false);
    await _load();
    if (!mounted) return;
    setState(() {
      _message = message;
      _isError = isError;
    });
  }

  Future<void> _turnOff() async {
    try {
      await widget.sync.turnOff();
    } catch (_) {
      return;
    }
    _link.clear();
    await _load();
    if (mounted) {
      setState(() {
        _isError = false;
        _message = 'Đã ngắt. Dữ liệu đang có vẫn giữ nguyên.';
      });
    }
  }

  String get _checkedLabel {
    final at = _config.checkedAt;
    if (at == null) return 'Chưa cập nhật lần nào';
    String two(int v) => v.toString().padLeft(2, '0');
    return 'Cập nhật lúc ${two(at.hour)}:${two(at.minute)} ngày ${two(at.day)}/${two(at.month)}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final gradient = SectionStyle.of(context).gradient;
    final message = _message;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: AppSheetFrame(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Tự cập nhật từ Google Drive',
                style: theme.textTheme.titleLarge,
              ),
              const SizedBox(height: 6),
              if (_config.isOn) ...[
                Text(_checkedLabel, style: theme.textTheme.bodyMedium),
                const SizedBox(height: 2),
                Text(
                  'App tự xem file trên Drive mỗi lần mở, và cứ 5 phút một lần khi đang mở.',
                  style: theme.textTheme.bodySmall,
                ),
              ] else ...[
                Text(
                  'Trên Drive, bấm Chia sẻ, chọn "Bất kỳ ai có đường liên kết", sao chép link của file Excel rồi dán vào đây. Ai có link này đều xem được file.',
                  style: theme.textTheme.bodyMedium,
                ),
                const SizedBox(height: 14),
                TextField(
                  key: const ValueKey('drive_link_field'),
                  controller: _link,
                  enabled: !_isBusy,
                  autocorrect: false,
                  enableSuggestions: false,
                  keyboardType: TextInputType.url,
                  decoration: const InputDecoration(
                    labelText: 'Link Google Drive',
                    prefixIcon: Icon(Icons.link_rounded),
                  ),
                  onSubmitted: (v) => _sync(link: v),
                ),
              ],
              if (message != null) ...[
                const SizedBox(height: 12),
                Text(
                  message,
                  key: const ValueKey('drive_message'),
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: (_isError ? AppTone.bad(isDark) : AppTone.ok(isDark))
                        .fg,
                  ),
                ),
              ],
              const SizedBox(height: 16),
              GradientPillButton(
                key: const ValueKey('drive_sync_button'),
                label: _isBusy
                    ? 'Đang xem file...'
                    : _config.isOn
                        ? 'Cập nhật ngay'
                        : 'Nối và cập nhật',
                icon: Icons.cloud_sync_rounded,
                gradient: gradient,
                onPressed: _isBusy
                    ? null
                    : () => _sync(link: _config.isOn ? null : _link.text),
              ),
              if (_config.isOn) ...[
                const SizedBox(height: 6),
                TextButton(
                  key: const ValueKey('drive_off_button'),
                  onPressed: _isBusy ? null : _turnOff,
                  child: const Text('Ngắt hoặc đổi link'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
