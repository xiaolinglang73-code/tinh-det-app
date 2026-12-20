import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../models/speed_entry.dart';
import '../services/speed_excel_parser.dart';
import '../services/speed_storage.dart';
import '../theme/app_theme.dart';
import '../utils/vietnamese_search.dart';
import '../widgets/liquid_glass.dart';
import '../widgets/modern_controls.dart';

part 'speed_table_rows.dart';
part 'speed_table_modals.dart';

enum _SpeedSortMode {
  newestFirst,
  excelOrder,
  speedDesc,
  machineAsc,
  codeAsc,
}

List<ExcelSheetPreview> _inspectWorkbookIsolate(Uint8List bytes) {
  return SpeedExcelParser.inspectWorkbook(bytes);
}

ParsedSpeedWorkbook _parseSelectedWorkbookIsolate(
  ({Uint8List bytes, Set<String> selectedSheets}) args,
) {
  return SpeedExcelParser.parseSelectedSheets(
    args.bytes,
    selectedSheetNames: args.selectedSheets,
  );
}

/// Màn hình Bảng tốc độ: cập nhật từ file Excel (.xlsx), lưu offline trong máy,
/// tối ưu hiệu năng khi nhập hàng nghìn mã, hiển thị dạng bảng Excel gọn trên iPhone
/// và sắp xếp mặc định theo thứ tự mới nhất đến cũ nhất khi tra cứu.
class SpeedTableScreen extends StatefulWidget {
  final VoidCallback? onDataChanged;
  @visibleForTesting
  final SpeedDataset? initialDataset;
  @visibleForTesting
  final Future<({String fileName, Uint8List bytes})?> Function()?
      onPickExcelOverride;
  @visibleForTesting
  final bool forceSyncParseForTest;

  const SpeedTableScreen({
    super.key,
    this.onDataChanged,
    this.initialDataset,
    this.onPickExcelOverride,
    this.forceSyncParseForTest = false,
  });

  @override
  State<SpeedTableScreen> createState() => SpeedTableScreenState();
}

class SpeedTableScreenState extends State<SpeedTableScreen> {
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  final ScrollController _scrollController = ScrollController();

  Timer? _searchDebounce;
  SpeedDataset _dataset = const SpeedDataset();
  bool _isLoading = true;
  bool _isImporting = false;
  bool _showBannerNotes = false;
  bool _showFilterBar = true;
  bool _isExcelTableView = true;

  String _query = '';
  String? _selectedSheet;
  String? _selectedMachine;
  String? _selectedSpeed;
  String? _selectedFiberType;
  String? _selectedYarnCount;
  bool _dedupeLatestPerMachine = false;
  _SpeedSortMode _sortMode = _SpeedSortMode.newestFirst;

  // Dữ liệu đã tính toán sẵn để build() không phải quét/chuẩn hóa lại toàn bộ Excel mỗi khung hình.
  List<String> _cachedSheetNames = const [];
  List<SpeedEntry> _cachedSheetEntries = const [];
  List<SpeedEntry> _cachedSortedSheetEntries = const [];
  List<SpeedEntry> _cachedFilteredEntries = const [];
  Set<String> _cachedLatestIdsPerMachine = const {};
  Map<String, int> _cachedSheetCounts = const {};
  Map<String, int> _cachedMachineCounts = const {};
  Map<String, int> _cachedSpeedCounts = const {};
  Map<String, int> _cachedFiberCounts = const {};
  Map<String, int> _cachedYarnCountCounts = const {};

