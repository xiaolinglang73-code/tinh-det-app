part of 'ai_chat_screen.dart';

class _AiTypingBubble extends StatelessWidget {
  const _AiTypingBubble();

  @override
  Widget build(BuildContext context) {
    return const Align(
      alignment: Alignment.centerLeft,
      child: AppSurface(
        margin: EdgeInsets.only(bottom: 12),
        padding: EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        borderRadius: 18,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'AI đang đọc ảnh và so với Đơn...',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
            SizedBox(height: 10),
            SizedBox(width: 210, child: ShuttleLoader()),
          ],
        ),
      ),
    );
  }
}

class _AiSettingsModal extends StatefulWidget {
  final AiSettings initial;
  final bool hasBundledKey;

  const _AiSettingsModal({
    required this.initial,
    required this.hasBundledKey,
  });

  @override
  State<_AiSettingsModal> createState() => _AiSettingsModalState();
}

class _AiSettingsModalState extends State<_AiSettingsModal> {
  late final TextEditingController _keyController;
  late String _selectedModel;
  late bool _showCustomKeyField;
  bool _obscure = true;
  bool _testing = false;
  String? _statusMsg;
  bool _statusIsError = false;

  @override
  void initState() {
    super.initState();
    final customInitialKey = widget.initial.isUsingBundledKey
        ? ''
        : widget.initial.apiKey;
    _keyController = TextEditingController(text: customInitialKey);
    _selectedModel = widget.initial.model;
    _showCustomKeyField = !widget.hasBundledKey || customInitialKey.isNotEmpty;
  }

  @override
  void dispose() {
    _keyController.dispose();
    super.dispose();
  }

  AiSettings _buildResultSettings() {
    final customKey = _keyController.text.trim();
    if (customKey.isNotEmpty) {
      return AiSettings(
        apiKey: customKey,
        model: _selectedModel,
        isUsingBundledKey: false,
      );
    }
    return AiSettings(
      apiKey: '',
      model: _selectedModel,
      isUsingBundledKey: widget.hasBundledKey,
    );
  }

