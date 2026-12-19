import 'package:material_ui/material_ui.dart';

import '../models/formula_definition.dart';
import '../services/ai_chat_storage.dart';
import '../services/calculation_history_storage.dart';
import '../services/note_storage.dart';
import '../services/speed_storage.dart';
import '../services/technology_storage.dart';
import '../widgets/backup_restore_sheet.dart';
import '../widgets/floating_ai_chat_bubble.dart';
import '../widgets/modern_controls.dart';
import 'ai_chat_screen.dart';
import 'formula_screen.dart';
import 'menu_screen.dart';
import 'notes_screen.dart';
import 'speed_table_screen.dart';
import 'technology_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final GlobalKey<FormulaScreenState> _formulaScreenKey =
      GlobalKey<FormulaScreenState>();
  final GlobalKey<TechnologyScreenState> _techScreenKey =
      GlobalKey<TechnologyScreenState>();
  final GlobalKey<NotesScreenState> _notesScreenKey =
      GlobalKey<NotesScreenState>();
  final GlobalKey<SpeedTableScreenState> _speedScreenKey =
      GlobalKey<SpeedTableScreenState>();

  int _selectedIndex = 0;
  String _selectedFormulaId = FormulaDefinition.yarnFactorId;
  int _technologyCount = 0;
  int _noteCount = 0;
  int _speedCount = 0;
  int _aiChatCount = 0;
  int _calcCount = 0;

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
        _aiChatCount = aiSessions.length;
        _calcCount = calcItems.length;
      });
    } catch (_) {
      // Bỏ qua trong môi trường test chưa có storage channel
    }
  }

  void _selectTab(int index) {
    if (_selectedIndex == index) return;
    setState(() {
      _selectedIndex = index;
    });
    if (index == 0) {
      _refreshCounts();
    }
  }

  void _openSpecificFormula(String formulaId) {
    setState(() {
      _selectedFormulaId = formulaId;
      _selectedIndex = 1;
    });
  }

  void _quickCaptureTechnology() {
    setState(() {
      _selectedIndex = 2;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _techScreenKey.currentState?.openQuickCameraCapture();
    });
  }

  void _openBackupRestore() {
    showBackupRestoreModal(
      context,
      techCount: _technologyCount,
      noteCount: _noteCount,
      speedCount: _speedCount,
      aiChatCount: _aiChatCount,
      calcCount: _calcCount,
      onRestored: () {
        _refreshCounts();
        _formulaScreenKey.currentState?.reloadHistory();
        _techScreenKey.currentState?.reloadData();
        _notesScreenKey.currentState?.reloadData();
        _speedScreenKey.currentState?.reloadData();
      },
    );
  }

  Future<void> _openAiChat() async {
    await Navigator.of(context).push(
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 260),
        reverseTransitionDuration: const Duration(milliseconds: 220),
        pageBuilder: (_, __, ___) => const AiChatScreen(),
        transitionsBuilder: (_, animation, __, child) {
          final curved = CurvedAnimation(
            parent: animation,
            curve: Curves.easeOutCubic,
            reverseCurve: Curves.easeInCubic,
          );
          return SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0.08, 0),
              end: Offset.zero,
            ).animate(curved),
            child: FadeTransition(opacity: curved, child: child),
          );
        },
      ),
    );
    _refreshCounts();
  }

  @override
  Widget build(BuildContext context) {
    final padding = MediaQuery.of(context).padding;
    final pages = <Widget>[
      MenuScreen(
        technologyCount: _technologyCount,
        noteCount: _noteCount,
        speedCount: _speedCount,
        onSelectFormula: _openSpecificFormula,
        onOpenFormulas: () => _selectTab(1),
        onOpenTechnologies: () => _selectTab(2),
        onQuickCaptureTech: _quickCaptureTechnology,
        onOpenNotes: () => _selectTab(3),
        onOpenSpeedTable: () => _selectTab(4),
        onOpenBackup: _openBackupRestore,
      ),
      FormulaScreen(
        key: _formulaScreenKey,
        selectedFormulaId: _selectedFormulaId,
        onSelectFormula: (id) {
          setState(() {
            _selectedFormulaId = id;
          });
        },
      ),
      TechnologyScreen(
        key: _techScreenKey,
        onDataChanged: _refreshCounts,
      ),
      NotesScreen(
        key: _notesScreenKey,
        onDataChanged: _refreshCounts,
      ),
      SpeedTableScreen(
        key: _speedScreenKey,
        onDataChanged: _refreshCounts,
      ),
    ];

    return AdaptivePhoneFrame(
      child: AmbientBackdrop(
        child: Scaffold(
          backgroundColor: Colors.transparent,
          extendBody: true,
          body: LayoutBuilder(
            builder: (context, constraints) {
              return Stack(
                children: [
                  // Giữ nguyên state & Offstage của các tab ẩn, chuyển mượt tab mới
                  TweenAnimationBuilder<double>(
                    key: ValueKey(_selectedIndex),
                    tween: Tween(begin: 0.0, end: 1.0),
                    duration: const Duration(milliseconds: 200),
                    curve: Curves.easeOutCubic,
                    builder: (context, value, child) {
                      return Opacity(
                        opacity: 0.35 + 0.65 * value,
                        child: Transform.translate(
                          offset: Offset(0, 6 * (1 - value)),
                          child: child,
                        ),
                      );
                    },
                    child: IndexedStack(
                      index: _selectedIndex,
                      children: pages,
                    ),
                  ),
                  FloatingAiChatBubbleLayer(
                    bounds: constraints.biggest,
                    topInset: padding.top,
                    bottomInset: padding.bottom,
                    chatCount: _aiChatCount,
                    onTap: _openAiChat,
                  ),
                ],
              );
            },
          ),
          bottomNavigationBar: IosBottomDock(
            selectedIndex: _selectedIndex,
            onSelect: _selectTab,
          ),
        ),
      ),
    );
  }
}
