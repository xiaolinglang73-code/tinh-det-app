import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../models/clearer_tech.dart';
import '../models/machine_panels.dart';
import '../services/clearer_tech_storage.dart';
import '../services/speed_excel_parser.dart';
import '../theme/app_theme.dart';
import '../utils/vietnamese_search.dart';
import '../widgets/app_surface.dart';
import '../widgets/modern_controls.dart';
import '../widgets/motion.dart';
import '../widgets/vivid.dart';

part 'clearer_tech_detail_screen.dart';
part 'clearer_tech_list.dart';
part 'clearer_tech_machine_view.dart';
part 'clearer_tech_panels.dart';

List<ClearerSheet> _parseTechFile(({Uint8List bytes, String name}) input) =>
    ClearerTechParser.parse(input.bytes, sourceFile: input.name);

/// Tab Công nghệ: công nghệ máy ống nhập từ Excel, chia đúng theo các tab của file.
class ClearerTechScreen extends StatefulWidget {
  @visibleForTesting
  final ClearerLibrary? initialLibrary;
  @visibleForTesting
  final Future<({String name, Uint8List bytes})?> Function()? onPickOverride;

  const ClearerTechScreen({
    super.key,
    this.initialLibrary,
    this.onPickOverride,
  });

  @override
  State<ClearerTechScreen> createState() => ClearerTechScreenState();
}

class ClearerTechScreenState extends State<ClearerTechScreen> {
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocus = FocusNode();

  ClearerLibrary _library = const ClearerLibrary();
  bool _isLoading = true;
  bool _loadFailed = false;
  bool _isImporting = false;

  int _index = 0;
  String _query = '';
  int? _month;
  String? _count;
  List<ClearerTech> _visible = const [];

  /// Số dòng khớp ô tìm trong từng tab, để biết mã nằm ở tab nào.
  List<int> _matches = const [];

  ClearerSheet get _sheet => _library.sheets[_index];

  @override
  void initState() {
    super.initState();
    _searchController.addListener(() {
      if (_searchController.text == _query) return;
      setState(() {
        _query = _searchController.text;
        _refresh();
      });
    });
    final initial = widget.initialLibrary;
    if (initial != null) {
      _library = initial;
      _isLoading = false;
      _refresh();
    } else {
      reloadData();
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  Future<void> reloadData() async {
    ClearerLibrary? loaded;
    try {
      loaded = await ClearerTechStorage.instance.load();
    } catch (_) {
      loaded = null;
    }
    if (!mounted) return;
    setState(() {
      _loadFailed = loaded == null;
      _isLoading = false;
      _setLibrary(loaded ?? _library);
    });
  }

  void _setLibrary(ClearerLibrary library) {
    final openName = _library.sheets.isEmpty ? null : _sheet.name;
    _library = library;
    final i = library.sheets.indexWhere((s) => s.name == openName);
    _index = i < 0 ? 0 : i;
    _month = null;
    _count = null;
    _refresh();
  }

  void _refresh() {
    if (_library.sheets.isEmpty) {
      _visible = const [];
      _matches = const [];
      return;
    }
    // Máy ghi 9.5, Excel hay ghi 9,5: coi như nhau.
    final query = VietnameseSearch.normalize(_query).replaceAll(',', '.');
    final compact = query.replaceAll(RegExp(r'[\s\-_/]+'), '');
    final tokens = query.split(' ').where((t) => t.isNotEmpty).toList();
    bool matches(ClearerTech t) =>
        query.isEmpty ||
        VietnameseSearch.scorePrepared(
              normalizedQuery: query,
              compactQuery: compact,
              tokens: tokens,
              normalizedName: t.normalizedCode,
              normalizedNote: t.normalizedMeta,
            ) >
            0;

    _matches = [
      for (final s in _library.sheets)
        query.isEmpty ? s.items.length : s.items.where(matches).length,
    ];
    // Giữ đủ mọi dòng của Excel, kể cả trùng mã, mới nhất đứng trên.
    _visible = [
      for (final t in _sheet.newestFirst)
        if ((_month == null || _sheet.monthOf(t) == _month) &&
            (_count == null || t.count == _count) &&
            matches(t))
          t,
    ];
  }

  void _selectSheet(int index) => setState(() {
        _index = index;
        _month = null;
        _count = null;
        _refresh();
      });

  void _showSnack(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor:
              isError ? AppTone.bad(false).fg : AppTone.ok(false).fg,
          content: Text(message, style: const TextStyle(color: Colors.white)),
        ),
      );
  }

