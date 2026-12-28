import 'package:material_ui/material_ui.dart';

/// 4 bộ màu của app: mỗi bộ có một màu chủ đạo phẳng. Không có tông xanh lá, đỏ,
/// cam vì các màu đó dành riêng để báo khớp / lệch / chưa rõ.
enum AppColorPalette {
  arcticMint,
  skyBlue,
  auroraLavender,
  steelGray;

  String get displayName => switch (this) {
        AppColorPalette.arcticMint => 'Xanh Coban',
        AppColorPalette.skyBlue => 'Xanh Biển',
        AppColorPalette.auroraLavender => 'Tím Pha Lê',
        AppColorPalette.steelGray => 'Xám Thép',
      };

  /// Bộ màu cũ đã bỏ (Ngọc Lục Bảo, Cam Đất) trở về Xanh Coban.
  static AppColorPalette fromRaw(String? raw) {
    for (final p in AppColorPalette.values) {
      if (p.name == raw) return p;
    }
    return AppColorPalette.arcticMint;
  }
}

/// Bộ màu phẳng của một tông: [primary] cho mảng màu lớn, [primaryDark] cho chữ
/// trên nền tối, [accent] đọc được trên cả nền sáng lẫn nền tối.
class AppPaletteSpec {
  final Color primary;

  /// Màu cuối của dải chuyển sắc đi từ [primary].
  final Color primaryEnd;
  final Color primaryDark;
  final Color accent;
  final Color lightSelected;
  final Color darkSelected;

  const AppPaletteSpec({
    required this.primary,
    required this.primaryEnd,
    required this.primaryDark,
    required this.accent,
    required this.lightSelected,
    required this.darkSelected,
  });

  Color get lightScaffoldBg => AppTheme.paper;
  Color get darkScaffoldBg => AppTheme.night;
  Color get lightTintSurface => AppTheme.fillLight;
  Color get darkTintSurface => AppTheme.fillDark;

  LinearGradient get fill => LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [primary, primaryEnd],
      );
}

/// Màu báo kết quả: khớp / lệch / chưa rõ, kèm nền nhạt đi cùng.
class AppTone {
  final Color fg;
  final Color bg;
  const AppTone(this.fg, this.bg);

  static AppTone ok(bool isDark) => isDark
      ? const AppTone(Color(0xFF5BD9B0), Color(0xFF12362D))
      : const AppTone(Color(0xFF08694D), Color(0xFFDDF3EA));
  static AppTone bad(bool isDark) => isDark
      ? const AppTone(Color(0xFFFF9480), Color(0xFF44201C))
      : const AppTone(Color(0xFFB3261A), Color(0xFFFDE5E1));
  static AppTone warn(bool isDark) => isDark
      ? const AppTone(Color(0xFFFFCB66), Color(0xFF3B2D10))
      : const AppTone(Color(0xFF7A4E00), Color(0xFFFFF0C9));
}

/// Hệ thống thiết kế phẳng của YIDOAN.
class AppTheme {
  static AppColorPalette currentPalette = AppColorPalette.arcticMint;

  /// Bo góc dùng chung: nút chọn nhỏ, ô nhập và nút bấm, thẻ.
  static const double radiusChip = 14;
  static const double radiusControl = 16;
  static const double radiusCard = 22;

  static const Color paper = Color(0xFFF3F5FC);
  static const Color night = Color(0xFF0B0D18);
  static const Color fillLight = Color(0xFFFFFFFF);
  static const Color fillDark = Color(0xFF171A2A);
  static const Color sheetDark = Color(0xFF10121F);
  static const Color lineLight = Color(0xFFE0E4F0);
  static const Color lineDark = Color(0xFF292E45);

  /// Vàng chỉ sợi: luôn đi với chữ/icon màu [ink].
  static const Color thread = Color(0xFFFFD60A);
  static const Color ink = Color(0xFF0E1230);

  static const Color iosLabelLight = ink;
  static const Color iosSecondaryLabelLight = Color(0xFF5A6072);
  static const Color iosLabelDark = Color(0xFFF2F3F7);
  static const Color iosSecondaryLabelDark = Color(0xFF9EA3B2);

  static Color fillOf(bool isDark) => isDark ? fillDark : fillLight;
  /// Nền bảng trượt từ dưới lên; ô bên trong dùng [fillOf].
  static Color sheetOf(bool isDark) => isDark ? sheetDark : paper;
  static Color lineOf(bool isDark) => isDark ? lineDark : lineLight;
  /// Dải tiêu đề nhóm trong bảng.
  static Color bandOf(bool isDark) =>
      isDark ? const Color(0xFF1F2338) : const Color(0xFFE9ECF7);

