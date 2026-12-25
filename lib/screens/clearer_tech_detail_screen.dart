part of 'clearer_tech_screen.dart';

class _ClearerTechDetailScreen extends StatefulWidget {
  final ClearerSheet sheet;
  final ClearerTech initial;

  const _ClearerTechDetailScreen({required this.sheet, required this.initial});

  @override
  State<_ClearerTechDetailScreen> createState() =>
      _ClearerTechDetailScreenState();
}

class _ClearerTechDetailScreenState extends State<_ClearerTechDetailScreen> {
  late ClearerTech _current = widget.initial;

  /// Mọi dòng cùng mã trong tab này, mới nhất đứng đầu.
  late final List<ClearerTech> _versions =
      widget.sheet.versionsOf(widget.initial);

  /// Dấu khớp / lệch của từng dòng Excel, mất khi đóng màn hình.
  final Map<int, Map<(String, String), bool>> _marksByRow = {};

  Map<(String, String), bool> get _marks => _marksByRow[_current.row] ??= {};

  /// Chưa so -> khớp -> lệch -> chưa so.
  void _cycleMark((String, String) key) {
    HapticFeedback.selectionClick();
    setState(() {
      switch (_marks[key]) {
        case null:
          _marks[key] = true;
        case true:
          _marks[key] = false;
        case false:
          _marks.remove(key);
      }
    });
  }

  String _versionLabel(ClearerTech tech) => [
        'Tháng ${widget.sheet.monthOf(tech)}',
        if (tech.dateNote != null) tech.dateNote!,
        'dòng ${tech.row}',
      ].join(', ');