  Future<({String name, Uint8List bytes})?> _pickFile() async {
    if (widget.onPickOverride != null) return widget.onPickOverride!();
    final picked = await FilePicker.pickFile(
      dialogTitle: 'Chọn file Excel công nghệ (.xlsx)',
      type: FileType.custom,
      allowedExtensions: const ['xlsx'],
    );
    if (picked == null) return null;
    return (name: picked.name, bytes: await picked.readAsBytes());
  }

  Future<void> _import() async {
    if (_isImporting) return;
    _searchFocus.unfocus();
    setState(() => _isImporting = true);
    try {
      final file = await _pickFile();
      if (file == null) return;
      final sheets = file.bytes.length < 32 * 1024
          ? _parseTechFile(file)
          : await compute(_parseTechFile, file);
      if (sheets.isEmpty) {
        _failImport(
          'Không tìm thấy bảng công nghệ trong file. Bảng cần có cột mã hàng (品种) và các thông số NSL hoặc 通道设定. Nếu đây là bảng tốc độ, hãy nhập ở tab Tốc độ.',
        );
        return;
      }
      // Lần mở trước chưa đọc được thì phải đọc lại, tránh ghi đè dữ liệu cũ.
      final current =
          _loadFailed ? await ClearerTechStorage.instance.load() : _library;
      if (!mounted || !await _confirmShrinking(current, sheets)) return;
      final next = current.withSheets(sheets);
      await ClearerTechStorage.instance.save(next);
      if (!mounted) return;
      final added = sheets.fold(0, (sum, s) => sum + s.items.length);
      setState(() {
        _loadFailed = false;
        _setLibrary(next);
      });
      _showSnack('Đã lưu $added công nghệ từ ${sheets.length} bảng.');
    } on UnsupportedError {
      _failImport(
        'File này không đúng định dạng .xlsx. Nếu là file .xls, hãy lưu lại dạng .xlsx.',
      );
    } catch (_) {
      _failImport('Chưa nhập được file này. Dữ liệu cũ vẫn giữ nguyên.');
    } finally {
      if (mounted) setState(() => _isImporting = false);
    }
  }

