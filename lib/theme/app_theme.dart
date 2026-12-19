import 'package:material_ui/material_ui.dart';

/// 4 bộ tông màu iOS 26 Liquid Glass lấy trực tiếp từ hệ màu Apple HIG chuẩn.
enum AppColorPalette {
  arcticMint,
  emeraldFrost,
  auroraLavender,
  sunsetCopper;

  String get displayName {
    switch (this) {
      case AppColorPalette.arcticMint:
        return 'Bạc Hà & Lục Lam';
      case AppColorPalette.emeraldFrost:
        return 'Ngọc Lục Bảo';
      case AppColorPalette.auroraLavender:
        return 'Tím Pha Lê';
      case AppColorPalette.sunsetCopper:
        return 'Hổ Phách & San Hô';
    }
  }

  String get subtitle {
    switch (this) {
      case AppColorPalette.arcticMint:
        return 'iOS System Blue & Aqua • Chuẩn Liquid Glass';
      case AppColorPalette.emeraldFrost:
        return 'iOS Mint & Emerald • Sáng trong, dịu mắt';
      case AppColorPalette.auroraLavender:
        return 'iOS Indigo & Pink • Spatial Glass sang trọng';
      case AppColorPalette.sunsetCopper:
        return 'iOS Orange & Coral • Nổi bật, giàu năng lượng';
    }
  }

  IconData get icon {
    switch (this) {
      case AppColorPalette.arcticMint:
        return Icons.water_drop_rounded;
      case AppColorPalette.emeraldFrost:
        return Icons.eco_rounded;
      case AppColorPalette.auroraLavender:
        return Icons.blur_on_rounded;
      case AppColorPalette.sunsetCopper:
        return Icons.wb_sunny_rounded;
    }
  }

  static AppColorPalette fromRaw(String? raw) {
    for (final p in AppColorPalette.values) {
      if (p.name == raw) return p;
    }
    return AppColorPalette.arcticMint;
  }
}

/// Bộ token màu chuẩn Apple iOS (System Blue, Cyan, Mint, Indigo, Pink, Orange, Green).
class AppPaletteSpec {
  final Color primary;
  final Color primaryDark;
  final Color secondary;
  final Color secondaryDark;
  final Color accentTeal;
  final Color indigoDeep;
  final Color violetAccent;
  final Color pinkAccent;
  final Color amberAccent;
  final Color orangeAccent;
  final Color emeraldAccent;

  final Color lightScaffoldBg;
  final Color darkScaffoldBg;
  final Color lightTintSurface;
  final Color darkTintSurface;

  final List<Color> lightOrbs;
  final List<Color> darkOrbs;

  final LinearGradient brandGradient;
  final LinearGradient heroGradient;
  final LinearGradient formulaGradient;
  final LinearGradient moistureGradient;
  final LinearGradient dryWeightGradient;
  final LinearGradient deviationGradient;
  final LinearGradient cvbGradient;
  final LinearGradient pulleyGradient;
  final LinearGradient reworkGradient;
  final LinearGradient techGradient;
  final LinearGradient noteGradient;
  final LinearGradient speedGradient;
  final LinearGradient aiGradient;

  const AppPaletteSpec({
    required this.primary,
    required this.primaryDark,
    required this.secondary,
    required this.secondaryDark,
    required this.accentTeal,
    required this.indigoDeep,
    required this.violetAccent,
    required this.pinkAccent,
    required this.amberAccent,
    required this.orangeAccent,
    required this.emeraldAccent,
    required this.lightScaffoldBg,
    required this.darkScaffoldBg,
    required this.lightTintSurface,
    required this.darkTintSurface,
    required this.lightOrbs,
    required this.darkOrbs,
    required this.brandGradient,
    required this.heroGradient,
    required this.formulaGradient,
    required this.moistureGradient,
    required this.dryWeightGradient,
    required this.deviationGradient,
    required this.cvbGradient,
    required this.pulleyGradient,
    required this.reworkGradient,
    required this.techGradient,
    required this.noteGradient,
    required this.speedGradient,
    required this.aiGradient,
  });
}

/// Hệ thống thiết kế Liquid Glass chuyên nghiệp theo ngôn ngữ Apple iOS 26.
class AppTheme {
  static AppColorPalette currentPalette = AppColorPalette.arcticMint;