  @override
  void initState() {
    super.initState();
    _searchController.addListener(_onSearchChanged);
    if (widget.initialDataset != null) {
      _applyDatasetState(widget.initialDataset!, loading: false);
    } else {
      _loadDataset();
    }
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController
      ..removeListener(_onSearchChanged)
      ..dispose();
    _searchFocusNode.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _onSearchChanged() {
    final text = _searchController.text;
    if (text == _query) return;

    _searchDebounce?.cancel();
    if (text.isEmpty || _dataset.entries.length < 250) {
      setState(() {
        _query = text;
        _recomputeFilteredList();
      });
      _jumpToTop();
      return;
    }

    _searchDebounce = Timer(const Duration(milliseconds: 70), () {
      if (!mounted) return;
      setState(() {
        _query = text;
        _recomputeFilteredList();
      });
      _jumpToTop();
    });
  }

  void _jumpToTop() {
    if (_scrollController.hasClients) {
      _scrollController.jumpTo(0);
    }
  }

  Future<void> reloadData() => _loadDataset();

  Future<void> _loadDataset() async {
    SpeedDataset loaded = const SpeedDataset();
    try {
      loaded = await SpeedStorage.instance.loadDataset();
    } catch (_) {
      loaded = const SpeedDataset();
    }
    if (!mounted) return;
    setState(() {
      _applyDatasetState(loaded, loading: false);
    });
  }

  void _applyDatasetState(SpeedDataset next, {bool loading = false}) {
    _dataset = next;
    _isLoading = loading;
    _recomputeSheetStructure();
    _recomputeSheetScopeAndFacets();
    _recomputeSortedSheetEntries();
    _recomputeFilteredList();
  }

  void _recomputeSheetStructure() {
    final names = <String>[];
    final seen = <String>{};
    final sheetCounts = <String, int>{};

    for (final s in _dataset.sheets) {
      if (s.name.isNotEmpty && seen.add(s.name)) {
        names.add(s.name);
      }
    }
    for (final e in _dataset.entries) {
      final name = e.sheetName;
      if (name.isNotEmpty) {
        if (seen.add(name)) {
          names.add(name);
        }
        sheetCounts[name] = (sheetCounts[name] ?? 0) + 1;
      }
    }

    _cachedSheetNames = names;
    _cachedSheetCounts = sheetCounts;
  }

  void _recomputeSheetScopeAndFacets() {
    final scoped = _selectedSheet == null
        ? _dataset.entries
        : _dataset.entries
              .where((e) => e.sheetName == _selectedSheet)
              .toList(growable: false);

    final machineMap = <String, int>{};
    final speedMap = <String, int>{};
    final fiberMap = <String, int>{};
    final yarnCountMap = <String, int>{};
    final newestByMachineCode = <String, SpeedEntry>{};

    for (final entry in scoped) {
      final m = entry.machine.trim();
      if (m.isNotEmpty) machineMap[m] = (machineMap[m] ?? 0) + 1;

      final s = entry.speed.trim();
      if (s.isNotEmpty) speedMap[s] = (speedMap[s] ?? 0) + 1;

      final f = entry.fiberType.trim();
      if (f.isNotEmpty) fiberMap[f] = (fiberMap[f] ?? 0) + 1;

      final yc = entry.yarnCount.trim();
      if (yc.isNotEmpty) yarnCountMap[yc] = (yarnCountMap[yc] ?? 0) + 1;

      final codeKey = entry.productCode.trim().toUpperCase();
      if (codeKey.isNotEmpty) {
        final pairKey = '$m::$codeKey';
        final currentBest = newestByMachineCode[pairKey];
        if (currentBest == null ||
            SpeedEntry.compareNewestFirst(entry, currentBest) < 0) {
          newestByMachineCode[pairKey] = entry;
        }
      }
    }

    _cachedSheetEntries = scoped;
    _cachedMachineCounts = machineMap;
    _cachedSpeedCounts = speedMap;
    _cachedFiberCounts = fiberMap;
    _cachedYarnCountCounts = yarnCountMap;
    _cachedLatestIdsPerMachine = {
      for (final e in newestByMachineCode.values) e.id,
    };
  }

  void _recomputeSortedSheetEntries() {
    if (_sortMode == _SpeedSortMode.excelOrder) {
      _cachedSortedSheetEntries = _cachedSheetEntries;
      return;
    }

    final sorted = List<SpeedEntry>.from(_cachedSheetEntries);
    switch (_sortMode) {
      case _SpeedSortMode.newestFirst:
        sorted.sort(SpeedEntry.compareNewestFirst);
        break;
      case _SpeedSortMode.excelOrder:
        break;
      case _SpeedSortMode.speedDesc:
        sorted.sort((a, b) {
          final sa = a.speedInt ?? -1;
          final sb = b.speedInt ?? -1;
          if (sa != sb) return sb.compareTo(sa);
          return SpeedEntry.compareNewestFirst(a, b);
        });
        break;
      case _SpeedSortMode.machineAsc:
        sorted.sort((a, b) {
          final ma = a.machineInt;
          final mb = b.machineInt;
          if (ma != null && mb != null && ma != mb) {
            return ma.compareTo(mb);
          }
          final cmp = VietnameseSearch.compareNatural(a.machine, b.machine);
          if (cmp != 0) return cmp;
          return SpeedEntry.compareNewestFirst(a, b);
        });
        break;
      case _SpeedSortMode.codeAsc:
        sorted.sort((a, b) {
          final cmp = VietnameseSearch.compareNatural(
            a.productCode,
            b.productCode,
          );
          if (cmp != 0) return cmp;
          return SpeedEntry.compareNewestFirst(a, b);
        });
        break;
    }

    _cachedSortedSheetEntries = sorted;
  }

  void _recomputeFilteredList() {
    final hasFieldFilter =
        _selectedMachine != null ||
        _selectedSpeed != null ||
        _selectedFiberType != null ||
        _selectedYarnCount != null ||
        _dedupeLatestPerMachine;
    final prepared = SpeedEntry.prepareQuery(_query);

    if (!hasFieldFilter && prepared.tokens.isEmpty) {
      _cachedFilteredEntries = _cachedSortedSheetEntries;
      return;
    }

    final result = <SpeedEntry>[];
    for (final entry in _cachedSortedSheetEntries) {
      if (_dedupeLatestPerMachine &&
          entry.productCode.trim().isNotEmpty &&
          !_cachedLatestIdsPerMachine.contains(entry.id)) {
        continue;
      }
      if (_selectedMachine != null &&
          entry.machine.trim() != _selectedMachine) {
        continue;
      }
      if (_selectedSpeed != null && entry.speed.trim() != _selectedSpeed) {
        continue;
      }
      if (_selectedFiberType != null &&
          entry.fiberType.trim() != _selectedFiberType) {
        continue;
      }
      if (_selectedYarnCount != null &&
          entry.yarnCount.trim() != _selectedYarnCount) {
        continue;
      }
      if (prepared.tokens.isNotEmpty &&
          !entry.matchesPreparedQuery(
            prepared.tokens,
            prepared.compactTokens,
          )) {
        continue;
      }
      result.add(entry);
    }

    _cachedFilteredEntries = result;
  }

  bool get _hasActiveFilters =>
      _query.trim().isNotEmpty ||
      _selectedSheet != null ||
      _selectedMachine != null ||
      _selectedSpeed != null ||
      _selectedFiberType != null ||
      _selectedYarnCount != null ||
      _dedupeLatestPerMachine;

  void _clearAllFilters() {
    _searchDebounce?.cancel();
    _searchController.removeListener(_onSearchChanged);
    _searchController.clear();
    _searchController.addListener(_onSearchChanged);

    final sheetChanged = _selectedSheet != null;
    setState(() {
      _query = '';
      _selectedSheet = null;
      _selectedMachine = null;
      _selectedSpeed = null;
      _selectedFiberType = null;
      _selectedYarnCount = null;
      _dedupeLatestPerMachine = false;
      if (sheetChanged) {
        _recomputeSheetScopeAndFacets();
        _recomputeSortedSheetEntries();
      }
      _recomputeFilteredList();
    });
    _jumpToTop();
  }

  Future<void> _importFromExcel() async {
    if (_isImporting) return;

    String fileName = '';
    Uint8List? bytes;

    try {
      if (widget.onPickExcelOverride != null) {
        final picked = await widget.onPickExcelOverride!();
        if (picked == null) return;
        fileName = picked.fileName;
        bytes = picked.bytes;
      } else {
        final picked = await FilePicker.pickFile(
          dialogTitle: 'Chọn file Excel bảng tốc độ (.xlsx)',
          type: FileType.custom,
          allowedExtensions: const ['xlsx'],
        );
        if (picked == null) return;
        fileName = picked.name;
        bytes = await picked.readAsBytes();
      }
    } catch (e) {
      if (!mounted) return;
      _showSnack('Không thể mở file đã chọn: $e', isError: true);
      return;
    }

    if (!mounted) return;
    if (bytes.isEmpty) {
      _showSnack('File Excel trống hoặc không đọc được dữ liệu.', isError: true);
      return;
    }

    setState(() {
      _isImporting = true;
    });

    try {
      final useSync =
          widget.forceSyncParseForTest || bytes.lengthInBytes < 32 * 1024;
      final previews = useSync
          ? SpeedExcelParser.inspectWorkbook(bytes)
          : await compute(_inspectWorkbookIsolate, bytes);
      if (!mounted) return;

      if (previews.isEmpty) {
        _showSnack(
          'Không tìm thấy sheet dữ liệu hợp lệ trong "$fileName".',
          isError: true,
        );
        return;
      }

      setState(() {
        _isImporting = false;
      });

      final result = await showModalBottomSheet<_ImportDecision>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (context) => _ImportSheetPickerModal(
          fileName: fileName,
          previews: previews,
          hasExistingData: _dataset.entries.isNotEmpty,
        ),
      );

      if (result == null ||
          result.selectedSheetNames.isEmpty ||
          !mounted) {
        return;
      }

      setState(() {
        _isImporting = true;
      });

      final workbook = useSync
          ? SpeedExcelParser.parseSelectedSheets(
              bytes,
              selectedSheetNames: result.selectedSheetNames,
            )
          : await compute(_parseSelectedWorkbookIsolate, (
              bytes: bytes,
              selectedSheets: result.selectedSheetNames,
            ));
      if (!mounted) return;

      if (workbook.sheets.isEmpty) {
        _showSnack(
          'Các bảng vừa chọn không có cột "mã hàng" hoặc "tốc độ" hợp lệ.',
          isError: true,
        );
        return;
      }

      final selectedParsed = workbook.sheets;

      if (selectedParsed.isEmpty) return;

      final newEntries = selectedParsed.expand((s) => s.entries).toList();
      final newSummaries = selectedParsed.map((s) => s.toSummary()).toList();

      late final SpeedDataset nextDataset;
      if (result.replaceExisting || _dataset.entries.isEmpty) {
        nextDataset = SpeedDataset(
          sourceFileName: fileName,
          importedAt: DateTime.now(),
          sheets: newSummaries,
          entries: newEntries,
        );
      } else {
        final mergedMap = <String, SpeedEntry>{
          for (final existing in _dataset.entries) existing.id: existing,
        };
        for (final item in newEntries) {
          mergedMap[item.id] = item;
        }
        final sheetMap = <String, SpeedSheetSummary>{
          for (final s in _dataset.sheets) s.name: s,
        };
        for (final s in newSummaries) {
          sheetMap[s.name] = s;
        }
        final mergedEntries = mergedMap.values.toList();
        final countsBySheet = <String, int>{};
        for (final entry in mergedEntries) {
          countsBySheet[entry.sheetName] =
              (countsBySheet[entry.sheetName] ?? 0) + 1;
        }
        nextDataset = SpeedDataset(
          sourceFileName: fileName,
          importedAt: DateTime.now(),
          sheets: sheetMap.values
              .map(
                (s) => SpeedSheetSummary(
                  name: s.name,
                  bannerNote: s.bannerNote,
                  rowCount: countsBySheet[s.name] ?? 0,
                  hasHeader: s.hasHeader,
                ),
              )
              .where((s) => s.rowCount > 0)
              .toList(),
          entries: mergedEntries,
        );
      }

      await SpeedStorage.instance.saveDataset(nextDataset);
      if (!mounted) return;

      setState(() {
        _selectedSheet = null;
        _selectedMachine = null;
        _selectedSpeed = null;
        _selectedFiberType = null;
        _selectedYarnCount = null;
        _dedupeLatestPerMachine = false;
        _applyDatasetState(nextDataset);
      });
      _jumpToTop();
      widget.onDataChanged?.call();
      _showSnack(
        'Đã cập nhật ${newEntries.length} dòng từ "${result.selectedSheetNames.join(', ')}".',
      );
    } on UnsupportedError {
      if (!mounted) return;
      _showSnack(
        'Chỉ hỗ trợ file Excel định dạng .xlsx. Nếu là file .xls cũ, hãy mở lại và Lưu dưới dạng .xlsx.',
        isError: true,
      );
    } catch (e) {
      if (!mounted) return;
      _showSnack('Lỗi đọc file Excel: $e', isError: true);
    } finally {
      if (mounted) {
        setState(() {
          _isImporting = false;
        });
      }
    }
  }