  /// Viền mảnh của thẻ và nút trên nền trang.
  static Border hairline(bool isDark) => Border.all(color: lineOf(isDark));
  /// Bóng mềm nâng thẻ khỏi nền trang.
  static List<BoxShadow> softShadow(bool isDark) => [
        BoxShadow(
          color: isDark ? const Color(0x55000000) : const Color(0x142A3A8C),
          blurRadius: 22,
          offset: const Offset(0, 8),
        ),
      ];
  static Color inkOf(bool isDark) => isDark ? iosLabelDark : iosLabelLight;
  static Color mutedOf(bool isDark) =>
      isDark ? iosSecondaryLabelDark : iosSecondaryLabelLight;
  static Color primaryOf(bool isDark) =>
      isDark ? spec.primaryDark : spec.primary;

  static const AppPaletteSpec _cobalt = AppPaletteSpec(
    primary: Color(0xFF2B4BF2),
    primaryEnd: Color(0xFF7A3DF5),
    primaryDark: Color(0xFF9DAEFF),
    accent: Color(0xFF4C67F5),
    lightSelected: Color(0xFFE6EAFF),
    darkSelected: Color(0xFF222A55),
  );
  static const AppPaletteSpec _sky = AppPaletteSpec(
    primary: Color(0xFF0A6296),
    primaryEnd: Color(0xFF0A78A8),
    primaryDark: Color(0xFF86CDF7),
    accent: Color(0xFF1C80BC),
    lightSelected: Color(0xFFDFF0FB),
    darkSelected: Color(0xFF123349),
  );
  static const AppPaletteSpec _violet = AppPaletteSpec(
    primary: Color(0xFF5B3FD0),
    primaryEnd: Color(0xFF9A3FE0),
    primaryDark: Color(0xFFBBA9FF),
    accent: Color(0xFF7C63E6),
    lightSelected: Color(0xFFECE7FF),
    darkSelected: Color(0xFF2E2656),
  );
  static const AppPaletteSpec _steel = AppPaletteSpec(
    primary: Color(0xFF4A5578),
    primaryEnd: Color(0xFF66739B),
    primaryDark: Color(0xFFC0C9E6),
    accent: Color(0xFF6B78A0),
    lightSelected: Color(0xFFE6E9F2),
    darkSelected: Color(0xFF2D3550),
  );

  static AppPaletteSpec specFor(AppColorPalette palette) {
    switch (palette) {
      case AppColorPalette.arcticMint:
        return _cobalt;
      case AppColorPalette.skyBlue:
        return _sky;
      case AppColorPalette.auroraLavender:
        return _violet;
      case AppColorPalette.steelGray:
        return _steel;
    }
  }

  static AppPaletteSpec get spec => specFor(currentPalette);

  static Color get primaryBlue => spec.accent;
  static Color get indigoDeep => spec.accent;
  static Color get violetAccent => spec.accent;
  static Color get pinkAccent => spec.accent;
  static Color get orangeAccent => spec.accent;
  static Color get amberAccent => thread;

  static LinearGradient get brandGradient => spec.fill;
  static LinearGradient get formulaGradient => spec.fill;
  static LinearGradient get moistureGradient => spec.fill;
  static LinearGradient get dryWeightGradient => spec.fill;
  static LinearGradient get deviationGradient => spec.fill;
  static LinearGradient get cvbGradient => spec.fill;
  static LinearGradient get pulleyGradient => spec.fill;
  static LinearGradient get reworkGradient => spec.fill;
  static LinearGradient get techGradient => spec.fill;
  static LinearGradient get noteGradient => spec.fill;
  static LinearGradient get speedGradient => spec.fill;
  static LinearGradient get aiGradient => spec.fill;