  Future<void> _verifyAndSave() async {
    final customKey = _keyController.text.trim();
    final testKey = customKey.isNotEmpty
        ? customKey
        : (widget.hasBundledKey
              ? await AiSettingsStorage.instance.resolveBundledApiKey()
              : '');

    if (testKey.isEmpty) {
      if (!mounted) return;
      Navigator.pop(context, _buildResultSettings());
      return;
    }

    setState(() {
      _testing = true;
      _statusMsg = null;
    });

    try {
      await GeminiVisionService.instance.verifyApiKey(
        apiKey: testKey,
        model: _selectedModel,
      );
      if (!mounted) return;
      Navigator.pop(context, _buildResultSettings());
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _testing = false;
        _statusIsError = true;
        _statusMsg = e.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.85,
        ),
        child: AppSheetFrame(
          borderRadius: 26,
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
              Text(
                widget.hasBundledKey
                    ? 'Mô hình & Kết nối AI'
                    : 'Cài đặt Google Gemini AI',
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                widget.hasBundledKey
                    ? 'AI đã được kết nối sẵn trong app — bạn chỉ cần chọn mô hình và chat.'
                    : 'API Key lưu riêng trên thiết bị của bạn (tạo miễn phí tại aistudio.google.com).',
                style: theme.textTheme.bodySmall,
              ),
              const SizedBox(height: 14),
              if (widget.hasBundledKey)
                Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: AppTone.ok(isDark).bg,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.verified_rounded,
                        size: 18,
                        color: AppTone.ok(isDark).fg,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Đã kết nối sẵn Gemini AI • Không cần nhập Key',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: AppTone.ok(isDark).fg,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              if (_showCustomKeyField) ...[
                TextField(
                  controller: _keyController,
                  obscureText: _obscure,
                  decoration: InputDecoration(
                    labelText: widget.hasBundledKey
                        ? 'API / Auth Key riêng (tùy chọn)'
                        : 'Gemini API / Auth Key',
                    hintText: 'AQ.Ab8... hoặc AIza...',
                    prefixIcon: const Icon(Icons.vpn_key_rounded),
                    suffixIcon: IconButton(
                      icon: Icon(
                        _obscure
                            ? Icons.visibility_off_outlined
                            : Icons.visibility_outlined,
                      ),
                      onPressed: () => setState(() => _obscure = !_obscure),
                    ),
                  ),
                ),
                const SizedBox(height: 6),
              ] else
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                    ),
                    onPressed: () => setState(() => _showCustomKeyField = true),
                    icon: const Icon(Icons.vpn_key_outlined, size: 16),
                    label: const Text(
                      'Dùng Key riêng khác (tùy chọn)',
                      style: TextStyle(fontSize: 12.5),
                    ),
                  ),
                ),
              const SizedBox(height: 8),
              Text(
                'Chọn mô hình Gemini:',
                style: theme.textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              ...AiSettings.modelOptions.map(
                (opt) {
                  final selected = _selectedModel == opt.id;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 7),
                    child: Material(
                      color: selected
                          ? SectionStyle.of(context).tint.withAlpha(
                              isDark ? 38 : 20,
                            )
                          : AppTheme.fillOf(isDark),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(13),
                        side: BorderSide(
                          color: selected
                              ? SectionStyle.of(context).tint
                              : AppTheme.lineOf(isDark),
                        ),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: () => setState(() => _selectedModel = opt.id),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          child: Row(
                            children: [
                              Icon(
                                selected
                                    ? Icons.radio_button_checked_rounded
                                    : Icons.radio_button_off_rounded,
                                size: 19,
                                color: selected
                                    ? SectionStyle.of(context).tint
                                    : Colors.grey,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      opt.label,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 13.5,
                                      ),
                                    ),
                                    Text(
                                      opt.subtitle,
                                      style: theme.textTheme.bodySmall,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
              if (_statusMsg != null) ...[
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: _statusIsError
                        ? AppTone.bad(isDark).bg
                        : AppTone.ok(isDark).bg,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    _statusMsg!,
                    style: TextStyle(
                      fontSize: 12,
                      color: _statusIsError
                          ? AppTone.bad(isDark).fg
                          : AppTone.ok(isDark).fg,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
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
                      label: _testing ? 'Đang kiểm tra...' : 'Kiểm tra & Lưu',
                      icon: Icons.check_circle_outline_rounded,
                      gradient: SectionStyle.of(context).gradient,
                      onPressed: _testing ? null : _verifyAndSave,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              TextButton(
                onPressed: () => Navigator.pop(context, _buildResultSettings()),
                child: const Text('Lưu nhanh không cần kiểm tra mạng'),
              ),
            ],
          ),
        ),
        ),
      ),
    );
  }
}

/// Chọn công nghệ để so: từ kho Excel hoặc từ ảnh công nghệ trong Sổ tay.
class _ReferencePickerSheet extends StatefulWidget {
  final List<TechnologyItem> photoItems;
  final Directory? imagesDir;
  final String? selectedId;
  final AiTechReference? selectedTable;

  const _ReferencePickerSheet({
    required this.photoItems,
    required this.imagesDir,
    required this.selectedId,
    required this.selectedTable,
  });

  @override
  State<_ReferencePickerSheet> createState() => _ReferencePickerSheetState();
}

class _ReferencePickerSheetState extends State<_ReferencePickerSheet> {
  String _query = '';
  late bool _fromExcel = widget.selectedId == null;
  ClearerLibrary? _library;
  bool _loadFailed = false;

