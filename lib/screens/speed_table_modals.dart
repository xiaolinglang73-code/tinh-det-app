part of 'speed_table_screen.dart';

class _ImportDecision {
  final Set<String> selectedSheetNames;
  final bool replaceExisting;

  const _ImportDecision({
    required this.selectedSheetNames,
    required this.replaceExisting,
  });
}

class _ImportSheetPickerModal extends StatefulWidget {
  final String fileName;
  final List<ExcelSheetPreview> previews;
  final bool hasExistingData;

  /// Số dòng tự thêm hoặc sửa tay, sẽ mất nếu thay cả bảng.
  final int manualCount;

  const _ImportSheetPickerModal({
    required this.fileName,
    required this.previews,
    required this.hasExistingData,
    required this.manualCount,
  });

  @override
  State<_ImportSheetPickerModal> createState() =>
      _ImportSheetPickerModalState();
}

class _ImportSheetPickerModalState extends State<_ImportSheetPickerModal> {
  late Set<String> _selectedSheets;
  late bool _replaceExisting = widget.manualCount == 0;

  @override
  void initState() {
    super.initState();
    final primarySheets = widget.previews
        .where((s) => !s.isLegacyHint)
        .map((s) => s.name)
        .toSet();
    if (primarySheets.isNotEmpty) {
      _selectedSheets = primarySheets;
    } else {
      _selectedSheets = widget.previews.map((s) => s.name).toSet();
    }
  }

