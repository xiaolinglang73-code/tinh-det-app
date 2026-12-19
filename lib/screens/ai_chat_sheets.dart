part of 'ai_chat_screen.dart';

class _AiTypingBubble extends StatelessWidget {
  final bool isDark;

  const _AiTypingBubble({required this.isDark});

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: LiquidGlassSurface(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        borderRadius: 18,
        tintColor: AppTheme.aiGradient.colors.first,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: AppTheme.aiGradient.colors.first,
              ),
            ),
            const SizedBox(width: 10),
            const Flexible(
              child: Text(
                'AI đang đọc ảnh & đối chiếu thông số...',
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
              ),
            ),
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
        child: LiquidGlassSheetFrame(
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
                    color: const Color(0xFF3E947A).withAlpha(24),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: const Color(0xFF3E947A).withAlpha(80),
                    ),
                  ),
                  child: const Row(
                    children: [
                      Icon(
                        Icons.verified_rounded,
                        size: 18,
                        color: Color(0xFF3E947A),
                      ),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Đã kết nối sẵn Gemini AI • Không cần nhập Key',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF2D7A63),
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
                          ? AppTheme.aiGradient.colors.first.withAlpha(
                              isDark ? 38 : 20,
                            )
                          : (isDark
                                ? const Color(0xFF212B3E)
                                : const Color(0xFFF6F8FC)),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(13),
                        side: BorderSide(
                          color: selected
                              ? AppTheme.aiGradient.colors.first
                              : (isDark
                                    ? const Color(0xFF2D384F)
                                    : const Color(0xFFE3E7F0)),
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
                                    ? AppTheme.aiGradient.colors.first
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
                    color: (_statusIsError
                            ? const Color(0xFFD65A5A)
                            : const Color(0xFF3E947A))
                        .withAlpha(24),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    _statusMsg!,
                    style: TextStyle(
                      fontSize: 12,
                      color: _statusIsError
                          ? const Color(0xFFD65A5A)
                          : const Color(0xFF3E947A),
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
                      gradient: AppTheme.aiGradient,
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
      child: LiquidGlassSheetFrame(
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
                        ? AppTheme.aiGradient.colors.first.withAlpha(24)
                        : (isDark
                              ? const Color(0xFF212B3E)
                              : const Color(0xFFF6F8FC)),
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
                                  color: AppTheme.aiGradient.colors.first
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
                              color: AppTheme.aiGradient.colors.first,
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

enum _HistoryFilter { all, today, matched, mismatch }

class _ChatHistorySheet extends StatefulWidget {
  final List<AiChatSession> sessions;
  final String? activeSessionId;
  final ValueChanged<AiChatSession> onSelectSession;
  final VoidCallback onStartNew;
  final Future<void> Function(String sessionId) onDeleteSession;

  const _ChatHistorySheet({
    required this.sessions,
    required this.activeSessionId,
    required this.onSelectSession,
    required this.onStartNew,
    required this.onDeleteSession,
  });

  @override
  State<_ChatHistorySheet> createState() => _ChatHistorySheetState();
}

class _ChatHistorySheetState extends State<_ChatHistorySheet> {
  late List<AiChatSession> _items;
  _HistoryFilter _filter = _HistoryFilter.all;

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

  Color _verdictColor(AiSessionVerdict verdict) {
    switch (verdict) {
      case AiSessionVerdict.matched:
        return const Color(0xFF3E947A);
      case AiSessionVerdict.mismatch:
        return const Color(0xFFCC6852);
      case AiSessionVerdict.unclear:
        return const Color(0xFFC49250);
      case AiSessionVerdict.info:
        return const Color(0xFF5376C4);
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
    final todayMatched = todayItems
        .where((s) => s.verdict == AiSessionVerdict.matched)
        .length;
    final todayMismatch = todayItems
        .where((s) => s.verdict == AiSessionVerdict.mismatch)
        .length;
    final todayMachines = {
      for (final s in todayItems)
        if ((s.machineLabel ?? '').isNotEmpty) s.machineLabel!,
    }.toList();

    final filtered = _items.where((s) {
      switch (_filter) {
        case _HistoryFilter.all:
          return true;
        case _HistoryFilter.today:
          return _isSameDay(s.updatedAt, now);
        case _HistoryFilter.matched:
          return s.verdict == AiSessionVerdict.matched;
        case _HistoryFilter.mismatch:
          return s.verdict == AiSessionVerdict.mismatch;
      }
    }).toList();

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.84,
      ),
      child: LiquidGlassSheetFrame(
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
                    color: isDark
                        ? const Color(0xFF1F2B3F)
                        : const Color(0xFFF0F5FB),
                    borderRadius: BorderRadius.circular(13),
                    border: Border.all(
                      color: AppTheme.aiGradient.colors.first.withAlpha(65),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Chốt ca hôm nay: ${todayItems.length} lượt • '
                        '$todayMatched Khớp • $todayMismatch Có lệch',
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
                      for (final opt in const [
                        (_HistoryFilter.all, 'Tất cả'),
                        (_HistoryFilter.today, 'Hôm nay'),
                        (_HistoryFilter.matched, 'Khớp'),
                        (_HistoryFilter.mismatch, 'Có lệch'),
                      ])
                        ChoiceChip(
                          label: Text(
                            opt.$2,
                            style: const TextStyle(fontSize: 11.5),
                          ),
                          selected: _filter == opt.$1,
                          visualDensity: VisualDensity.compact,
                          onSelected: (_) =>
                              setState(() => _filter = opt.$1),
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
                        final vColor = _verdictColor(session.verdict);
                        return Material(
                          color: isCurrent
                              ? AppTheme.aiGradient.colors.first.withAlpha(
                                  isDark ? 34 : 20,
                                )
                              : (isDark
                                    ? const Color(0xFF212B3E)
                                    : const Color(0xFFF6F8FC)),
                          borderRadius: BorderRadius.circular(14),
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
                                      session.verdict ==
                                              AiSessionVerdict.matched
                                          ? Icons.verified_rounded
                                          : session.verdict ==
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
                                                  color: AppTheme
                                                      .aiGradient
                                                      .colors
                                                      .first
                                                      .withAlpha(32),
                                                  borderRadius:
                                                      BorderRadius.circular(8),
                                                ),
                                                child: Text(
                                                  'Đang mở',
                                                  style: TextStyle(
                                                    fontSize: 10,
                                                    fontWeight: FontWeight.w700,
                                                    color: AppTheme
                                                        .aiGradient
                                                        .colors
                                                        .first,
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
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 6,
                                                    vertical: 1.5,
                                                  ),
                                              decoration: BoxDecoration(
                                                color: vColor.withAlpha(24),
                                                borderRadius:
                                                    BorderRadius.circular(6),
                                              ),
                                              child: Text(
                                                session.verdict.shortLabel,
                                                style: TextStyle(
                                                  fontSize: 10,
                                                  fontWeight: FontWeight.w800,
                                                  color: vColor,
                                                ),
                                              ),
                                            ),
                                            if ((session.machineLabel ?? '')
                                                .isNotEmpty)
                                              Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 6,
                                                      vertical: 1.5,
                                                    ),
                                                decoration: BoxDecoration(
                                                  color: isDark
                                                      ? const Color(0xFF2B354B)
                                                      : const Color(0xFFE8EEF8),
                                                  borderRadius:
                                                      BorderRadius.circular(6),
                                                ),
                                                child: Text(
                                                  session.machineLabel!,
                                                  style: const TextStyle(
                                                    fontSize: 10,
                                                    fontWeight: FontWeight.w700,
                                                  ),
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
                                      await widget.onDeleteSession(session.id);
                                      if (!mounted) return;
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

class _OrderPhotoSlotCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color accent;
  final List<String> paths;
  final bool isDark;
  final VoidCallback onTap;
  final VoidCallback onClear;

  const _OrderPhotoSlotCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.accent,
    required this.paths,
    required this.isDark,
    required this.onTap,
    required this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hasPhotos = paths.isNotEmpty;
    final bg = hasPhotos
        ? accent.withAlpha(isDark ? 34 : 18)
        : (isDark ? const Color(0xFF212B3E) : const Color(0xFFF6F8FC));
    final border = hasPhotos
        ? accent.withAlpha(150)
        : (isDark ? const Color(0xFF2F3B52) : const Color(0xFFE0E5F0));

    return Material(
      color: bg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: border, width: hasPhotos ? 1.2 : 0.9),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 7),
          child: Stack(
            children: [
              Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: SizedBox(
                      width: 28,
                      height: 32,
                      child: hasPhotos
                          ? CachedFileThumb(
                              file: File(paths.first),
                              width: 28,
                              height: 32,
                              fallback: Container(
                                color: accent.withAlpha(40),
                                child: Icon(icon, size: 16, color: accent),
                              ),
                            )
                          : Container(
                              color: accent.withAlpha(24),
                              child: Icon(icon, size: 16, color: accent),
                            ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: hasPhotos
                                ? accent
                                : theme.textTheme.bodyMedium?.color,
                          ),
                        ),
                        Text(
                          hasPhotos ? '${paths.length} ảnh' : subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontSize: 10,
                            fontWeight:
                                hasPhotos ? FontWeight.w600 : FontWeight.w400,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (hasPhotos)
                Positioned(
                  right: -2,
                  top: -2,
                  child: GestureDetector(
                    onTap: onClear,
                    child: Container(
                      padding: const EdgeInsets.all(2),
                      decoration: BoxDecoration(
                        color: isDark ? Colors.black87 : Colors.black54,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.close_rounded,
                        size: 11,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