  void _copy() {
    final tech = _current;
    final text = [
      '${tech.code} (${widget.sheet.shortName})',
      if (tech.speed.isNotEmpty) 'Tốc độ: ${tech.speed}',
      if (tech.tension.isNotEmpty) 'Sức căng: ${tech.tension}',
      for (final p in MachinePanels.of(widget.sheet, tech).all)
        if (p.rows.any((r) => !r.isUnset))
          '${p.title}: ${[
            for (final r in p.rows)
              if (!r.isUnset) '${r.label} ${r.text}',
          ].join('; ')}',
      if (tech.remark.isNotEmpty) 'Ghi chú: ${tech.remark}',
      ...tech.cellNotes,
    ].join('\n');
    HapticFeedback.selectionClick();
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          behavior: SnackBarBehavior.floating,
          content: Text('Đã sao chép toàn bộ thông số.'),
        ),
      );
  }

  Future<void> _pickVersion() async {
    final picked = await showModalBottomSheet<(ClearerTech?,)>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        final theme = Theme.of(context);
        return ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.8,
          ),
          child: AppSheetFrame(
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.symmetric(vertical: 16),
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 6),
                  child: Text(
                    'Các bản của mã này',
                    style: theme.textTheme.titleLarge,
                  ),
                ),
                for (final (i, v) in _versions.indexed)
                  ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 20),
                    title: Text(
                      '${_versionLabel(v)}${i == 0 ? ' (mới nhất)' : ''}',
                      style: theme.textTheme.titleSmall,
                    ),
                    subtitle: Text(
                      'Tốc độ ${v.speed.split('\n').first}, sức căng ${v.tension.split('\n').first}',
                      style: theme.textTheme.bodySmall,
                    ),
                    trailing: identical(v, _current)
                        ? Icon(
                            Icons.check_rounded,
                            color: SectionStyle.of(context).tint,
                          )
                        : null,
                    onTap: () => Navigator.pop(context, (v,)),
                  ),
              ],
            ),
          ),
        );
      },
    );
    final tech = picked?.$1;
    if (tech != null && mounted) setState(() => _current = tech);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final tech = _current;
    final panels = MachinePanels.of(widget.sheet, tech);
    final notes = [
      if (tech.remark.isNotEmpty) tech.remark,
      ...tech.cellNotes,
    ];
    final meta = [
      if (tech.cotton.isNotEmpty) 'Phối bông ${tech.cotton}',
      if (tech.spin.isNotEmpty) tech.spin,
      if (tech.customer.isNotEmpty) tech.customer.replaceAll('\n', ' '),
    ].join(', ');

    Widget panelColumns(List<MachinePanel> list) => _PanelColumns(
          panels: list,
          marks: _marks,
          onTapRow: _cycleMark,
        );

    return AdaptivePhoneFrame(
      child: AmbientBackdrop(
        child: Scaffold(
          backgroundColor: Colors.transparent,
          appBar: vividAppBar(
            context,
            automaticallyImplyLeading: true,
            titleSpacing: 0,
            title: Text(
              widget.sheet.shortName,
              style: theme.textTheme.titleLarge?.copyWith(color: Colors.white),
            ),
            actions: [
              IconButton(
                tooltip: 'Sao chép thông số',
                onPressed: _copy,
                icon: const Icon(Icons.copy_rounded, size: 21),
              ),
              const SizedBox(width: 8),
            ],
          ),
          bottomNavigationBar: _CompareBar(
            total: panels.rows.values.where((r) => !r.isInfo).length,
            marks: _marks,
            onReset: () => setState(_marks.clear),
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
            children: [
              SelectableText(
                tech.code,
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              if (meta.isNotEmpty) Text(meta, style: theme.textTheme.bodySmall),
              const SizedBox(height: 10),
              _KeyFigures(tech: tech),
              const SizedBox(height: 8),
              _VersionLine(
                label: _versionLabel(tech),
                isLatest: identical(tech, _versions.first),
                count: _versions.length,
                onTap: _versions.length > 1 ? _pickVersion : null,
              ),
              if (notes.isNotEmpty) ...[
                const SizedBox(height: 8),
                SelectableText(
                  notes.join('\n'),
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: AppTone.warn(isDark).fg,
                  ),
                ),
              ],
              if (panels.overview.isNotEmpty) ...[
                const SizedBox(height: 14),
                panelColumns(panels.overview),
              ],
              if (panels.others.isNotEmpty) ...[
                const SizedBox(height: 14),
                if (panels.overview.isNotEmpty) ...[
                  Text(
                    'Không có ở Page 1 trên máy',
                    style: theme.textTheme.titleSmall,
                  ),
                  const SizedBox(height: 8),
                ],
                panelColumns(panels.others),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Ba số cần nhất, chung một khung, ngăn bằng vạch mảnh.
class _KeyFigures extends StatelessWidget {
  final ClearerTech tech;

  const _KeyFigures({required this.tech});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    Widget figure(String label, String value) {
      final lines = value.split('\n');
      return Expanded(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 9, 8, 9),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: theme.textTheme.bodySmall),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  value.isEmpty ? '—' : lines.first,
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              if (lines.length > 1)
                Text(
                  lines.skip(1).join('\n'),
                  style: theme.textTheme.bodySmall,
                ),
            ],
          ),
        ),
      );
    }

    final divider = VerticalDivider(width: 1, color: AppTheme.lineOf(isDark));
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppTheme.fillOf(isDark),
        borderRadius: BorderRadius.circular(AppTheme.radiusCard),
        border: AppTheme.hairline(isDark),
      ),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            figure('Tốc độ', tech.speed),
            divider,
            figure('Sức căng', tech.tension),
            divider,
            figure('Chỉ số', tech.count),
          ],
        ),
      ),
    );
  }
}

/// Cho biết đang xem bản nào; bấm để đổi sang bản khác của cùng mã.
class _VersionLine extends StatelessWidget {
  final String label;
  final bool isLatest;
  final int count;
  final VoidCallback? onTap;

  const _VersionLine({
    required this.label,
    required this.isLatest,
    required this.count,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final tone = isLatest ? AppTone.ok(isDark) : AppTone.warn(isDark);
    return InkWell(
      key: const ValueKey('tech_version_line'),
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
              decoration: BoxDecoration(
                color: tone.bg,
                borderRadius: BorderRadius.circular(9),
              ),
              child: Text(
                isLatest ? 'Mới nhất' : 'Bản cũ',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: tone.fg,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(label, style: theme.textTheme.bodyMedium),
            ),
            if (onTap != null) ...[
              Text(
                '$count bản',
                style: theme.textTheme.titleSmall?.copyWith(
                  color: SectionStyle.of(context).tint,
                ),
              ),
              Icon(
                Icons.keyboard_arrow_down_rounded,
                color: SectionStyle.of(context).tint,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
