import 'dart:convert';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../theme/app_theme.dart';

/// Lưu cấu hình giao diện Sáng / Tối & Bảng màu Liquid Glass offline trên thiết bị.
class AppPreferencesStorage {
  AppPreferencesStorage._();

  static final AppPreferencesStorage instance = AppPreferencesStorage._();

  static const String _fileName = 'app_preferences.json';

  final ValueNotifier<ThemeMode> themeModeNotifier = ValueNotifier(
    ThemeMode.system,
  );
  final ValueNotifier<AppColorPalette> paletteNotifier = ValueNotifier(
    AppColorPalette.arcticMint,
  );

  Directory? _cachedBaseDir;
  bool _loaded = false;
  bool _useMemoryStore = false;

  @visibleForTesting
  void setBaseDirForTest(Directory? dir) {
    _cachedBaseDir = dir;
    _loaded = false;
  }

  @visibleForTesting
  void setMemoryStoreForTest({
    bool enabled = true,
    ThemeMode initial = ThemeMode.system,
    AppColorPalette initialPalette = AppColorPalette.arcticMint,
  }) {
    _useMemoryStore = enabled;
    _loaded = enabled;
    themeModeNotifier.value = initial;
    paletteNotifier.value = initialPalette;
    AppTheme.currentPalette = initialPalette;
  }

  Future<File> _getFile() async {
    _cachedBaseDir ??= await getApplicationDocumentsDirectory();
    return File(p.join(_cachedBaseDir!.path, _fileName));
  }

  Future<void> load() async {
    if (_loaded || _useMemoryStore) return;
    _loaded = true;
    try {
      final file = await _getFile();
      if (!await file.exists()) return;
      final raw = await file.readAsString();
      if (raw.trim().isEmpty) return;
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return;
      final modeName = decoded['themeMode']?.toString() ?? '';
      themeModeNotifier.value = _parseThemeMode(modeName);
      final paletteRaw = decoded['colorPalette']?.toString();
      final parsedPalette = AppColorPalette.fromRaw(paletteRaw);
      paletteNotifier.value = parsedPalette;
      AppTheme.currentPalette = parsedPalette;
    } catch (_) {
      // Bỏ qua trong môi trường test chưa cấu hình path_provider
    }
  }

  Future<void> _persist() async {
    if (_useMemoryStore) return;
    try {
      final file = await _getFile();
      await file.writeAsString(
        jsonEncode({
          'themeMode': themeModeNotifier.value.name,
          'colorPalette': paletteNotifier.value.name,
        }),
        flush: true,
      );
    } catch (_) {}
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    themeModeNotifier.value = mode;
    await _persist();
  }

  Future<ThemeMode> cycleThemeMode() async {
    final current = themeModeNotifier.value;
    final next = switch (current) {
      ThemeMode.system => ThemeMode.light,
      ThemeMode.light => ThemeMode.dark,
      ThemeMode.dark => ThemeMode.system,
    };
    await setThemeMode(next);
    return next;
  }

  Future<void> setPalette(AppColorPalette palette) async {
    AppTheme.currentPalette = palette;
    paletteNotifier.value = palette;
    await _persist();
  }

  static ThemeMode _parseThemeMode(String raw) {
    for (final mode in ThemeMode.values) {
      if (mode.name == raw) return mode;
    }
    return ThemeMode.system;
  }
}
