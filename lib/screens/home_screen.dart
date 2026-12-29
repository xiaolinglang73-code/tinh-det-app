import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../models/ai_chat_message.dart';
import '../models/calculation_history.dart';
import '../models/formula_definition.dart';
import '../services/ai_chat_storage.dart';
import '../services/calculation_history_storage.dart';
import '../services/drive_sync.dart';
import '../services/note_storage.dart';
import '../services/speed_storage.dart';
import '../services/technology_storage.dart';
import '../widgets/backup_restore_sheet.dart';
import '../widgets/drive_sync_sheet.dart';
import '../widgets/modern_controls.dart';
import '../widgets/motion.dart';
import 'ai_chat_screen.dart';
import 'clearer_tech_screen.dart';
import 'formula_screen.dart';
import 'menu_screen.dart';
import 'notebook_screen.dart';
import 'speed_table_screen.dart';
import '../widgets/vivid.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  final GlobalKey<FormulaScreenState> _formulaScreenKey =
      GlobalKey<FormulaScreenState>();
  final GlobalKey<AiChatScreenState> _aiScreenKey =
      GlobalKey<AiChatScreenState>();
  final GlobalKey<ClearerTechScreenState> _clearerKey =
      GlobalKey<ClearerTechScreenState>();
  final GlobalKey<NotebookScreenState> _notebookKey =
      GlobalKey<NotebookScreenState>();
  final GlobalKey<SpeedTableScreenState> _speedScreenKey =
      GlobalKey<SpeedTableScreenState>();

  Timer? _syncTimer;
  int _selectedIndex = 0;
  String _selectedFormulaId = FormulaDefinition.yarnFactorId;
  int _technologyCount = 0;
  int _noteCount = 0;
  int _speedCount = 0;
  List<AiChatSession> _sessions = const [];
  List<CalculationHistoryItem> _history = const [];

  /// Tab Kiểm máy chỉ dựng khi mở lần đầu để app khởi động nhanh.
  bool _aiOpened = false;

  /// Kho công nghệ Excel lớn nên cũng chỉ đọc khi mở lần đầu.
  bool _clearerOpened = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refreshCounts();
    _autoSync();
    // App để mở cả ca thì cứ 5 phút xem file trên Drive một lần.
    _syncTimer = Timer.periodic(
      const Duration(minutes: 5),
      (_) => _autoSync(),
    );
  }

  @override
  void dispose() {
    _syncTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _autoSync();
  }

  /// Lấy công nghệ và bảng tốc độ mới từ Google Drive, mục nào đã nối link.
  Future<void> _autoSync() async {
    // Lần lượt từng file để nếu cần hỏi thì không chồng hai hộp thoại.
    final updated = <String>[];
    for (final (sync, reload) in [
      (DriveSync.tech, () async => _clearerKey.currentState?.reloadData()),
      (DriveSync.speed, () async => _speedScreenKey.currentState?.reloadData()),
    ]) {
      final result = await sync.autoSync(
        onShrinking: (lines) async =>
            mounted && await confirmFewerRows(context, lines),
      );
      if (!mounted) return;
      if (result?.status != DriveSyncStatus.updated) continue;
      updated.add('${result!.count} ${sync.unit}');
      await reload();
      if (!mounted) return;
    }
    if (updated.isEmpty) return;
    _refreshCounts();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        content: Text(
          'Đã cập nhật ${updated.join(' và ')} từ Google Drive.',
        ),
      ),
    );
  }

  Future<void> _refreshCounts() async {
    // Mục nào lỗi thì giữ số cũ của mục đó, các mục khác vẫn cập nhật.
    Future<T?> attempt<T>(Future<T> Function() load) async {
      try {
        return await load();
      } catch (_) {
        return null;
      }
    }

    // Câu tóm tắt đầu trang cần có trước, không chờ bảng tốc độ lớn.
    Future<List<AiChatSession>?> loadSessions() async {
      final sessions = await attempt(AiChatStorage.instance.loadAllSessions);
      if (mounted && sessions != null) setState(() => _sessions = sessions);
      return sessions;
    }

    final (techs, notes, speed, sessions, history) = await (
      attempt(TechnologyStorage.instance.loadAll),
      attempt(NoteStorage.instance.loadAll),
      attempt(SpeedStorage.instance.loadDataset),
      loadSessions(),
      attempt(CalculationHistoryStorage.instance.loadAll),
    ).wait;
    if (!mounted) return;
    setState(() {
      _technologyCount = techs?.length ?? _technologyCount;
      _noteCount = notes?.length ?? _noteCount;
      _speedCount = speed?.entries.length ?? _speedCount;
      _sessions = sessions ?? _sessions;
      _history = history ?? _history;
    });
  }

  static const int _homeTab = 0;
  static const int _formulaTab = 1;
  static const int _aiTab = 2;
  static const int _clearerTab = 3;
  static const int _speedTab = 5;

  void _selectTab(int index) {
    if (_selectedIndex == index) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _selectedIndex = index;
      if (index == _aiTab) _aiOpened = true;
      if (index == _clearerTab) _clearerOpened = true;
    });
    if (index == _homeTab) _refreshCounts();
    if (index == _aiTab) _aiScreenKey.currentState?.reloadData();
  }

  void _openSpecificFormula(String formulaId) {
    setState(() => _selectedFormulaId = formulaId);
    _selectTab(_formulaTab);
  }

  void _openAllFormulas() {
    _selectTab(_formulaTab);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _formulaScreenKey.currentState?.openFormulaPicker();
    });
  }

  void _openTodayChecks(AiSessionVerdict verdict) {
    final hasAny = ShiftSummary.of(_sessions, DateTime.now())
        .checks
        .any((c) => c.verdict == verdict);
    _selectTab(_aiTab);
    if (!hasAny) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _aiScreenKey.currentState?.openTodayHistory(verdict);
    });
  }

  void _searchSpeedTable() {
    _selectTab(_speedTab);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _speedScreenKey.currentState?.focusSearch();
    });
  }

  void _openBackupRestore() {
    showBackupRestoreModal(
      context,
      techCount: _technologyCount,
      noteCount: _noteCount,
      speedCount: _speedCount,
      aiChatCount: _sessions.length,
      calcCount: _history.length,
      onRestored: () {
        _refreshCounts();
        _formulaScreenKey.currentState?.reloadHistory();
        _notebookKey.currentState?.reloadData();
        _aiScreenKey.currentState?.reloadData();
        _clearerKey.currentState?.reloadData();
        _speedScreenKey.currentState?.reloadData();
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final pages = <Widget>[
      MenuScreen(
        sessions: _sessions,
        history: _history,
        onSelectFormula: _openSpecificFormula,
        onOpenAllFormulas: _openAllFormulas,
        onOpenChecks: _openTodayChecks,
        onSearchSpeed: _searchSpeedTable,
        onStartCheck: () => _selectTab(_aiTab),
        onOpenTechnologies: () => _selectTab(_clearerTab),
        speedCount: _speedCount,
        onOpenBackup: _openBackupRestore,
      ),
      FormulaScreen(
        key: _formulaScreenKey,
        selectedFormulaId: _selectedFormulaId,
        onSelectFormula: (id) => setState(() => _selectedFormulaId = id),
      ),
      if (_aiOpened)
        AiChatScreen(key: _aiScreenKey, embedded: true)
      else
        const SizedBox.shrink(),
      if (_clearerOpened)
        SectionScope(
          section: AppSection.technology,
          child: ClearerTechScreen(key: _clearerKey),
        )
      else
        const SizedBox.shrink(),
      SectionScope(
        section: AppSection.notebook,
        child: NotebookScreen(
          key: _notebookKey,
          onDataChanged: _refreshCounts,
        ),
      ),
      SectionScope(
        section: AppSection.speed,
        child: SpeedTableScreen(
          key: _speedScreenKey,
          onDataChanged: _refreshCounts,
        ),
      ),
    ];
    // Bàn phím mở thì cất thanh dưới, nhường chỗ cho ô nhập.
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;

    // Nút quay lại của Android: đang ở tab khác thì về Trang chủ trước, không
    // thoát app ngay.
    return PopScope<Object?>(
      canPop: _selectedIndex == _homeTab,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _selectTab(_homeTab);
      },
      child: AdaptivePhoneFrame(
        child: AmbientBackdrop(
          child: Scaffold(
            backgroundColor: Colors.transparent,
            body: TabSwitchMotion(
              index: _selectedIndex,
              child: IndexedStack(
                index: _selectedIndex,
                children: [
                  // Tab đang ẩn thì dừng mọi chuyển động.
                  for (final (i, page) in pages.indexed)
                    TickerMode(enabled: i == _selectedIndex, child: page),
                ],
              ),
            ),
            extendBody: true,
            bottomNavigationBar: keyboardOpen
                ? null
                : IosBottomDock(
                    selectedIndex: _selectedIndex,
                    onSelect: _selectTab,
                  ),
          ),
        ),
      ),
    );
  }
}