  static LinearGradient formulaGradientById(
    String id, {
    AppColorPalette? palette,
  }) =>
      (palette != null ? specFor(palette) : spec).fill;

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
        fontSize: 13,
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
        fontSize: 13,
        fontWeight: FontWeight.w500,
        letterSpacing: 0.0,
        color: secondary,
        fontFamilyFallback: _iosFontFallbacks,
      ),
      labelSmall: TextStyle(
        fontSize: 12.5,
        fontWeight: FontWeight.w500,
        letterSpacing: 0.1,
        color: secondary,
        fontFamilyFallback: _iosFontFallbacks,
      ),
    );
  }

  static InputDecorationTheme _inputTheme(bool isDark, AppPaletteSpec p) {
    OutlineInputBorder border([BorderSide side = BorderSide.none]) =>
        FilledFieldBorder(
          borderRadius: BorderRadius.circular(radiusControl),
          borderSide: side,
        );
    final error = AppTone.bad(isDark).fg;

    return InputDecorationTheme(
      filled: true,
      fillColor: fillOf(isDark),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
      labelStyle: TextStyle(color: mutedOf(isDark)),
      hintStyle: TextStyle(color: mutedOf(isDark)),
      prefixIconColor: mutedOf(isDark),
      suffixIconColor: mutedOf(isDark),
      border: border(),
      enabledBorder: border(BorderSide(color: lineOf(isDark))),
      focusedBorder: border(
        BorderSide(color: isDark ? p.primaryDark : p.primary, width: 2),
      ),
      errorBorder: border(BorderSide(color: error, width: 1.5)),
      focusedErrorBorder: border(BorderSide(color: error, width: 2)),
    );
  }

  static ThemeData lightTheme([AppColorPalette? palette]) {
    final p = specFor(palette ?? currentPalette);
    final baseScheme = ColorScheme.fromSeed(
      seedColor: p.primary,
      brightness: Brightness.light,
      primary: p.primary,
      onPrimary: Colors.white,
      secondary: p.accent,
      tertiary: p.accent,
      surface: Colors.white,
    );
    final colorScheme = baseScheme.copyWith(
      outlineVariant: lineLight,
      surfaceContainerHighest: p.lightTintSurface,
      surfaceContainerLow: fillLight,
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
          fontSize: 28,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.8,
          fontFamilyFallback: _iosFontFallbacks,
        ),
      ),
      cardTheme: CardThemeData(
        color: fillLight,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusCard),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: fillLight,
        surfaceTintColor: Colors.transparent,
        elevation: 10,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusCard),
          side: const BorderSide(color: lineLight),
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radiusControl),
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
          padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radiusControl),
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
      onPrimary: ink,
      secondary: p.accent,
      tertiary: p.accent,
      surface: p.darkTintSurface,
    );
    final colorScheme = baseScheme.copyWith(
      outlineVariant: lineDark,
      surfaceContainerHighest: p.darkTintSurface,
      surfaceContainerLow: fillDark,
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
          fontSize: 28,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.8,
          fontFamilyFallback: _iosFontFallbacks,
        ),
      ),
      cardTheme: CardThemeData(
        color: fillDark,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusCard),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: fillDark,
        surfaceTintColor: Colors.transparent,
        elevation: 10,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusCard),
          side: const BorderSide(color: lineDark),
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radiusControl),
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
          padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radiusControl),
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

/// Viền ô nhập nền xám: nhãn nổi nằm gọn bên trong ô thay vì đè lên mép.
class FilledFieldBorder extends OutlineInputBorder {
  const FilledFieldBorder({super.borderSide, super.borderRadius});

  @override
  bool get isOutline => false;

  @override
  void paint(
    Canvas canvas,
    Rect rect, {
    double? gapStart,
    double gapExtent = 0.0,
    double gapPercentage = 0.0,
    TextDirection? textDirection,
  }) {
    // Nhãn nằm trong ô nên viền vẽ liền, không chừa khe.
    super.paint(canvas, rect, textDirection: textDirection);
  }

  @override
  FilledFieldBorder copyWith({
    BorderSide? borderSide,
    BorderRadius? borderRadius,
    double? gapPadding,
  }) =>
      FilledFieldBorder(
        borderSide: borderSide ?? this.borderSide,
        borderRadius: borderRadius ?? this.borderRadius,
      );
}

/// Hiệu ứng cuộn đàn hồi mượt chuẩn iOS trên mọi thiết bị.
class IosScrollBehavior extends MaterialScrollBehavior {
  const IosScrollBehavior();

  /// Kéo danh sách thì bàn phím tự ẩn.
  @override
  ScrollViewKeyboardDismissBehavior getKeyboardDismissBehavior(
    BuildContext context,
  ) =>
      ScrollViewKeyboardDismissBehavior.onDrag;

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) {
    return const BouncingScrollPhysics(
      parent: AlwaysScrollableScrollPhysics(),
    );
  }
}
