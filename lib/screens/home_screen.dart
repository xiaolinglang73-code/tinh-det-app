import 'package:material_ui/material_ui.dart';

import '../models/formula_definition.dart';
import '../services/note_storage.dart';
import '../services/technology_storage.dart';
import '../widgets/modern_controls.dart';
import 'formula_screen.dart';
import 'menu_screen.dart';
import 'notes_screen.dart';
import 'technology_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final GlobalKey<TechnologyScreenState> _techScreenKey =
      GlobalKey<TechnologyScreenState>();

  int _selectedIndex = 0;
  String _selectedFormulaId = FormulaDefinition.yarnFactorId;
  int _technologyCount = 0;
  int _noteCount = 0;

  @override
  void initState() {
    super.initState();
    _refreshCounts();
  }

  Future<void> _refreshCounts() async {
    try {
      final results = await Future.wait([
        TechnologyStorage.instance.loadAll(),
        NoteStorage.instance.loadAll(),
      ]);
      if (!mounted) return;
      setState(() {
        _technologyCount = results[0].length;
        _noteCount = results[1].length;
      });
    } catch (_) {
      // Bỏ qua trong môi trường test chưa có storage channel
    }
  }

  void _selectTab(int index) {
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

  @override
  Widget build(BuildContext context) {
    return AdaptivePhoneFrame(
      child: AmbientBackdrop(
        child: Scaffold(
          backgroundColor: Colors.transparent,
          extendBody: true,
          body: IndexedStack(
            index: _selectedIndex,
            children: [
              MenuScreen(
                technologyCount: _technologyCount,
                noteCount: _noteCount,
                onSelectFormula: _openSpecificFormula,
                onOpenFormulas: () => _selectTab(1),
                onOpenTechnologies: () => _selectTab(2),
                onQuickCaptureTech: _quickCaptureTechnology,
                onOpenNotes: () => _selectTab(3),
              ),
              FormulaScreen(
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
              NotesScreen(onDataChanged: _refreshCounts),
            ],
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