  int get _selectedEstimatedRows => widget.previews
      .where((s) => _selectedSheets.contains(s.name))
      .fold<int>(0, (sum, s) => sum + s.estimatedRows);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return AppSheetFrame(
      borderRadius: 26,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.82,
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 20),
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
              Text(
                'Chọn bảng cần cập nhật',
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'File: ${widget.fileName}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall,
              ),
              if (widget.hasExistingData) ...[
                const SizedBox(height: 12),
                IosSegmentedSwitch<bool>(
                  selectedValue: _replaceExisting,
                  activeGradient: SectionStyle.of(context).gradient,
                  onChanged: (val) => setState(() => _replaceExisting = val),
                  options: const [
                    IosSegmentOption(value: true, label: 'Thay thế bảng cũ'),
                    IosSegmentOption(value: false, label: 'Gộp thêm vào'),
                  ],
                ),
                if (_replaceExisting && widget.manualCount > 0) ...[
                  const SizedBox(height: 8),
                  Text(
                    '${widget.manualCount} dòng bạn tự thêm hoặc sửa tay sẽ bị xóa. Chọn "Gộp thêm vào" để giữ lại.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: AppTone.bad(isDark).fg,
                    ),
                  ),
                ],
              ],
              const SizedBox(height: 12),
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: widget.previews.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final sheet = widget.previews[index];
                    final checked = _selectedSheets.contains(sheet.name);
                    final badgeLabel = sheet.isHiddenInExcel
                        ? 'Ẩn trong Excel'
                        : (sheet.isLegacyHint ? 'Cũ / phụ' : '');
                    return Material(
                      color: AppTheme.fillOf(isDark),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                        side: BorderSide(
                          color: AppTheme.lineOf(isDark),
                        ),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: CheckboxListTile(
                        value: checked,
                        onChanged: (val) {
                          setState(() {
                            if (val == true) {
                              _selectedSheets.add(sheet.name);
                            } else {
                              _selectedSheets.remove(sheet.name);
                            }
                          });
                        },
                        activeColor: SectionStyle.of(context).fill,
                        title: Row(
                          children: [
                            Flexible(
                              child: Text(
                                sheet.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            if (badgeLabel.isNotEmpty) ...[
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: AppTone.warn(isDark).bg,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  badgeLabel,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                    color: AppTone.warn(isDark).fg,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        subtitle: Text(
                          sheet.isHiddenInExcel
                              ? '~${sheet.estimatedRows} dòng (bỏ chọn mặc định để nhập nhanh)'
                              : '~${sheet.estimatedRows} dòng dữ liệu',
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Hủy'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: GradientPillButton(
                      label:
                          'Nhập (${_selectedSheets.length} bảng • ~$_selectedEstimatedRows dòng)',
                      icon: Icons.check_circle_outline_rounded,
                      gradient: SectionStyle.of(context).gradient,
                      onPressed: _selectedSheets.isEmpty
                          ? null
                          : () {
                              Navigator.pop(
                                context,
                                _ImportDecision(
                                  selectedSheetNames: _selectedSheets,
                                  replaceExisting: _replaceExisting,
                                ),
                              );
                            },
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SpeedDetailBottomSheet extends StatelessWidget {
  final SpeedEntry entry;
  final List<SpeedEntry> historyEntries;
  final VoidCallback? onFilterMachine;
  final VoidCallback onCopyCode;
  final VoidCallback onCopySummary;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _SpeedDetailBottomSheet({
    required this.entry,
    this.historyEntries = const [],
    this.onFilterMachine,
    required this.onCopyCode,
    required this.onCopySummary,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final fields = <({String label, String value})>[
      if (entry.speed.isNotEmpty) (label: 'Tốc độ', value: entry.speed),
      if (entry.machine.isNotEmpty)
        (label: 'Máy', value: entry.formattedMachine),
      if (entry.group.isNotEmpty) (label: 'Nhóm', value: entry.group),
      if (entry.fiberType.isNotEmpty)
        (label: 'Loại sợi (JC/C)', value: entry.fiberType),
      if (entry.yarnCount.isNotEmpty) (label: 'Chỉ số', value: entry.yarnCount),
      if (entry.tension.isNotEmpty) (label: 'Sức căng', value: entry.tension),
      if (entry.acceleration.isNotEmpty)
        (label: 'Tăng tốc', value: entry.acceleration),
      if (entry.minSpeed.isNotEmpty)
        (label: 'Tốc độ thấp nhất', value: entry.minSpeed),
      if (entry.dateLabel.isNotEmpty)
        (label: 'Ngày / Tháng', value: entry.dateLabel),
      if (entry.sheetName.isNotEmpty)
        (label: 'Nguồn bảng', value: entry.sheetName),
      if (entry.note.isNotEmpty) (label: 'Ghi chú', value: entry.note),
    ];

    return AppSheetFrame(
      borderRadius: 26,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.85,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 22),
          child: Column(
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
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'CHI TIẾT MÃ HÀNG',
                          style: theme.textTheme.labelSmall?.copyWith(
                            letterSpacing: 0.7,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        SelectableText(
                          entry.productCode.isNotEmpty
                              ? entry.productCode
                              : '(Chưa có mã)',
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (entry.speed.isNotEmpty)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        gradient: SectionStyle.of(context).gradient,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Column(
                        children: [
                          Text(
                            entry.speed,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 20,
                              fontWeight: FontWeight.w700,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                          const Text(
                            'Tốc độ',
                            style: TextStyle(
                              color: Colors.white70,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              LayoutBuilder(
                builder: (context, box) => Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: fields
                      .map(
                        (f) => Container(
                          width: (box.maxWidth - 8) / 2,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 9,
                          ),
                          decoration: BoxDecoration(
                            color: AppTheme.fillOf(isDark),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                f.label,
                                style: theme.textTheme.labelSmall,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                f.value,
                                style: theme.textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                      .toList(),
                ),
              ),
              const SizedBox(height: 18),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (onFilterMachine != null)
                    FilledButton.tonalIcon(
                      onPressed: onFilterMachine,
                      icon: const Icon(
                        Icons.precision_manufacturing_outlined,
                        size: 17,
                      ),
                      label: Text('Lọc ${entry.formattedMachine}'),
                    ),
                  if (entry.productCode.isNotEmpty)
                    OutlinedButton.icon(
                      onPressed: onCopyCode,
                      icon: const Icon(Icons.copy_rounded, size: 17),
                      label: const Text('Copy mã hàng'),
                    ),
                  OutlinedButton.icon(
                    onPressed: onCopySummary,
                    icon: const Icon(Icons.content_paste_rounded, size: 17),
                    label: const Text('Copy thông số'),
                  ),
                  OutlinedButton.icon(
                    onPressed: onEdit,
                    icon: const Icon(Icons.edit_outlined, size: 17),
                    label: const Text('Sửa'),
                  ),
                  TextButton.icon(
                    onPressed: onDelete,
                    icon: Icon(
                      Icons.delete_outline_rounded,
                      size: 17,
                      color: AppTone.bad(isDark).fg,
                    ),
                    label: Text(
                      'Xóa',
                      style: TextStyle(color: AppTone.bad(isDark).fg),
                    ),
                  ),
                ],
              ),
              if (historyEntries.isNotEmpty) ...[
                const SizedBox(height: 18),
                const Divider(height: 1),
                const SizedBox(height: 14),
                Text(
                  'LỊCH SỬ MÃ NÀY (${historyEntries.length} ngày khác)',
                  style: theme.textTheme.labelSmall?.copyWith(
                    letterSpacing: 0.6,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                ...historyEntries.map(
                  (h) => Container(
                    margin: const EdgeInsets.only(bottom: 6),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: AppTheme.fillOf(isDark),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      children: [
                        Text(
                          h.dateLabel.isNotEmpty ? h.dateLabel : '—',
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            [
                              if (h.formattedMachine.isNotEmpty)
                                h.formattedMachine,
                              if (h.group.isNotEmpty) h.group,
                              if (h.tension.isNotEmpty) 'SC ${h.tension}',
                            ].join(' • '),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          h.speed.isNotEmpty ? h.speed : '—',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontFeatures: const [FontFeature.tabularFigures()],
                            color: SectionStyle.of(context).tint,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _SpeedEntryFormModal extends StatefulWidget {
  final SpeedEntry? initial;
  final String defaultSheetName;

  const _SpeedEntryFormModal({
    required this.initial,
    required this.defaultSheetName,
  });

  @override
  State<_SpeedEntryFormModal> createState() => _SpeedEntryFormModalState();
}

class _SpeedEntryFormModalState extends State<_SpeedEntryFormModal> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _codeCtrl;
  late final TextEditingController _speedCtrl;
  late final TextEditingController _machineCtrl;
  late final TextEditingController _groupCtrl;
  late final TextEditingController _fiberCtrl;
  late final TextEditingController _countCtrl;
  late final TextEditingController _tensionCtrl;
  late final TextEditingController _accelCtrl;
  late final TextEditingController _minSpeedCtrl;
  late final TextEditingController _noteCtrl;

  @override
  void initState() {
    super.initState();
    final e = widget.initial;
    _codeCtrl = TextEditingController(text: e?.productCode ?? '');
    _speedCtrl = TextEditingController(text: e?.speed ?? '');
    _machineCtrl = TextEditingController(text: e?.machine ?? '');
    _groupCtrl = TextEditingController(text: e?.group ?? '');
    _fiberCtrl = TextEditingController(text: e?.fiberType ?? '');
    _countCtrl = TextEditingController(text: e?.yarnCount ?? '');
    _tensionCtrl = TextEditingController(text: e?.tension ?? '');
    _accelCtrl = TextEditingController(text: e?.acceleration ?? '');
    _minSpeedCtrl = TextEditingController(text: e?.minSpeed ?? '');
    _noteCtrl = TextEditingController(text: e?.note ?? '');
  }

  @override
  void dispose() {
    for (final c in [
      _codeCtrl,
      _speedCtrl,
      _machineCtrl,
      _groupCtrl,
      _fiberCtrl,
      _countCtrl,
      _tensionCtrl,
      _accelCtrl,
      _minSpeedCtrl,
      _noteCtrl,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  void _save() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final now = DateTime.now();
    final e = widget.initial;
    final next = SpeedEntry(
      id: e?.id ?? 'manual_${now.microsecondsSinceEpoch}',
      sheetName: e?.sheetName ?? widget.defaultSheetName,
      year: e?.year ?? now.year,
      month: e?.month ?? '${now.month}',
      day: e?.day ?? '${now.day}',
      rowOrder: e?.rowOrder ?? now.microsecondsSinceEpoch,
      machine: _machineCtrl.text.trim(),
      group: _groupCtrl.text.trim(),
      fiberType: _fiberCtrl.text.trim(),
      yarnCount: _countCtrl.text.trim(),
      productCode: _codeCtrl.text.trim(),
      tension: _tensionCtrl.text.trim(),
      speed: _speedCtrl.text.trim(),
      acceleration: _accelCtrl.text.trim(),
      minSpeed: _minSpeedCtrl.text.trim(),
      note: _noteCtrl.text.trim(),
      updatedAt: now,
    );
    final isEdited = e != null &&
        !e.id.startsWith('manual_') &&
        (e.isEdited || !next.hasSameContentAs(e));
    Navigator.pop(context, next.copyWith(isEdited: isEdited));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: AppSheetFrame(
        borderRadius: 26,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.88,
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 22),
            child: Form(
              key: _formKey,
              child: Column(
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
                  const SizedBox(height: 12),
                  Text(
                    widget.initial == null
                        ? 'Thêm dòng tốc độ'
                        : 'Chỉnh sửa thông số',
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _codeCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Mã hàng *',
                      hintText: 'Ví dụ: D83CCSR10SB-VP02A-380-TS',
                    ),
                    validator: (val) {
                      if ((val ?? '').trim().isEmpty &&
                          _speedCtrl.text.trim().isEmpty) {
                        return 'Nhập mã hàng hoặc tốc độ';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: _speedCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Tốc độ *',
                            hintText: '1350',
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextFormField(
                          controller: _machineCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Máy',
                            hintText: '1, 2, 3...',
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: _groupCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Nhóm',
                            hintText: '1-24',
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextFormField(
                          controller: _fiberCtrl,
                          decoration: const InputDecoration(
                            labelText: 'JC/C',
                            hintText: 'C, JC, CSR...',
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: _countCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Chỉ số',
                            hintText: '10, 50...',
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextFormField(
                          controller: _tensionCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Sức căng',
                            hintText: '26.6 hoặc 45*50',
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: _accelCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Tăng tốc',
                            hintText: '10s-12s-15s',
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextFormField(
                          controller: _minSpeedCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Tốc độ thấp nhất',
                            hintText: '80',
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: _noteCtrl,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Ghi chú thêm',
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => Navigator.pop(context),
                          child: const Text('Hủy'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 2,
                        child: GradientPillButton(
                          label: 'Lưu dòng',
                          icon: Icons.save_rounded,
                          gradient: SectionStyle.of(context).gradient,
                          onPressed: _save,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