  Future<void> _openEditModal(SpeedEntry? initial) async {
    final saved = await showModalBottomSheet<SpeedEntry>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _SpeedEntryFormModal(
        initial: initial,
        defaultSheetName: _selectedSheet ??
            (_cachedSheetNames.isNotEmpty
                ? _cachedSheetNames.first
                : 'Nhập tay'),
      ),
    );
    if (saved == null || !mounted) return;

    final next = await SpeedStorage.instance.upsertEntry(saved);
    if (!mounted) return;
    setState(() {
      _applyDatasetState(next);
    });
    widget.onDataChanged?.call();
    _showSnack(
      initial == null ? 'Đã thêm mã tốc độ mới.' : 'Đã cập nhật thông số.',
    );
  }

  Future<void> _deleteEntry(SpeedEntry entry) async {
    final next = await SpeedStorage.instance.deleteEntry(entry.id);
    if (!mounted) return;
    setState(() {
      if (_selectedSheet != null &&
          !next.entries.any((e) => e.sheetName == _selectedSheet)) {
        _selectedSheet = null;
      }
      _applyDatasetState(next);
    });
    widget.onDataChanged?.call();
    _showSnack('Đã xóa mã ${entry.productCode}.');
  }

  Future<void> _confirmClearAll() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Xóa toàn bộ bảng tốc độ?'),
        content: const Text(
          'Dữ liệu đã nhập từ Excel và các dòng thêm tay sẽ bị xóa khỏi thiết bị.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFD65A5A),
            ),
            child: const Text('Xóa tất cả'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;
    final cleared = await SpeedStorage.instance.clearAll();
    if (!mounted) return;
    _searchDebounce?.cancel();
    _searchController.clear();
    setState(() {
      _query = '';
      _selectedSheet = null;
      _selectedMachine = null;
      _selectedSpeed = null;
      _selectedFiberType = null;
      _selectedYarnCount = null;
      _dedupeLatestPerMachine = false;
      _applyDatasetState(cleared);
    });
    widget.onDataChanged?.call();
    _showSnack('Đã xóa toàn bộ bảng tốc độ.');
  }

  void _showSnack(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor:
              isError ? const Color(0xFFD14B4B) : const Color(0xFF2B6B68),
          content: Text(message),
        ),
      );
  }

  Future<void> _copyText(String text, String label) async {
    HapticFeedback.selectionClick();
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    _showSnack('Đã sao chép $label: $text');
  }

  Future<void> _pickOptionBottomSheet({
    required String title,
    required Map<String, int> counts,
    required String? selectedValue,
    required ValueChanged<String?> onSelected,
    String Function(String)? labelFormatter,
    bool numericDesc = false,
    bool numericAsc = false,
  }) async {
    final keys = counts.keys.toList();
    if (numericDesc) {
      keys.sort((a, b) {
        final na = int.tryParse(a) ?? -1;
        final nb = int.tryParse(b) ?? -1;
        if (na != nb) return nb.compareTo(na);
        return VietnameseSearch.compareNatural(a, b);
      });
    } else if (numericAsc) {
      keys.sort((a, b) {
        final na = int.tryParse(a);
        final nb = int.tryParse(b);
        if (na != null && nb != null && na != nb) return na.compareTo(nb);
        return VietnameseSearch.compareNatural(a, b);
      });
    } else {
      keys.sort(VietnameseSearch.compareNatural);
    }

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        final isDark = Theme.of(context).brightness == Brightness.dark;
        final bg = isDark ? const Color(0xFF1A202E) : Colors.white;

        return SafeArea(
          child: Container(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(context).size.height * 0.72,
            ),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(24),
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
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
                  padding: const EdgeInsets.fromLTRB(18, 14, 14, 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          title,
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                      ),
                      if (selectedValue != null)
                        TextButton(
                          onPressed: () {
                            onSelected(null);
                            Navigator.pop(context);
                          },
                          child: const Text('Tất cả'),
                        ),
                      IconButton(
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _PickerPillButton(
                          label: 'Tất cả',
                          selected: selectedValue == null,
                          onTap: () {
                            onSelected(null);
                            Navigator.pop(context);
                          },
                        ),
                        ...keys.map((key) {
                          final display = labelFormatter?.call(key) ?? key;
                          final count = counts[key] ?? 0;
                          return _PickerPillButton(
                            label: '$display ($count)',
                            selected: selectedValue == key,
                            onTap: () {
                              onSelected(key);
                              Navigator.pop(context);
                            },
                          );
                        }),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _openDetailSheet(SpeedEntry entry) {
    final codeKey = entry.productCode.trim().toUpperCase();
    final history = codeKey.isEmpty
        ? const <SpeedEntry>[]
        : (_dataset.entries
                .where(
                  (e) =>
                      e.id != entry.id &&
                      e.productCode.trim().toUpperCase() == codeKey,
                )
                .toList()
              ..sort(SpeedEntry.compareNewestFirst))
            .take(8)
            .toList(growable: false);

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _SpeedDetailBottomSheet(
        entry: entry,
        historyEntries: history,
        onFilterMachine: entry.machine.trim().isNotEmpty
            ? () {
                Navigator.pop(context);
                setState(() {
                  _selectedMachine = entry.machine.trim();
                  _recomputeFilteredList();
                });
                _jumpToTop();
              }
            : null,
        onCopyCode: () {
          Navigator.pop(context);
          _copyText(entry.productCode, 'mã hàng');
        },
        onCopySummary: () {
          final summary = [
            if (entry.productCode.isNotEmpty) 'Mã: ${entry.productCode}',
            if (entry.machine.isNotEmpty) entry.formattedMachine,
            if (entry.group.isNotEmpty) 'Nhóm: ${entry.group}',
            if (entry.speed.isNotEmpty) 'Tốc độ: ${entry.speed}',
            if (entry.tension.isNotEmpty) 'Sức căng: ${entry.tension}',
            if (entry.fiberType.isNotEmpty) 'JC/C: ${entry.fiberType}',
            if (entry.yarnCount.isNotEmpty) 'Chỉ số: ${entry.yarnCount}',
            if (entry.acceleration.isNotEmpty) 'Tăng tốc: ${entry.acceleration}',
            if (entry.minSpeed.isNotEmpty) 'Thấp nhất: ${entry.minSpeed}',
          ].join(' • ');
          Navigator.pop(context);
          _copyText(summary, 'thông số');
        },
        onEdit: () {
          Navigator.pop(context);
          _openEditModal(entry);
        },
        onDelete: () {
          Navigator.pop(context);
          _deleteEntry(entry);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final filtered = _cachedFilteredEntries;
    final sheetNames = _cachedSheetNames;
    final machineCounts = _cachedMachineCounts;
    final speedCounts = _cachedSpeedCounts;
    final fiberCounts = _cachedFiberCounts;
    final yarnCountCounts = _cachedYarnCountCounts;

    final activeBanners = _dataset.sheets
        .where(
          (s) =>
              s.bannerNote.trim().isNotEmpty &&
              (_selectedSheet == null || s.name == _selectedSheet),
        )
        .toList();

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        titleSpacing: 16,
        title: Row(
          children: [
            Flexible(
              child: Text(
                'Bảng tốc độ',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(width: 8),
            if (!_isLoading && _dataset.entries.isNotEmpty)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                decoration: BoxDecoration(
                  color: AppTheme.speedGradient.colors.first.withAlpha(32),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '${_dataset.entries.length}',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.speedGradient.colors.first,
                  ),
                ),
              ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 2),
            child: Tooltip(
              message: 'Cập nhật bảng từ file Excel (.xlsx)',
              child: GradientPillButton(
                label: _isImporting ? 'Đang đọc...' : 'Nhập Excel',
                icon: _isImporting
                    ? Icons.hourglass_top_rounded
                    : Icons.upload_file_rounded,
                gradient: AppTheme.speedGradient,
                compact: true,
                onPressed: _isImporting ? null : _importFromExcel,
              ),
            ),
          ),
          IconButton(
            tooltip: 'Thêm dòng mới',
            visualDensity: VisualDensity.compact,
            onPressed: () => _openEditModal(null),
            icon: const Icon(Icons.add_circle_outline_rounded),
          ),
          if (_dataset.entries.isNotEmpty)
            PopupMenuButton<String>(
              icon: const Icon(Icons.more_horiz_rounded),
              onSelected: (value) {
                if (value == 'import') {
                  _importFromExcel();
                } else if (value == 'clear') {
                  _confirmClearAll();
                } else {
                  final nextMode = switch (value) {
                    'sort_newest' => _SpeedSortMode.newestFirst,
                    'sort_excel' => _SpeedSortMode.excelOrder,
                    'sort_speed' => _SpeedSortMode.speedDesc,
                    'sort_machine' => _SpeedSortMode.machineAsc,
                    'sort_code' => _SpeedSortMode.codeAsc,
                    _ => _sortMode,
                  };
                  setState(() {
                    _sortMode = nextMode;
                    _recomputeSortedSheetEntries();
                    _recomputeFilteredList();
                  });
                  _jumpToTop();
                }
              },
              itemBuilder: (context) => [
                const PopupMenuItem(
                  value: 'import',
                  child: Row(
                    children: [
                      Icon(Icons.upload_file_rounded, size: 18),
                      SizedBox(width: 8),
                      Text('Cập nhật file Excel'),
                    ],
                  ),
                ),
                const PopupMenuDivider(),
                CheckedPopupMenuItem(
                  value: 'sort_newest',
                  checked: _sortMode == _SpeedSortMode.newestFirst,
                  child: const Text('Mới nhất → cũ nhất'),
                ),
                CheckedPopupMenuItem(
                  value: 'sort_excel',
                  checked: _sortMode == _SpeedSortMode.excelOrder,
                  child: const Text('Thứ tự Excel gốc'),
                ),
                CheckedPopupMenuItem(
                  value: 'sort_speed',
                  checked: _sortMode == _SpeedSortMode.speedDesc,
                  child: const Text('Tốc độ cao → thấp'),
                ),
                CheckedPopupMenuItem(
                  value: 'sort_machine',
                  checked: _sortMode == _SpeedSortMode.machineAsc,
                  child: const Text('Theo số máy tăng dần'),
                ),
                CheckedPopupMenuItem(
                  value: 'sort_code',
                  checked: _sortMode == _SpeedSortMode.codeAsc,
                  child: const Text('Theo mã hàng A–Z'),
                ),
                const PopupMenuDivider(),
                const PopupMenuItem(
                  value: 'clear',
                  child: Row(
                    children: [
                      Icon(
                        Icons.delete_outline_rounded,
                        size: 18,
                        color: Color(0xFFD65A5A),
                      ),
                      SizedBox(width: 8),
                      Text(
                        'Xóa toàn bộ bảng',
                        style: TextStyle(color: Color(0xFFD65A5A)),
                      ),
                    ],
                  ),
                ),
              ],
            ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _dataset.entries.isEmpty
          ? _buildEmptyState(context)
          : Column(
              children: [
                if (_dataset.sourceFileName.isNotEmpty && _query.isEmpty)
                  Padding(
                    key: const ValueKey('speed_source_bar'),
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 4),
                    child: Row(
                      children: [
                        Icon(
                          Icons.table_chart_outlined,
                          size: 13.5,
                          color: theme.textTheme.bodySmall?.color,
                        ),
                        const SizedBox(width: 5),
                        Expanded(
                          child: Text(
                            'Nguồn: ${_dataset.sourceFileName}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              fontSize: 12,
                            ),
                          ),
                        ),
                        if (activeBanners.isNotEmpty)
                          GestureDetector(
                            onTap: () {
                              setState(() {
                                _showBannerNotes = !_showBannerNotes;
                              });
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2.5,
                              ),
                              decoration: BoxDecoration(
                                color: AppTheme.speedGradient.colors.first
                                    .withAlpha(22),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                _showBannerNotes ? 'Ẩn lưu ý' : 'Xem lưu ý',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: AppTheme.speedGradient.colors.first,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                if (_showBannerNotes && activeBanners.isNotEmpty)
                  Padding(
                    key: const ValueKey('speed_banner_notes'),
                    padding: const EdgeInsets.fromLTRB(12, 2, 12, 5),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: isDark
                            ? const Color(0xFF1F2B38)
                            : const Color(0xFFFFF8EC),
                        borderRadius: BorderRadius.circular(11),
                        border: Border.all(
                          color: isDark
                              ? const Color(0xFF394A5C)
                              : const Color(0xFFF0DCB6),
                          width: 0.9,
                        ),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.info_outline_rounded,
                            size: 15,
                            color: isDark
                                ? const Color(0xFFE7B86A)
                                : const Color(0xFFB37B24),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              activeBanners
                                  .map((b) => '${b.name}: ${b.bannerNote}')
                                  .join('\n'),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11.5,
                                height: 1.32,
                                fontWeight: FontWeight.w500,
                                color: isDark
                                    ? const Color(0xFFF2D49B)
                                    : const Color(0xFF7D5516),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                Padding(
                  key: const ValueKey('speed_search_bar'),
                  padding: const EdgeInsets.fromLTRB(12, 2, 12, 6),
                  child: Row(
                    children: [
                      Expanded(
                        child: LiquidGlassSurface(
                          enableBlur: true,
                          borderRadius: 16,
                          tintColor: AppTheme.speedGradient.colors.first,
                          child: TextField(
                            key: const ValueKey('speed_search_field'),
                            controller: _searchController,
                            focusNode: _searchFocusNode,
                            textInputAction: TextInputAction.search,
                            decoration: InputDecoration(
                              isDense: true,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 10,
                              ),
                              filled: false,
                              border: InputBorder.none,
                              enabledBorder: InputBorder.none,
                              focusedBorder: InputBorder.none,
                              prefixIcon: const Icon(
                                Icons.search_rounded,
                                size: 19,
                              ),
                              hintText:
                                  'Tìm mã hàng, máy, chỉ số, JC/C, tốc độ...',
                              suffixIcon: _query.isNotEmpty
                                  ? IconButton(
                                      icon: const Icon(
                                        Icons.cancel_rounded,
                                        size: 18,
                                      ),
                                      onPressed: () {
                                        _searchDebounce?.cancel();
                                        _searchController.clear();
                                      },
                                    )
                                  : null,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 7),
                      Tooltip(
                        message: _showFilterBar
                            ? 'Thu gọn thanh lọc'
                            : 'Mở thanh lọc',
                        child: GestureDetector(
                          key: const ValueKey('speed_toggle_filter_bar'),
                          onTap: () {
                            setState(() {
                              _showFilterBar = !_showFilterBar;
                            });
                          },
                          child: (_showFilterBar && _hasActiveFilters)
                              ? Container(
                                  width: 42,
                                  height: 42,
                                  decoration: BoxDecoration(
                                    gradient: AppTheme.speedGradient,
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: const Color.fromRGBO(
                                        255,
                                        255,
                                        255,
                                        0.38,
                                      ),
                                      width: 0.9,
                                    ),
                                  ),
                                  child: const Icon(
                                    Icons.filter_list_off_rounded,
                                    size: 19,
                                    color: Colors.white,
                                  ),
                                )
                              : LiquidGlassSurface(
                                  enableBlur: true,
                                  borderRadius: 14,
                                  tintColor: AppTheme.speedGradient.colors.first,
                                  child: SizedBox(
                                    width: 42,
                                    height: 42,
                                    child: Icon(
                                      _showFilterBar
                                          ? Icons.filter_list_off_rounded
                                          : Icons.tune_rounded,
                                      size: 19,
                                      color: AppTheme.speedGradient.colors.first,
                                    ),
                                  ),
                                ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (_showFilterBar)
                  Padding(
                    key: const ValueKey('speed_filter_bar'),
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
                    child: Align(
                    alignment: Alignment.centerLeft,
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        if (sheetNames.length > 1)
                          _FilterDropdownPill(
                            key: const ValueKey('speed_filter_sheet'),
                            label: _selectedSheet ?? 'Bảng',
                            active: _selectedSheet != null,
                            icon: Icons.layers_outlined,
                            onTap: () => _pickOptionBottomSheet(
                              title: 'Chọn sheet / bảng',
                              counts: _cachedSheetCounts,
                              selectedValue: _selectedSheet,
                              onSelected: (val) {
                                setState(() {
                                  _selectedSheet = val;
                                  _selectedMachine = null;
                                  _selectedSpeed = null;
                                  _selectedFiberType = null;
                                  _selectedYarnCount = null;
                                  _recomputeSheetScopeAndFacets();
                                  _recomputeSortedSheetEntries();
                                  _recomputeFilteredList();
                                });
                                _jumpToTop();
                              },
                            ),
                          ),
                        if (machineCounts.isNotEmpty)
                          _FilterDropdownPill(
                            key: const ValueKey('speed_filter_machine'),
                            label: _selectedMachine == null
                                ? 'Máy'
                                : 'Máy $_selectedMachine',
                            active: _selectedMachine != null,
                            icon: Icons.precision_manufacturing_outlined,
                            onTap: () => _pickOptionBottomSheet(
                              title: 'Lọc theo số máy',
                              counts: machineCounts,
                              selectedValue: _selectedMachine,
                              numericAsc: true,
                              labelFormatter: (m) => 'Máy $m',
                              onSelected: (val) {
                                setState(() {
                                  _selectedMachine = val;
                                  _recomputeFilteredList();
                                });
                                _jumpToTop();
                              },
                            ),
                          ),
                        if (speedCounts.isNotEmpty)
                          _FilterDropdownPill(
                            key: const ValueKey('speed_filter_speed'),
                            label: _selectedSpeed == null
                                ? 'Tốc độ'
                                : '$_selectedSpeed v/p',
                            active: _selectedSpeed != null,
                            icon: Icons.speed_rounded,
                            onTap: () => _pickOptionBottomSheet(
                              title: 'Lọc theo tốc độ',
                              counts: speedCounts,
                              selectedValue: _selectedSpeed,
                              numericDesc: true,
                              onSelected: (val) {
                                setState(() {
                                  _selectedSpeed = val;
                                  _recomputeFilteredList();
                                });
                                _jumpToTop();
                              },
                            ),
                          ),
                        if (fiberCounts.isNotEmpty)
                          _FilterDropdownPill(
                            key: const ValueKey('speed_filter_fiber'),
                            label: _selectedFiberType ?? 'JC/C',
                            active: _selectedFiberType != null,
                            icon: Icons.category_outlined,
                            onTap: () => _pickOptionBottomSheet(
                              title: 'Lọc theo loại sợi (JC/C)',
                              counts: fiberCounts,
                              selectedValue: _selectedFiberType,
                              onSelected: (val) {
                                setState(() {
                                  _selectedFiberType = val;
                                  _recomputeFilteredList();
                                });
                                _jumpToTop();
                              },
                            ),
                          ),
                        if (yarnCountCounts.isNotEmpty)
                          _FilterDropdownPill(
                            key: const ValueKey('speed_filter_count'),
                            label: _selectedYarnCount == null
                                ? 'Chỉ số'
                                : 'CS $_selectedYarnCount',
                            active: _selectedYarnCount != null,
                            icon: Icons.straighten_rounded,
                            onTap: () => _pickOptionBottomSheet(
                              title: 'Lọc theo chỉ số sợi',
                              counts: yarnCountCounts,
                              selectedValue: _selectedYarnCount,
                              numericAsc: true,
                              onSelected: (val) {
                                setState(() {
                                  _selectedYarnCount = val;
                                  _recomputeFilteredList();
                                });
                                _jumpToTop();
                              },
                            ),
                          ),
                        GestureDetector(
                          key: const ValueKey('speed_filter_latest_only'),
                          onTap: () {
                            setState(() {
                              _dedupeLatestPerMachine =
                                  !_dedupeLatestPerMachine;
                              _recomputeFilteredList();
                            });
                            _jumpToTop();
                          },
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 140),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              gradient: _dedupeLatestPerMachine
                                  ? AppTheme.speedGradient
                                  : null,
                              color: _dedupeLatestPerMachine
                                  ? null
                                  : (isDark
                                        ? const Color(0xFF1E2636)
                                        : Colors.white),
                              borderRadius: BorderRadius.circular(18),
                              border: _dedupeLatestPerMachine
                                  ? null
                                  : Border.all(
                                      color: isDark
                                          ? const Color(0xFF2E384D)
                                          : const Color(0xFFE0E5EF),
                                      width: 0.9,
                                    ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.auto_awesome_rounded,
                                  size: 13.5,
                                  color: _dedupeLatestPerMachine
                                      ? Colors.white
                                      : AppTheme.speedGradient.colors.first,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  'Mới nhất/máy',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: _dedupeLatestPerMachine
                                        ? Colors.white
                                        : (isDark
                                              ? const Color(0xFFE2E8F0)
                                              : const Color(0xFF2C3340)),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        if (_hasActiveFilters)
                          GestureDetector(
                            onTap: _clearAllFilters,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 6.5,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFD65A5A).withAlpha(24),
                                borderRadius: BorderRadius.circular(18),
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.filter_alt_off_rounded,
                                    size: 13.5,
                                    color: Color(0xFFD65A5A),
                                  ),
                                  SizedBox(width: 4),
                                  Text(
                                    'Xóa lọc',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: Color(0xFFD65A5A),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                Padding(
                  key: const ValueKey('speed_count_bar'),
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 5),
                  child: Row(
                    children: [
                      Expanded(
                        child: Wrap(
                          spacing: 6,
                          runSpacing: 2,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              'Hiển thị ${filtered.length} / ${_dataset.entries.length} mã',
                              style: theme.textTheme.bodySmall?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              '• ${_sortLabel(_sortMode)}',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: AppTheme.speedGradient.colors.first,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      GestureDetector(
                        key: const ValueKey('speed_view_toggle'),
                        onTap: () {
                          setState(() {
                            _isExcelTableView = !_isExcelTableView;
                          });
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: isDark
                                ? AppTheme.spec.darkTintSurface.withValues(
                                    alpha: 0.85,
                                  )
                                : Colors.white.withValues(alpha: 0.78),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: isDark
                                  ? const Color.fromRGBO(255, 255, 255, 0.14)
                                  : const Color.fromRGBO(255, 255, 255, 0.92),
                              width: 0.85,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                _isExcelTableView
                                    ? Icons.table_rows_rounded
                                    : Icons.view_agenda_outlined,
                                size: 13.5,
                                color: AppTheme.speedGradient.colors.first,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                _isExcelTableView ? 'Bảng Excel' : 'Thẻ',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: isDark
                                      ? const Color(0xFFDCE4F2)
                                      : const Color(0xFF334155),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  key: const ValueKey('speed_results_area'),
                  child: filtered.isEmpty
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.search_off_rounded,
                                  size: 44,
                                  color: theme.textTheme.bodySmall?.color,
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  'Không tìm thấy mã hàng phù hợp',
                                  style: theme.textTheme.titleMedium,
                                  textAlign: TextAlign.center,
                                ),
                                const SizedBox(height: 6),
                                TextButton.icon(
                                  onPressed: _clearAllFilters,
                                  icon: const Icon(Icons.refresh_rounded),
                                  label: const Text('Bỏ bộ lọc hiện tại'),
                                ),
                              ],
                            ),
                          ),
                        )
                      : _isExcelTableView
                      ? _buildExcelTable(
                          context: context,
                          filtered: filtered,
                          showSheetTag:
                              sheetNames.length > 1 && _selectedSheet == null,
                        )
                      : Scrollbar(
                          controller: _scrollController,
                          interactive: true,
                          child: ListView.separated(
                            controller: _scrollController,
                            padding: const EdgeInsets.fromLTRB(12, 4, 12, 108),
                            itemCount: filtered.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(height: 8),
                            itemBuilder: (context, index) {
                              final item = filtered[index];
                              return RepaintBoundary(
                                child: _SpeedEntryCard(
                                  entry: item,
                                  showSheetTag:
                                      sheetNames.length > 1 &&
                                      _selectedSheet == null,
                                  onTap: () => _openDetailSheet(item),
                                  onLongPress: () {
                                    if (item.productCode.isNotEmpty) {
                                      _copyText(item.productCode, 'mã hàng');
                                    }
                                  },
                                ),
                              );
                            },
                          ),
                        ),
                ),
              ],
            ),
    );
  }

  Widget _buildExcelTable({
    required BuildContext context,
    required List<SpeedEntry> filtered,
    required bool showSheetTag,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final spec = AppTheme.spec;
    final borderColor = isDark
        ? const Color.fromRGBO(255, 255, 255, 0.13)
        : Theme.of(context).colorScheme.outlineVariant;
    final frameBg = isDark
        ? spec.darkTintSurface.withValues(alpha: 0.78)
        : Colors.white.withValues(alpha: 0.78);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: frameBg,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
          border: Border.all(color: borderColor, width: 1.0),
        ),
        child: ClipRRect(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
          child: Column(
            children: [
              _ExcelTableHeaderRow(borderColor: borderColor, isDark: isDark),
              Expanded(
                child: Scrollbar(
                  controller: _scrollController,
                  interactive: true,
                  child: ListView.builder(
                    controller: _scrollController,
                    scrollCacheExtent: const ScrollCacheExtent.pixels(600),
                    padding: const EdgeInsets.only(bottom: 104),
                    itemCount: filtered.length,
                    itemBuilder: (context, index) {
                      final entry = filtered[index];
                      return RepaintBoundary(
                        child: _ExcelTableDataRow(
                          entry: entry,
                          isEven: index.isEven,
                          isDark: isDark,
                          borderColor: borderColor,
                          showSheetTag: showSheetTag,
                          onTap: () => _openDetailSheet(entry),
                          onLongPress: () {
                            if (entry.productCode.isNotEmpty) {
                              _copyText(entry.productCode, 'mã hàng');
                            }
                          },
                        ),
                      );
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _sortLabel(_SpeedSortMode mode) {
    switch (mode) {
      case _SpeedSortMode.newestFirst:
        return 'Mới → cũ';
      case _SpeedSortMode.excelOrder:
        return 'Theo Excel';
      case _SpeedSortMode.speedDesc:
        return 'Tốc độ ↓';
      case _SpeedSortMode.machineAsc:
        return 'Máy ↑';
      case _SpeedSortMode.codeAsc:
        return 'Mã A–Z';
    }
  }

  Widget _buildEmptyState(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(22, 16, 22, 108),
        child: Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1A202E) : Colors.white,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: isDark ? const Color(0xFF2B3447) : const Color(0xFFE5E9F2),
              width: 0.9,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withAlpha(isDark ? 40 : 12),
                blurRadius: 16,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  gradient: AppTheme.speedGradient,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Icon(
                  Icons.speed_rounded,
                  color: Colors.white,
                  size: 32,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Bảng tốc độ mã hàng',
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                'Chọn file Excel (.xlsx) tốc độ các mã hàng để lưu trực tiếp vào máy. Hiển thị gọn dạng bảng Excel, hỗ trợ lọc nhanh và tìm kiếm mượt mà.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.textTheme.bodySmall?.color,
                  height: 1.45,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 20),
              GradientPillButton(
                label: 'Chọn file Excel (.xlsx)',
                icon: Icons.upload_file_rounded,
                gradient: AppTheme.speedGradient,
                onPressed: _isImporting ? null : _importFromExcel,
              ),
              const SizedBox(height: 8),
              TextButton.icon(
                onPressed: () => _openEditModal(null),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Hoặc tự thêm từng dòng'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Dòng tiêu đề cố định kiểu Excel (vừa khít chiều rộng điện thoại, không cần lướt ngang).
