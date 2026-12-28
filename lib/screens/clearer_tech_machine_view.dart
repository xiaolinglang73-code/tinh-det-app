part of 'clearer_tech_screen.dart';

/// Toàn bộ trang tổng quan trong một màn hình ngang, khung nào nằm đúng chỗ
/// khung đó trên máy. Điện thoại đang dọc thì nội dung tự xoay ngang.
class _MachineViewScreen extends StatefulWidget {
  final ClearerTech tech;
  final MachinePanels panels;

  const _MachineViewScreen({
    required this.tech,
    required this.panels,
  });

  @override
  State<_MachineViewScreen> createState() => _MachineViewScreenState();
}

class _MachineViewScreenState extends State<_MachineViewScreen> {
  int _layout = 0;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final size = MediaQuery.sizeOf(context);
    final padding = MediaQuery.paddingOf(context);
    final isPortrait = size.height > size.width;
    // Xoay phải một góc: cạnh trên của máy (tai thỏ) thành cạnh trái nội dung.
    final insets = isPortrait
        ? EdgeInsets.fromLTRB(
            padding.top,
            padding.right,
            padding.bottom,
            padding.left,
          )
        : padding;

    // Trang này không có thanh màu ở trên nên chữ giờ / pin phải theo nền.
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: isDark ? AppTheme.night : AppTheme.paper,
        body: RotatedBox(
          quarterTurns: isPortrait ? 1 : 0,
          child: MediaQuery.withNoTextScaling(
            child: Padding(
              padding: insets + const EdgeInsets.fromLTRB(10, 6, 10, 6),
              child: Column(
                children: [
                  _buildBar(isDark),
                  const SizedBox(height: 6),
                  Expanded(child: SingleChildScrollView(child: _buildPanels())),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBar(bool isDark) {
    final theme = Theme.of(context);
    final layouts = widget.panels.layouts;
    final tech = widget.tech;
    return Row(
      children: [
        IconButton(
          tooltip: 'Đóng',
          onPressed: () => Navigator.of(context).pop(),
          icon: const Icon(Icons.close_rounded),
        ),
        Expanded(
          child: Text.rich(
            TextSpan(
              text: tech.code,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
              children: [
                TextSpan(
                  text: [
                    '',
                    if (tech.speed.isNotEmpty)
                      'tốc độ ${tech.speed.split('\n').first}',
                    if (tech.tension.isNotEmpty)
                      'sức căng ${tech.tension.split('\n').first}',
                  ].join('   '),
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        if (layouts.length > 1)
          SizedBox(
            width: 210,
            child: IosSegmentedSwitch<int>(
              selectedValue: _layout,
              onChanged: (v) => setState(() => _layout = v),
              options: [
                for (final (i, l) in layouts.indexed)
                  IosSegmentOption(value: i, label: l.name),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildPanels() {
    const gap = 6.0;
    final layout = widget.panels.layouts[_layout];
    Widget card(MachinePanel panel) =>
        _MachinePanelCard(panel: panel, isDense: true);

    return Column(
      children: [
        for (final (r, columns) in layout.rows.indexed) ...[
          if (r > 0) const SizedBox(height: gap),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (i, stack) in columns.indexed) ...[
                  if (i > 0) const SizedBox(width: gap),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final (k, panel) in stack.indexed) ...[
                          if (k > 0) const SizedBox(height: gap),
                          if (k == stack.length - 1)
                            Expanded(child: card(panel))
                          else
                            card(panel),
                        ],
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
        if (widget.tech.allNotes.isNotEmpty) ...[
          const SizedBox(height: gap),
          _ExcelNotes(notes: widget.tech.allNotes),
        ],
      ],
    );
  }
}