  /// File có ít dòng hơn bảng đang lưu thường là bản cũ: hỏi trước khi thay.
  Future<bool> _confirmShrinking(
    ClearerLibrary current,
    List<ClearerSheet> incoming,
  ) async {
    final saved = {for (final s in current.sheets) s.name: s.items.length};
    final shrinking = [
      for (final s in incoming)
        if (s.items.length < (saved[s.name] ?? 0))
          '${s.shortName}: đang có ${saved[s.name]}, file này có ${s.items.length}',
    ];
    if (shrinking.isEmpty) return true;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('File này ít dòng hơn'),
        scrollable: true,
        content: Text(
          '${shrinking.join('\n')}\n\nCó thể đây là bản Excel cũ. Thay bằng file này sẽ mất các dòng còn thiếu.',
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

  void _failImport(String message) {
    if (mounted) _showSnack(message, isError: true);
  }

  /// Xóa một bảng, hoặc mọi bảng khi [sheets] là cả kho.
  Future<void> _deleteSheets(List<ClearerSheet> sheets) async {
    final isAll = sheets.length > 1;
    final count = sheets.fold(0, (sum, s) => sum + s.items.length);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(isAll ? 'Xóa tất cả bảng?' : 'Xóa bảng này?'),
        content: Text(
          isAll
              ? 'Xóa cả ${sheets.length} bảng, $count công nghệ khỏi app. File Excel gốc không bị ảnh hưởng, muốn dùng lại thì nhập lại file.'
              : 'Xóa $count công nghệ của "${sheets.single.shortName}" khỏi app. File Excel gốc không bị ảnh hưởng.',
        ),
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
            child: Text(isAll ? 'Xóa tất cả' : 'Xóa'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    final names = {for (final s in sheets) s.name};
    final next = ClearerLibrary([
      for (final s in _library.sheets)
        if (!names.contains(s.name)) s,
    ]);
    try {
      await ClearerTechStorage.instance.save(next);
    } catch (_) {
      _failImport('Chưa xóa được. Vui lòng thử lại.');
      return;
    }
    if (!mounted) return;
    if (next.sheets.isEmpty) _searchController.clear();
    setState(() => _setLibrary(next));
    _showSnack('Đã xóa $count công nghệ.');
  }

  Future<void> _pick<T extends Object>({
    required String title,
    required Map<T, int> tally,
    required String Function(T) label,
    required int Function(T, T) compare,
    required T? selected,
    required ValueChanged<T?> onPicked,
  }) async {
    _searchFocus.unfocus();
    final result = await showModalBottomSheet<(T?,)>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _OptionSheet<T>(
        title: title,
        options: [
          for (final k in tally.keys.toList()..sort(compare))
            (k, label(k), tally[k]!),
        ],
        selected: selected,
      ),
    );
    if (result == null || !mounted) return;
    setState(() {
      onPicked(result.$1);
      _refresh();
    });
  }

  Map<K, int> _tally<K extends Object>(K? Function(ClearerTech) key) {
    final result = <K, int>{};
    for (final tech in _sheet.items) {
      final k = key(tech);
      if (k != null) result[k] = (result[k] ?? 0) + 1;
    }
    return result;
  }

  void _openDetail(ClearerTech tech) {
    _searchFocus.unfocus();
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SectionScope(
          section: AppSection.technology,
          child: _ClearerTechDetailScreen(
            sheet: _sheet,
            initial: tech,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final hasData = _library.sheets.isNotEmpty;
    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: vividAppBar(
          context,
          title: const Text('Công nghệ'),
          actions: [
            RoundIconButton(
              key: const ValueKey('tech_import_button'),
              icon: _isImporting
                  ? Icons.hourglass_top_rounded
                  : Icons.upload_file_rounded,
              tooltip: 'Nhập file Excel (.xlsx)',
              onPressed: _isImporting || _isLoading ? null : _import,
            ),
            if (hasData)
              PopupMenuButton<List<ClearerSheet>>(
                tooltip: 'Xóa bảng',
                enabled: !_isImporting,
                icon: const Icon(Icons.more_horiz_rounded),
                onSelected: _deleteSheets,
                itemBuilder: (_) => [
                  for (final s in _library.sheets)
                    PopupMenuItem(
                      value: [s],
                      child: Text('Xóa ${s.shortName}'),
                    ),
                  if (_library.sheets.length > 1) ...[
                    const PopupMenuDivider(),
                    PopupMenuItem(
                      value: _library.sheets,
                      child: Row(
                        children: [
                          Icon(
                            Icons.delete_sweep_outlined,
                            size: 21,
                            color: Theme.of(context).colorScheme.error,
                          ),
                          const SizedBox(width: 9),
                          Flexible(
                            child: Text(
                              'Xóa tất cả bảng',
                              style: TextStyle(
                                color: Theme.of(context).colorScheme.error,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              )
            else
              const SizedBox(width: 16),
          ],
          search: !hasData
              ? null
              : TextField(
                  key: const ValueKey('tech_search_field'),
                  controller: _searchController,
                  focusNode: _searchFocus,
                  textInputAction: TextInputAction.search,
                  autocorrect: false,
                  decoration: InputDecoration(
                    hintText: 'Tìm mã hàng',
                    prefixIcon: const Icon(Icons.search_rounded),
                    suffixIcon: _query.isEmpty
                        ? null
                        : IconButton(
                            icon: const Icon(Icons.clear_rounded),
                            tooltip: 'Xóa',
                            onPressed: _searchController.clear,
                          ),
                  ),
                ),
        ),
        body: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : !hasData
                ? _buildEmpty()
                : LayoutBuilder(
                    builder: (context, constraints) {
                      // Phần nằm dưới thanh kính không tính là chỗ trống.
                      final height = constraints.maxHeight -
                          MediaQuery.paddingOf(context).bottom;
                      return _buildSheet(
                        showFilters: height >= kCompactBodyHeight - 60 ||
                            !_searchFocus.hasFocus,
                        singleRowTabs: height < 500,
                      );
                    },
                  ),
      ),
    );
  }

  Widget _buildEmpty() {
    final theme = Theme.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(
          children: [
            Text(
              _loadFailed ? 'Chưa đọc được dữ liệu' : 'Chưa có công nghệ nào',
              style: theme.textTheme.titleLarge,
            ),
            const SizedBox(height: 6),
            Text(
              _loadFailed
                  ? 'Dữ liệu cũ vẫn còn trong máy. Đóng app rồi mở lại để thử đọc lại.'
                  : 'Nhập file Excel tổng hợp công nghệ USTER / LOEPFE. App chia đúng theo các tab trong file.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 18),
            GradientPillButton(
              label: _isImporting ? 'Đang đọc...' : 'Chọn file Excel (.xlsx)',
              icon: Icons.upload_file_rounded,
              gradient: SectionStyle.of(context).gradient,
              onPressed: _isImporting ? null : _import,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSheet({
    required bool showFilters,
    required bool singleRowTabs,
  }) {
    final isSearching = _query.trim().isNotEmpty;
    return Column(
      children: [
        _SheetTabs(
          names: [for (final s in _library.sheets) s.shortName],
          counts: isSearching
              ? _matches
              : [for (final s in _library.sheets) s.items.length],
          selected: _index,
          singleRow: singleRowTabs,
          onSelect: _selectSheet,
        ),
        if (showFilters) _buildFilters(),
        const _TechTableHeader(),
        Expanded(
          child: FadeSlideIn(
            key: ValueKey('tech_content_$_index'),
            child: _visible.isEmpty ? _buildNoMatch() : _buildRows(),
          ),
        ),
      ],
    );
  }

  Widget _buildFilters() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 4),
      child: SizedBox(
        width: double.infinity,
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          runSpacing: 6,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                QuickValuePill(
                  key: const ValueKey('tech_filter_month'),
                  showArrow: true,
                  label: _month == null ? 'Tháng' : 'Tháng $_month',
                  selected: _month != null,
                  onTap: () => _pick<int>(
                    title: 'Chọn tháng',
                    tally: _tally(_sheet.monthOf),
                    label: (m) => 'Tháng $m',
                    compare: (a, b) => b.compareTo(a),
                    selected: _month,
                    onPicked: (v) => _month = v,
                  ),
                ),
                const SizedBox(width: 6),
                QuickValuePill(
                  key: const ValueKey('tech_filter_count'),
                  showArrow: true,
                  label: _count == null ? 'Chỉ số' : 'Chỉ số $_count',
                  selected: _count != null,
                  onTap: () => _pick<String>(
                    title: 'Chọn chỉ số',
                    tally: _tally((t) => t.count.isEmpty ? null : t.count),
                    label: (c) => 'Chỉ số $c',
                    compare: VietnameseSearch.compareNatural,
                    selected: _count,
                    onPicked: (v) => _count = v,
                  ),
                ),
              ],
            ),
            Text(
              '${_visible.length} công nghệ',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }

  /// Không có ở tab này thì chỉ ra tab nào có, không tự trộn kết quả.
  Widget _buildNoMatch() {
    final theme = Theme.of(context);
    final elsewhere = [
      for (final (i, n) in _matches.indexed)
        if (i != _index && n > 0) i,
    ];
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(28),
        child: Column(
          children: [
            Text(
              'Không có trong ${_sheet.shortName}',
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium,
            ),
            if (_query.trim().isNotEmpty && elsewhere.isNotEmpty) ...[
              const SizedBox(height: 12),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final i in elsewhere)
                    QuickValuePill(
                      label:
                          'Mở ${_library.sheets[i].shortName} (${_matches[i]})',
                      selected: false,
                      onTap: () => _selectSheet(i),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildRows() {
    final sheet = _sheet;
    return Scrollbar(
      child: ListView.builder(
        key: ValueKey('tech_list_${sheet.name}'),
        padding: EdgeInsets.fromLTRB(
          20,
          0,
          20,
          20 + MediaQuery.paddingOf(context).bottom,
        ),
        itemCount: _visible.length,
        itemBuilder: (context, i) {
          final tech = _visible[i];
          final month = sheet.monthOf(tech);
          final startsMonth = i == 0 || sheet.monthOf(_visible[i - 1]) != month;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (startsMonth) _MonthHeader(month: month),
              _TechRow(
                tech: tech,
                sheetMonth: month,
                isOutdated: sheet.isOutdated(tech),
                onTap: () => _openDetail(tech),
              ),
            ],
          );
        },
      ),
    );
  }
}
