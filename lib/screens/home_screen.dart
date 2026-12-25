import 'package:material_ui/material_ui.dart';

import '../models/ai_chat_message.dart';
import '../models/calculation_history.dart';
import '../models/formula_definition.dart';
import '../services/ai_chat_storage.dart';
import '../services/calculation_history_storage.dart';
import '../services/note_storage.dart';
import '../services/speed_storage.dart';
import '../services/technology_storage.dart';
import '../widgets/backup_restore_sheet.dart';
import '../widgets/modern_controls.dart';
import 'ai_chat_screen.dart';
import 'formula_screen.dart';
import 'menu_screen.dart';
import 'notebook_screen.dart';
import 'speed_table_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final GlobalKey<FormulaScreenState> _formulaScreenKey =
      GlobalKey<FormulaScreenState>();
  final GlobalKey<AiChatScreenState> _aiScreenKey =
      GlobalKey<AiChatScreenState>();
  final GlobalKey<NotebookScreenState> _notebookKey =
      GlobalKey<NotebookScreenState>();
  final GlobalKey<SpeedTableScreenState> _speedScreenKey =
      GlobalKey<SpeedTableScreenState>();

  int _selectedIndex = 0;
  String _selectedFormulaId = FormulaDefinition.yarnFactorId;
  int _technologyCount = 0;
  int _noteCount = 0;
  int _speedCount = 0;
  List<AiChatSession> _sessions = const [];
  List<CalculationHistoryItem> _history = const [];

  /// Tab Kiểm máy chỉ dựng khi mở lần đầu để app khởi động nhanh.
  bool _aiOpened = false;

  @override
  void initState() {
    super.initState();
    _refreshCounts();
  }

  Future<void> _refreshCounts() async {
    try {
      final techFuture = TechnologyStorage.instance.loadAll();
      final noteFuture = NoteStorage.instance.loadAll();
      final speedFuture = SpeedStorage.instance.loadDataset();
      final aiChatFuture = AiChatStorage.instance.loadAllSessions();
      final calcFuture = CalculationHistoryStorage.instance.loadAll();
      final techs = await techFuture;
      final notes = await noteFuture;
      final speedDataset = await speedFuture;
      final aiSessions = await aiChatFuture;
      final calcItems = await calcFuture;
      if (!mounted) return;
      setState(() {
        _technologyCount = techs.length;
        _noteCount = notes.length;
        _speedCount = speedDataset.entries.length;
        _sessions = aiSessions;
        _history = calcItems;
      });
    } catch (_) {
      // Bỏ qua trong môi trường test chưa có storage channel
    }
  }

  static const int _homeTab = 0;
  static const int _formulaTab = 1;
  static const int _aiTab = 2;
  static const int _speedTab = 4;

  void _selectTab(int index) {
    if (_selectedIndex == index) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _selectedIndex = index;
      if (index == _aiTab) _aiOpened = true;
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
        onOpenAi: () => _selectTab(_aiTab),
        onSearchSpeed: _searchSpeedTable,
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
      NotebookScreen(key: _notebookKey, onDataChanged: _refreshCounts),
      SpeedTableScreen(key: _speedScreenKey, onDataChanged: _refreshCounts),
    ];

    return AdaptivePhoneFrame(
      child: AmbientBackdrop(
        child: Scaffold(
          backgroundColor: Colors.transparent,
          body: IndexedStack(index: _selectedIndex, children: pages),
          bottomNavigationBar: IosBottomDock(
            selectedIndex: _selectedIndex,
            onSelect: _selectTab,
          ),
        ),
      ),
    );
  }
}
