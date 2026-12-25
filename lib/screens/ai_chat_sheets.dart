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

class _TechnologyPickerSheet extends StatefulWidget {
  final List<TechnologyItem> items;
  final Directory? imagesDir;
  final String? selectedId;

  const _TechnologyPickerSheet({
    required this.items,
    required this.imagesDir,
    required this.selectedId,
  });

  @override
  State<_TechnologyPickerSheet> createState() => _TechnologyPickerSheetState();
}

class _TechnologyPickerSheetState extends State<_TechnologyPickerSheet> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final qNorm = VietnameseSearch.normalize(_query);
    final filtered = qNorm.isEmpty
        ? widget.items
        : widget.items
              .where(
                (t) =>
                    VietnameseSearch.scorePrepared(
                      normalizedQuery: qNorm,
                      normalizedName: t.normalizedName,
                      normalizedNote: t.normalizedMeta,
                    ) >
                    0,
              )
              .toList();

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.78,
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
              padding: const EdgeInsets.fromLTRB(18, 12, 14, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Chọn công nghệ chuẩn đối chiếu',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
              child: TextField(
                decoration: const InputDecoration(
                  isDense: true,
                  prefixIcon: Icon(Icons.search_rounded, size: 19),
                  hintText: 'Tìm tên công nghệ mẫu...',
                ),
                onChanged: (val) => setState(() => _query = val),
              ),
            ),
            Expanded(
              child: ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
                itemCount: filtered.length,
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (context, index) {
                  final item = filtered[index];
                  final selected = item.id == widget.selectedId;
                  File? thumb;
                  if (widget.imagesDir != null &&
                      item.imageFileNames.isNotEmpty) {
                    thumb = File(
                      '${widget.imagesDir!.path}${Platform.pathSeparator}${item.imageFileNames.first}',
                    );
                  }
                  return Material(
                    color: selected
                        ? SectionStyle.of(context).tint.withAlpha(24)
                        : AppTheme.fillOf(isDark),
                    borderRadius: BorderRadius.circular(14),
                    clipBehavior: Clip.antiAlias,
                    child: ListTile(
                      onTap: () => Navigator.pop(context, item),
                      leading: ClipRRect(
                        borderRadius: BorderRadius.circular(9),
                        child: SizedBox(
                          width: 44,
                          height: 44,
                          child: thumb != null
                              ? CachedFileThumb(
                                  file: thumb,
                                  width: 44,
                                  height: 44,
                                  fallback: Container(
                                    color: Colors.black12,
                                    child: const Icon(Icons.image_outlined),
                                  ),
                                )
                              : Container(
                                  color: SectionStyle.of(context).tint
                                      .withAlpha(40),
                                  child: const Icon(Icons.image_outlined),
                                ),
                        ),
                      ),
                      title: Text(
                        item.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(
                        '${item.imageFileNames.length} ảnh chuẩn'
                        '${item.note.isNotEmpty ? " • ${item.note}" : ""}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      trailing: selected
                          ? Icon(
                              Icons.check_circle_rounded,
                              color: SectionStyle.of(context).tint,
                            )
                          : const Icon(Icons.chevron_right_rounded),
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