  /// Bảng đang lọc; `null` là tất cả.
  String? _sheetName;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    ClearerLibrary? library;
    try {
      library = await ClearerTechStorage.instance.load();
    } catch (_) {
      library = null;
    }
    if (!mounted) return;
    setState(() {
      _library = library ?? const ClearerLibrary();
      _loadFailed = library == null;
    });
  }

  int _score(String query, String name, String meta) {
    if (query.isEmpty) return 1;
    return VietnameseSearch.scorePrepared(
      normalizedQuery: query,
      normalizedName: name,
      normalizedNote: meta,
    );
  }

  List<(ClearerSheet, ClearerTech)> _excelMatches() {
    // Máy ghi 9.5, Excel hay ghi 9,5: coi như nhau.
    final query = VietnameseSearch.normalize(_query).replaceAll(',', '.');
    return [
      for (final sheet in _library?.sheets ?? const <ClearerSheet>[])
        if (_sheetName == null || sheet.name == _sheetName)
          for (final tech in sheet.newestFirst)
            if (_score(query, tech.normalizedCode, tech.normalizedMeta) > 0)
              (sheet, tech),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;

    return Padding(
      padding: EdgeInsets.only(bottom: keyboard),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.86,
        ),
        child: AppSheetFrame(
          borderRadius: 26,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 10, 6),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Chọn công nghệ để so',
                        style: theme.textTheme.titleLarge,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Đóng',
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
                child: IosSegmentedSwitch<bool>(
                  selectedValue: _fromExcel,
                  onChanged: (v) => setState(() => _fromExcel = v),
                  options: const [
                    IosSegmentOption(value: true, label: 'Bảng Excel'),
                    IosSegmentOption(value: false, label: 'Ảnh đã lưu'),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
                child: TextField(
                  key: const ValueKey('reference_search_field'),
                  textInputAction: TextInputAction.search,
                  autocorrect: false,
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.search_rounded, size: 21),
                    hintText: _fromExcel ? 'Tìm mã hàng' : 'Tìm tên ảnh',
                  ),
                  onChanged: (v) => setState(() => _query = v),
                ),
              ),
              Expanded(
                child: _fromExcel ? _buildExcel(theme) : _buildPhotos(theme),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _message(String text) => Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(28),
          child: Text(
            text,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ),
      );

  Widget _buildExcel(ThemeData theme) {
    final library = _library;
    if (library == null) {
      return const Center(child: CircularProgressIndicator());
    }
    if (library.sheets.isEmpty) {
      return _message(
        _loadFailed
            ? 'Chưa đọc được kho công nghệ. Đóng bảng này rồi mở lại.'
            : 'Chưa có công nghệ nào. Vào tab Công nghệ và nhập file Excel trước.',
      );
    }
    final matches = _excelMatches();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (library.sheets.length > 1)
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
            child: Row(
              children: [
                QuickValuePill(
                  label: 'Tất cả',
                  selected: _sheetName == null,
                  onTap: () => setState(() => _sheetName = null),
                ),
                for (final s in library.sheets) ...[
                  const SizedBox(width: 6),
                  QuickValuePill(
                    label: s.shortName,
                    selected: _sheetName == s.name,
                    onTap: () => setState(() => _sheetName = s.name),
                  ),
                ],
              ],
            ),
          ),
        Expanded(
          child: matches.isEmpty
              ? _message('Không có mã nào khớp.')
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                  itemCount: matches.length,
                  itemBuilder: (context, i) {
                    final (sheet, tech) = matches[i];
                    return _buildExcelRow(theme, sheet, tech);
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildExcelRow(ThemeData theme, ClearerSheet sheet, ClearerTech tech) {
    final isDark = theme.brightness == Brightness.dark;
    final current = widget.selectedTable;
    final selected = current != null &&
        current.name == tech.code &&
        current == AiTechReference.fromExcel(sheet, tech);
    return _pickRow(
      theme: theme,
      selected: selected,
      onTap: () => Navigator.pop(
        context,
        AiTechReference.fromExcel(sheet, tech),
      ),
      title: tech.code,
      subtitle: Text.rich(
        TextSpan(
          children: [
            if (sheet.isOutdated(tech))
              TextSpan(
                text: 'Bản cũ  ',
                style: TextStyle(
                  color: AppTone.warn(isDark).fg,
                  fontWeight: FontWeight.w700,
                ),
              ),
            TextSpan(
              text: [
                sheet.shortName,
                'tháng ${sheet.monthOf(tech)}',
                if (tech.count.isNotEmpty) 'chỉ số ${tech.count}',
              ].join(', '),
            ),
          ],
        ),
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: theme.textTheme.bodySmall,
      ),
    );
  }

  Widget _buildPhotos(ThemeData theme) {
    if (widget.photoItems.isEmpty) {
      return _message(
        'Chưa có ảnh công nghệ nào. Vào Sổ tay để chụp và lưu trước.',
      );
    }
    final query = VietnameseSearch.normalize(_query);
    final items = [
      for (final t in widget.photoItems)
        if (_score(query, t.normalizedName, t.normalizedMeta) > 0) t,
    ];
    if (items.isEmpty) return _message('Không có ảnh nào khớp.');
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      itemCount: items.length,
      itemBuilder: (context, i) {
        final item = items[i];
        final dir = widget.imagesDir;
        final placeholder = ColoredBox(
          color: SectionStyle.of(context).tint.withAlpha(36),
          child: Icon(
            Icons.image_outlined,
            color: SectionStyle.of(context).tint,
          ),
        );
        return _pickRow(
          theme: theme,
          selected: item.id == widget.selectedId,
          onTap: () => Navigator.pop(context, item),
          leading: ClipRRect(
            borderRadius: BorderRadius.circular(11),
            child: SizedBox.square(
              dimension: 46,
              child: dir == null || item.imageFileNames.isEmpty
                  ? placeholder
                  : CachedFileThumb(
                      file: File(p.join(dir.path, item.imageFileNames.first)),
                      width: 46,
                      height: 46,
                      fallback: placeholder,
                    ),
            ),
          ),
          title: item.name,
          subtitle: Text(
            '${item.imageFileNames.length} ảnh'
            '${item.note.isNotEmpty ? ', ${item.note}' : ''}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall,
          ),
        );
      },
    );
  }

  Widget _pickRow({
    required ThemeData theme,
    required bool selected,
    required VoidCallback onTap,
    required String title,
    required Widget subtitle,
    Widget? leading,
  }) {
    final isDark = theme.brightness == Brightness.dark;
    final tint = SectionStyle.of(context).tint;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: AppPressable(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 11, 12, 11),
          decoration: BoxDecoration(
            color: AppTheme.fillOf(isDark),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: selected ? tint : AppTheme.lineOf(isDark),
              width: selected ? 2 : 1,
            ),
          ),
          child: Row(
            children: [
              if (leading != null) ...[leading, const SizedBox(width: 12)],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    subtitle,
                  ],
                ),
              ),
              Icon(
                selected
                    ? Icons.check_circle_rounded
                    : Icons.chevron_right_rounded,
                color: selected ? tint : AppTheme.mutedOf(isDark),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ChatHistorySheet extends StatefulWidget {
  final List<AiChatSession> sessions;
  final String? activeSessionId;

  /// Mở sẵn bộ lọc "Hôm nay" với kết quả này.
  final AiSessionVerdict? initialVerdict;
  final ValueChanged<AiChatSession> onSelectSession;
  final VoidCallback onStartNew;
  final Future<bool> Function(String sessionId) onDeleteSession;

  const _ChatHistorySheet({
    required this.sessions,
    required this.activeSessionId,
    this.initialVerdict,
    required this.onSelectSession,
    required this.onStartNew,
    required this.onDeleteSession,
  });

  @override
  State<_ChatHistorySheet> createState() => _ChatHistorySheetState();
}

class _ChatHistorySheetState extends State<_ChatHistorySheet> {
  late List<AiChatSession> _items;
  late AiSessionVerdict? _verdict = widget.initialVerdict;
  late bool _todayOnly = widget.initialVerdict != null;

  @override
  void initState() {
    super.initState();
    _items = List<AiChatSession>.from(widget.sessions);
  }

  bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  String _formatDateTime(DateTime dt) {
    final dd = dt.day.toString().padLeft(2, '0');
    final mm = dt.month.toString().padLeft(2, '0');
    final hh = dt.hour.toString().padLeft(2, '0');
    final min = dt.minute.toString().padLeft(2, '0');
    return '$dd/$mm/${dt.year} • $hh:$min';
  }

  Future<bool> _confirmDelete(AiChatSession session) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Xóa cuộc kiểm này?'),
        content: Text('"${session.title}" và ảnh đã chụp sẽ bị xóa khỏi máy.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(dialogContext).colorScheme.error,
              foregroundColor: Theme.of(dialogContext).colorScheme.onError,
            ),
            child: const Text('Xóa'),
          ),
        ],
      ),
    );
    return confirmed ?? false;
  }

  Widget _filterChip(
    String label, {
    required bool selected,
    required VoidCallback onTap,
  }) {
    return QuickValuePill(
      label: label,
      selected: selected,
      onTap: () => setState(onTap),
    );
  }

  /// Kết quả đáng chú ý nhất trong cuộc: còn máy lệch thì báo lệch.
  AiSessionVerdict _overall(List<AiMachineCheck> checks) {
    for (final v in const [
      AiSessionVerdict.mismatch,
      AiSessionVerdict.unclear,
      AiSessionVerdict.matched,
    ]) {
      if (checks.any((c) => c.verdict == v)) return v;
    }
    return AiSessionVerdict.info;
  }

  Color _verdictColor(AiSessionVerdict verdict, bool isDark) {
    switch (verdict) {
      case AiSessionVerdict.matched:
        return AppTone.ok(isDark).fg;
      case AiSessionVerdict.mismatch:
        return AppTone.bad(isDark).fg;
      case AiSessionVerdict.unclear:
        return AppTone.warn(isDark).fg;
      case AiSessionVerdict.info:
        return SectionStyle.of(context).tint;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final now = DateTime.now();

    final todayItems = _items
        .where((s) => _isSameDay(s.updatedAt, now))
        .toList();
    final today = ShiftSummary.of(_items, now);
    final todayMachines = {
      for (final c in today.checks)
        if (c.machineLabel != null) c.machineLabel!,
    };

    final filtered = _items.where((s) {
      if (_todayOnly && !_isSameDay(s.updatedAt, now)) return false;
      if (_verdict == null) return true;
      // Lọc trong ngày dùng đúng cách đếm của Trang chủ: máy đã kiểm lại ở cuộc
      // khác thì không tính kết quả cũ nữa.
      final checks = _todayOnly
          ? today.checks.where((c) => c.sessionId == s.id)
          : s.latestChecks;
      return checks.any((c) => c.verdict == _verdict);
    }).toList();

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.84,
      ),
      child: AppSheetFrame(
        borderRadius: 26,
        child: Column(
          children: [
            const SizedBox(height: 10),
            Container(
              width: 38,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey.withAlpha(90),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 12, 12, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Lịch sử chat AI (${_items.length})',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          'Tự động tách Số máy & kết luận Khớp / Lệch để chốt ca',
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  TextButton.icon(
                    onPressed: widget.onStartNew,
                    icon: const Icon(Icons.add_comment_outlined, size: 17),
                    label: const Text('Chat mới'),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
            ),
            if (todayItems.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    color: AppTheme.fillOf(isDark),
                    borderRadius: BorderRadius.circular(13),
                    border: Border.all(
                      color: SectionStyle.of(context).tint.withAlpha(65),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Chốt ca hôm nay: ${todayItems.length} lượt • '
                        '${today.matched} Khớp • ${today.mismatch} Có lệch'
                        '${today.unclear > 0 ? ' • ${today.unclear} Chưa rõ' : ''}',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (todayMachines.isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text(
                          'Đã kiểm tra: ${todayMachines.join(', ')}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            if (_items.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      _filterChip(
                        'Tất cả',
                        selected: !_todayOnly && _verdict == null,
                        onTap: () {
                          _todayOnly = false;
                          _verdict = null;
                        },
                      ),
                      _filterChip(
                        'Hôm nay',
                        selected: _todayOnly,
                        onTap: () => _todayOnly = !_todayOnly,
                      ),
                      for (final (verdict, label) in const [
                        (AiSessionVerdict.matched, 'Khớp'),
                        (AiSessionVerdict.mismatch, 'Có lệch'),
                        (AiSessionVerdict.unclear, 'Chưa rõ'),
                      ])
                        _filterChip(
                          label,
                          selected: _verdict == verdict,
                          onTap: () => _verdict =
                              _verdict == verdict ? null : verdict,
                        ),
                    ],
                  ),
                ),
              ),
            Expanded(
              child: filtered.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.all(24),
                      child: Center(
                        child: Text(
                          _items.isEmpty
                              ? 'Chưa có cuộc trò chuyện nào được lưu.\nKhi bạn gửi tin nhắn hoặc đối chiếu ảnh, lịch sử sẽ tự động lưu tại đây.'
                              : 'Không có phiên kiểm tra nào khớp bộ lọc đang chọn.',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodyMedium,
                        ),
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                      itemCount: filtered.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (context, index) {
                        final session = filtered[index];
                        final isCurrent = session.id == widget.activeSessionId;
                        final attCount = session.totalAttachmentCount;
                        final checks = session.latestChecks;
                        final overall = _overall(checks);
                        final vColor = _verdictColor(overall, isDark);
                        return Material(
                          color: isCurrent
                              ? SectionStyle.of(context).tint.withAlpha(
                                  isDark ? 34 : 20,
                                )
                              : AppTheme.fillOf(isDark),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(
                              AppTheme.radiusControl,
                            ),
                            side: BorderSide(color: AppTheme.lineOf(isDark)),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                            onTap: () => widget.onSelectSession(session),
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(13, 10, 8, 10),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Container(
                                    margin: const EdgeInsets.only(top: 2),
                                    padding: const EdgeInsets.all(7),
                                    decoration: BoxDecoration(
                                      color: vColor.withAlpha(
                                        isDark ? 55 : 28,
                                      ),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Icon(
                                      overall == AiSessionVerdict.matched
                                          ? Icons.verified_rounded
                                          : overall ==
                                                  AiSessionVerdict.mismatch
                                              ? Icons.warning_amber_rounded
                                              : Icons.auto_awesome_rounded,
                                      color: vColor,
                                      size: 16,
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Expanded(
                                              child: Text(
                                                session.title,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(
                                                  fontWeight: FontWeight.w700,
                                                  fontSize: 13.5,
                                                ),
                                              ),
                                            ),
                                            if (isCurrent)
                                              Container(
                                                margin: const EdgeInsets.only(
                                                  left: 6,
                                                ),
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 6,
                                                      vertical: 2,
                                                    ),
                                                decoration: BoxDecoration(
                                                  color: SectionStyle.of(context).tint
                                                      .withAlpha(32),
                                                  borderRadius:
                                                      BorderRadius.circular(8),
                                                ),
                                                child: Text(
                                                  'Đang mở',
                                                  style: TextStyle(
                                                    fontSize: 10,
                                                    fontWeight: FontWeight.w700,
                                                    color: SectionStyle.of(context).tint,
                                                  ),
                                                ),
                                              ),
                                          ],
                                        ),
                                        const SizedBox(height: 4),
                                        Wrap(
                                          spacing: 5,
                                          runSpacing: 4,
                                          crossAxisAlignment:
                                              WrapCrossAlignment.center,
                                          children: [
                                            if (checks.isEmpty)
                                              _ResultBadge(
                                                label:
                                                    session.verdict.shortLabel,
                                                color: vColor,
                                              ),
                                            for (final c in checks)
                                              _ResultBadge(
                                                label: [
                                                  if (c.machineLabel != null)
                                                    c.machineLabel!,
                                                  c.verdict.shortLabel,
                                                ].join(' '),
                                                color: _verdictColor(
                                                  c.verdict,
                                                  isDark,
                                                ),
                                              ),
                                            Text(
                                              '${_formatDateTime(session.updatedAt)} • ${session.messages.length} tin'
                                              '${attCount > 0 ? " • $attCount ảnh" : ""}',
                                              style: theme.textTheme.bodySmall,
                                            ),
                                          ],
                                        ),
                                        if (session.previewText.isNotEmpty) ...[
                                          const SizedBox(height: 3),
                                          Text(
                                            session.previewText,
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: theme.textTheme.bodySmall
                                                ?.copyWith(height: 1.3),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: 'Xóa cuộc trò chuyện này',
                                    icon: Icon(
                                      Icons.delete_outline_rounded,
                                      size: 19,
                                      color: Colors.grey.shade500,
                                    ),
                                    onPressed: () async {
                                      if (!await _confirmDelete(session)) {
                                        return;
                                      }
                                      final deleted = await widget
                                          .onDeleteSession(session.id);
                                      if (!mounted || !deleted) return;
                                      setState(() {
                                        _items.removeWhere(
                                          (e) => e.id == session.id,
                                        );
                                      });
                                    },
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ResultBadge extends StatelessWidget {
  final String label;
  final Color color;

  const _ResultBadge({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: color.withAlpha(28),
        borderRadius: BorderRadius.circular(7),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}