  // Màu chữ chuẩn Apple HIG (Label / Secondary Label)
  static const Color iosLabelLight = Color(0xFF000000);
  static const Color iosSecondaryLabelLight = Color(0xFF636366);
  static const Color iosLabelDark = Color(0xFFFFFFFF);
  static const Color iosSecondaryLabelDark = Color(0xFFAEAEB2);

  // Bảng màu mặc định: iOS 26 System Blue (#007AFF), System Cyan (#32ADE6) & Mint (#00C7BE)
  static const AppPaletteSpec _arcticMint = AppPaletteSpec(
    primary: Color(0xFF007AFF), // iOS System Blue
    primaryDark: Color(0xFF0A84FF), // iOS Dark Blue
    secondary: Color(0xFF32ADE6), // iOS System Cyan
    secondaryDark: Color(0xFF64D2FF), // iOS Dark Cyan
    accentTeal: Color(0xFF00C7BE), // iOS System Mint
    indigoDeep: Color(0xFF5856D6), // iOS System Indigo
    violetAccent: Color(0xFF5856D6), // iOS System Indigo
    pinkAccent: Color(0xFFFF2D55), // iOS System Pink
    amberAccent: Color(0xFFFFCC00), // iOS System Yellow
    orangeAccent: Color(0xFFFF9500), // iOS System Orange
    emeraldAccent: Color(0xFF34C759), // iOS System Green
    lightScaffoldBg: Color(0xFFF2F6FC),
    darkScaffoldBg: Color(0xFF030508),
    lightTintSurface: Color(0xFFE5F1FF),
    darkTintSurface: Color(0xFF141820),
    lightOrbs: [
      Color(0xFF007AFF), // iOS Blue glow
      Color(0xFF32ADE6), // iOS Cyan glow
      Color(0xFF5856D6), // iOS Indigo depth
    ],
    darkOrbs: [
      Color(0xFF0A84FF),
      Color(0xFF00C7BE),
      Color(0xFF5E5CE6),
    ],
    brandGradient: LinearGradient(
      colors: [Color(0xFF007AFF), Color(0xFF32ADE6)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    heroGradient: LinearGradient(
      colors: [Color(0xFF0062E6), Color(0xFF0099F7), Color(0xFF32ADE6)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    formulaGradient: LinearGradient(
      colors: [Color(0xFF007AFF), Color(0xFF32ADE6)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    moistureGradient: LinearGradient(
      colors: [Color(0xFF00C7BE), Color(0xFF30D158)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    dryWeightGradient: LinearGradient(
      colors: [Color(0xFF5856D6), Color(0xFF007AFF)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    deviationGradient: LinearGradient(
      colors: [Color(0xFFFF2D55), Color(0xFFFF6482)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    cvbGradient: LinearGradient(
      colors: [Color(0xFFAF52DE), Color(0xFF5856D6)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    pulleyGradient: LinearGradient(
      colors: [Color(0xFF30B0C7), Color(0xFF007AFF)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    reworkGradient: LinearGradient(
      colors: [Color(0xFFFF9500), Color(0xFFFF5E3A)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    techGradient: LinearGradient(
      colors: [Color(0xFF5856D6), Color(0xFF0A84FF)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    noteGradient: LinearGradient(
      colors: [Color(0xFFFF9500), Color(0xFFFFB340)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    speedGradient: LinearGradient(
      colors: [Color(0xFF00C7BE), Color(0xFF007AFF)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    aiGradient: LinearGradient(
      colors: [Color(0xFF007AFF), Color(0xFF5856D6)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
  );

  // iOS Mint & Green (#34C759 + #00C7BE)
  static const AppPaletteSpec _emeraldFrost = AppPaletteSpec(
    primary: Color(0xFF00A878),
    primaryDark: Color(0xFF30D158),
    secondary: Color(0xFF00C7BE),
    secondaryDark: Color(0xFF63E6E2),
    accentTeal: Color(0xFF34C759),
    indigoDeep: Color(0xFF007AFF),
    violetAccent: Color(0xFF00C7BE),
    pinkAccent: Color(0xFFFF2D55),
    amberAccent: Color(0xFFFFCC00),
    orangeAccent: Color(0xFFFF9500),
    emeraldAccent: Color(0xFF34C759),
    lightScaffoldBg: Color(0xFFF1F8F5),
    darkScaffoldBg: Color(0xFF040806),
    lightTintSurface: Color(0xFFE2F5EE),
    darkTintSurface: Color(0xFF111C17),
    lightOrbs: [
      Color(0xFF34C759),
      Color(0xFF00C7BE),
      Color(0xFF32ADE6),
    ],
    darkOrbs: [
      Color(0xFF30D158),
      Color(0xFF00C7BE),
      Color(0xFF0A84FF),
    ],
    brandGradient: LinearGradient(
      colors: [Color(0xFF00A878), Color(0xFF00C7BE)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    heroGradient: LinearGradient(
      colors: [Color(0xFF00916E), Color(0xFF00C7BE)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    formulaGradient: LinearGradient(
      colors: [Color(0xFF00A878), Color(0xFF34C759)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    moistureGradient: LinearGradient(
      colors: [Color(0xFF00C7BE), Color(0xFF32ADE6)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    dryWeightGradient: LinearGradient(
      colors: [Color(0xFF007AFF), Color(0xFF00C7BE)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    deviationGradient: LinearGradient(
      colors: [Color(0xFFFF2D55), Color(0xFFFF6482)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    cvbGradient: LinearGradient(
      colors: [Color(0xFF5856D6), Color(0xFF32ADE6)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    pulleyGradient: LinearGradient(
      colors: [Color(0xFF30B0C7), Color(0xFF34C759)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    reworkGradient: LinearGradient(
      colors: [Color(0xFFFF9500), Color(0xFFFF6B00)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    techGradient: LinearGradient(
      colors: [Color(0xFF00C7BE), Color(0xFF007AFF)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    noteGradient: LinearGradient(
      colors: [Color(0xFFFF9500), Color(0xFFFFB340)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    speedGradient: LinearGradient(
      colors: [Color(0xFF34C759), Color(0xFF00C7BE)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    aiGradient: LinearGradient(
      colors: [Color(0xFF00C7BE), Color(0xFF007AFF)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
  );

  // iOS Indigo, Spatial Purple & Pink (#5856D6 + #AF52DE + #FF2D55)
  static const AppPaletteSpec _auroraLavender = AppPaletteSpec(
    primary: Color(0xFF5856D6), // iOS System Indigo
    primaryDark: Color(0xFF7D7AFF),
    secondary: Color(0xFFAF52DE), // iOS System Purple
    secondaryDark: Color(0xFFDA8FFF),
    accentTeal: Color(0xFF007AFF),
    indigoDeep: Color(0xFF5856D6),
    violetAccent: Color(0xFFAF52DE),
    pinkAccent: Color(0xFFFF2D55),
    amberAccent: Color(0xFFFFCC00),
    orangeAccent: Color(0xFFFF9500),
    emeraldAccent: Color(0xFF34C759),
    lightScaffoldBg: Color(0xFFF5F3FC),
    darkScaffoldBg: Color(0xFF06050B),
    lightTintSurface: Color(0xFFECE9FB),
    darkTintSurface: Color(0xFF171422),
    lightOrbs: [
      Color(0xFF5856D6),
      Color(0xFFAF52DE),
      Color(0xFFFF2D55),
    ],
    darkOrbs: [
      Color(0xFF5E5CE6),
      Color(0xFFBF5AF2),
      Color(0xFFFF375F),
    ],
    brandGradient: LinearGradient(
      colors: [Color(0xFF5856D6), Color(0xFFAF52DE)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    heroGradient: LinearGradient(
      colors: [Color(0xFF5856D6), Color(0xFFAF52DE), Color(0xFFFF2D55)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    formulaGradient: LinearGradient(
      colors: [Color(0xFF5856D6), Color(0xFFAF52DE)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    moistureGradient: LinearGradient(
      colors: [Color(0xFF00C7BE), Color(0xFF32ADE6)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    dryWeightGradient: LinearGradient(
      colors: [Color(0xFF007AFF), Color(0xFF5856D6)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    deviationGradient: LinearGradient(
      colors: [Color(0xFFFF2D55), Color(0xFFFF6482)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    cvbGradient: LinearGradient(
      colors: [Color(0xFFAF52DE), Color(0xFFFF2D55)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    pulleyGradient: LinearGradient(
      colors: [Color(0xFF5856D6), Color(0xFF007AFF)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    reworkGradient: LinearGradient(
      colors: [Color(0xFFFF9500), Color(0xFFFF2D55)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    techGradient: LinearGradient(
      colors: [Color(0xFFAF52DE), Color(0xFF5856D6)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    noteGradient: LinearGradient(
      colors: [Color(0xFFFF9500), Color(0xFFFF2D55)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    speedGradient: LinearGradient(
      colors: [Color(0xFF007AFF), Color(0xFF32ADE6)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    aiGradient: LinearGradient(
      colors: [Color(0xFF5856D6), Color(0xFFFF2D55)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
  );

  // iOS System Orange & Coral Pink (#FF9500 + #FF2D55)
  static const AppPaletteSpec _sunsetCopper = AppPaletteSpec(
    primary: Color(0xFFFF6B00), // iOS Vibrant Orange
    primaryDark: Color(0xFFFF9F0A),
    secondary: Color(0xFFFF2D55), // iOS System Pink
    secondaryDark: Color(0xFFFF375F),
    accentTeal: Color(0xFF007AFF),
    indigoDeep: Color(0xFF5856D6),
    violetAccent: Color(0xFFFF2D55),
    pinkAccent: Color(0xFFFF2D55),
    amberAccent: Color(0xFFFFCC00),
    orangeAccent: Color(0xFFFF9500),
    emeraldAccent: Color(0xFF34C759),
    lightScaffoldBg: Color(0xFFFCF4F0),
    darkScaffoldBg: Color(0xFF090504),
    lightTintSurface: Color(0xFFFBE9E0),
    darkTintSurface: Color(0xFF201511),
    lightOrbs: [
      Color(0xFFFF9500),
      Color(0xFFFF2D55),
      Color(0xFFFFCC00),
    ],
    darkOrbs: [
      Color(0xFFFF9F0A),
      Color(0xFFFF375F),
      Color(0xFFFF6B00),
    ],
    brandGradient: LinearGradient(
      colors: [Color(0xFFFF9500), Color(0xFFFF2D55)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    heroGradient: LinearGradient(
      colors: [Color(0xFFFF9500), Color(0xFFFF2D55)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    formulaGradient: LinearGradient(
      colors: [Color(0xFFFF6B00), Color(0xFFFF9500)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    moistureGradient: LinearGradient(
      colors: [Color(0xFF34C759), Color(0xFF00C7BE)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    dryWeightGradient: LinearGradient(
      colors: [Color(0xFF007AFF), Color(0xFF32ADE6)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    deviationGradient: LinearGradient(
      colors: [Color(0xFFFF2D55), Color(0xFFFF375F)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    cvbGradient: LinearGradient(
      colors: [Color(0xFFAF52DE), Color(0xFFFF2D55)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    pulleyGradient: LinearGradient(
      colors: [Color(0xFFFF9500), Color(0xFFFFCC00)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    reworkGradient: LinearGradient(
      colors: [Color(0xFFFF6B00), Color(0xFFFF2D55)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    techGradient: LinearGradient(
      colors: [Color(0xFFFF2D55), Color(0xFFAF52DE)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    noteGradient: LinearGradient(
      colors: [Color(0xFFFF9500), Color(0xFFFFB340)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    speedGradient: LinearGradient(
      colors: [Color(0xFF00C7BE), Color(0xFF34C759)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    aiGradient: LinearGradient(
      colors: [Color(0xFFFF6B00), Color(0xFFFF2D55)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
  );

  static AppPaletteSpec specFor(AppColorPalette palette) {
    switch (palette) {
      case AppColorPalette.arcticMint:
        return _arcticMint;
      case AppColorPalette.emeraldFrost:
        return _emeraldFrost;
      case AppColorPalette.auroraLavender:
        return _auroraLavender;
      case AppColorPalette.sunsetCopper:
        return _sunsetCopper;
    }
  }

  static AppPaletteSpec get spec => specFor(currentPalette);

  static Color get primaryBlue => spec.primary;
  static Color get accentTeal => spec.accentTeal;
  static Color get indigoDeep => spec.indigoDeep;
  static Color get violetAccent => spec.violetAccent;
  static Color get pinkAccent => spec.pinkAccent;
  static Color get amberAccent => spec.amberAccent;
  static Color get orangeAccent => spec.orangeAccent;
  static Color get emeraldAccent => spec.emeraldAccent;

  static LinearGradient get brandGradient => spec.brandGradient;
  static LinearGradient get heroGradient => spec.heroGradient;
  static LinearGradient get formulaGradient => spec.formulaGradient;
  static LinearGradient get moistureGradient => spec.moistureGradient;
  static LinearGradient get dryWeightGradient => spec.dryWeightGradient;
  static LinearGradient get deviationGradient => spec.deviationGradient;
  static LinearGradient get cvbGradient => spec.cvbGradient;
  static LinearGradient get pulleyGradient => spec.pulleyGradient;
  static LinearGradient get reworkGradient => spec.reworkGradient;
  static LinearGradient get techGradient => spec.techGradient;
  static LinearGradient get noteGradient => spec.noteGradient;
  static LinearGradient get speedGradient => spec.speedGradient;
  static LinearGradient get aiGradient => spec.aiGradient;

  static LinearGradient formulaGradientById(
    String id, {
    AppColorPalette? palette,
  }) {
    final p = palette != null ? specFor(palette) : spec;
    switch (id) {
      case 'yarn_factor':
        return p.formulaGradient;
      case 'core_yarn_factor':
        return p.dryWeightGradient;
      case 'drying_moisture':
        return p.moistureGradient;
      case 'standard_dry_weight':
        return p.pulleyGradient;
      case 'weight_deviation':
        return p.deviationGradient;
      case 'cvb_10_samples':
        return p.cvbGradient;
      case 'flat_pulley':
        return p.techGradient;
      case 'rework_cotton_table':
        return p.reworkGradient;
      case 'standard_yarn_table':
        return p.speedGradient;
      default:
        return p.formulaGradient;
    }
  }

  static const List<String> _iosFontFallbacks = [
    '.AppleSystemUIFont',
    'SF Pro Display',
    'SF Pro Text',
    'Segoe UI',
    'Roboto',
  ];

  static TextTheme _iosTextTheme(bool isDark) {
    final primary = isDark ? iosLabelDark : iosLabelLight;
    final secondary = isDark ? iosSecondaryLabelDark : iosSecondaryLabelLight;
    const tabular = [FontFeature.tabularFigures()];

    return TextTheme(
      displaySmall: TextStyle(
        fontSize: 32,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.7,
        height: 1.1,
        color: primary,
        fontFeatures: tabular,
        fontFamilyFallback: _iosFontFallbacks,
      ),
      headlineSmall: TextStyle(
        fontSize: 22,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.45,
        height: 1.18,
        color: primary,
        fontFeatures: tabular,
        fontFamilyFallback: _iosFontFallbacks,
      ),
      titleLarge: TextStyle(
        fontSize: 19,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.35,
        height: 1.24,
        color: primary,
        fontFeatures: tabular,
        fontFamilyFallback: _iosFontFallbacks,
      ),
      titleMedium: TextStyle(
        fontSize: 16.5,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.25,
        height: 1.28,
        color: primary,
        fontFamilyFallback: _iosFontFallbacks,
      ),
      titleSmall: TextStyle(
        fontSize: 14.5,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.15,
        height: 1.3,
        color: primary,
        fontFamilyFallback: _iosFontFallbacks,
      ),
      bodyLarge: TextStyle(
        fontSize: 15.5,
        fontWeight: FontWeight.w400,
        letterSpacing: -0.2,
        height: 1.42,
        color: primary,
        fontFamilyFallback: _iosFontFallbacks,
      ),
      bodyMedium: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w400,
        letterSpacing: -0.1,
        height: 1.4,
        color: primary,
        fontFamilyFallback: _iosFontFallbacks,
      ),
      bodySmall: TextStyle(
        fontSize: 12.5,
        fontWeight: FontWeight.w400,
        letterSpacing: 0.0,
        height: 1.35,
        color: secondary,
        fontFamilyFallback: _iosFontFallbacks,
      ),
      labelLarge: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.1,
        color: primary,
        fontFamilyFallback: _iosFontFallbacks,
      ),
      labelMedium: TextStyle(
        fontSize: 12.5,
        fontWeight: FontWeight.w500,
        letterSpacing: 0.0,
        color: secondary,
        fontFamilyFallback: _iosFontFallbacks,
      ),
      labelSmall: TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w500,
        letterSpacing: 0.1,
        color: secondary,
        fontFamilyFallback: _iosFontFallbacks,
      ),
    );
  }

  static InputDecorationTheme _inputTheme(bool isDark, AppPaletteSpec p) {
    final fill = isDark
        ? const Color.fromRGBO(255, 255, 255, 0.07)
        : const Color.fromRGBO(255, 255, 255, 0.72);
    final subtleBorder = isDark
        ? const Color.fromRGBO(255, 255, 255, 0.14)
        : const Color.fromRGBO(255, 255, 255, 0.90);
    final focusColor = isDark ? p.primaryDark : p.primary;

    return InputDecorationTheme(
      filled: true,
      fillColor: fill,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(15),
        borderSide: BorderSide(color: subtleBorder, width: 0.9),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(15),
        borderSide: BorderSide(color: subtleBorder, width: 0.9),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(15),
        borderSide: BorderSide(color: focusColor, width: 1.6),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(15),
        borderSide: const BorderSide(color: Color(0xFFFF3B30), width: 1.2),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(15),
        borderSide: const BorderSide(color: Color(0xFFFF3B30), width: 1.6),
      ),
    );
  }

  static ThemeData lightTheme([AppColorPalette? palette]) {
    final p = specFor(palette ?? currentPalette);
    final baseScheme = ColorScheme.fromSeed(
      seedColor: p.primary,
      brightness: Brightness.light,
      primary: p.primary,
      secondary: p.secondary,
      tertiary: p.accentTeal,
      surface: Colors.white,
    );
    final colorScheme = baseScheme.copyWith(
      outlineVariant: const Color.fromRGBO(0, 0, 0, 0.08),
      surfaceContainerHighest: p.lightTintSurface,
      surfaceContainerLow: const Color.fromRGBO(255, 255, 255, 0.78),
      onSurface: iosLabelLight,
      onSurfaceVariant: iosSecondaryLabelLight,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: p.lightScaffoldBg,
      textTheme: _iosTextTheme(false),
      inputDecorationTheme: _inputTheme(false, p),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: iosLabelLight,
          fontSize: 22,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.5,
          fontFamilyFallback: _iosFontFallbacks,
        ),
      ),
      cardTheme: CardThemeData(
        color: const Color.fromRGBO(255, 255, 255, 0.72),
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.1,
            fontFamilyFallback: _iosFontFallbacks,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.1,
            fontFamilyFallback: _iosFontFallbacks,
          ),
        ),
      ),
    );
  }

  static ThemeData darkTheme([AppColorPalette? palette]) {
    final p = specFor(palette ?? currentPalette);
    final baseScheme = ColorScheme.fromSeed(
      seedColor: p.primaryDark,
      brightness: Brightness.dark,
      primary: p.primaryDark,
      secondary: p.secondaryDark,
      tertiary: p.accentTeal,
      surface: p.darkTintSurface,
    );
    final colorScheme = baseScheme.copyWith(
      outlineVariant: const Color.fromRGBO(255, 255, 255, 0.11),
      surfaceContainerHighest: p.darkTintSurface,
      surfaceContainerLow: const Color.fromRGBO(28, 30, 38, 0.72),
      onSurface: iosLabelDark,
      onSurfaceVariant: iosSecondaryLabelDark,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: p.darkScaffoldBg,
      textTheme: _iosTextTheme(true),
      inputDecorationTheme: _inputTheme(true, p),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: iosLabelDark,
          fontSize: 22,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.5,
          fontFamilyFallback: _iosFontFallbacks,
        ),
      ),
      cardTheme: CardThemeData(
        color: Color.fromRGBO(
          (p.darkTintSurface.r * 255).round(),
          (p.darkTintSurface.g * 255).round(),
          (p.darkTintSurface.b * 255).round(),
          0.68,
        ),
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.1,
            fontFamilyFallback: _iosFontFallbacks,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.1,
            fontFamilyFallback: _iosFontFallbacks,
          ),
        ),
      ),
    );
  }
}

/// Hiệu ứng cuộn đàn hồi mượt chuẩn iOS trên mọi thiết bị.
class IosScrollBehavior extends MaterialScrollBehavior {
  const IosScrollBehavior();

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) {
    return const BouncingScrollPhysics(
      parent: AlwaysScrollableScrollPhysics(),
    );
  }
}
