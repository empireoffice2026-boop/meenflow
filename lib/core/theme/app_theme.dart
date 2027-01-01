import 'package:flutter/material.dart';

/// Colours are taken from the logo: teal for the app, coral for money owed
/// and the main selling action.
class AppTheme {
  static const Color deepTeal = Color(0xFF10555D);
  static const Color coralOrange = Color(0xFFFD5535);

  /// The same colours, dark enough to read as small text on white.
  static const Color dueText = Color(0xFFC2381A);
  static const Color okText = Color(0xFF2E7D32);

  static const Color tealTint = Color(0xFFDCECED);
  static const Color coralTint = Color(0xFFFFE9E4);
  static const Color seafoamBg = Color(0xFFF3F7F7);
  static const Color cardSurface = Colors.white;
  static const Color line = Color(0xFFDDE5E6);
  static const Color textDark = Color(0xFF17292D);
  static const Color textMuted = Color(0xFF566B70);

  static ThemeData get lightTheme {
    final scheme = ColorScheme.fromSeed(
      seedColor: deepTeal,
      primary: deepTeal,
      onPrimary: Colors.white,
      primaryContainer: tealTint,
      onPrimaryContainer: deepTeal,
      secondary: coralOrange,
      secondaryContainer: tealTint,
      onSecondaryContainer: deepTeal,
      error: dueText,
      surface: seafoamBg,
      onSurface: textDark,
      onSurfaceVariant: textMuted,
      outline: const Color(0xFF9DB0B3),
      outlineVariant: line,
    );
    final rounded =
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(10));
    OutlineInputBorder field(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: color, width: width),
        );
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: seafoamBg,
      dividerTheme: const DividerThemeData(color: line, space: 24),
      cardTheme: CardTheme(
        color: cardSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: line),
        ),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.white,
        foregroundColor: deepTeal,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        shape: Border(bottom: BorderSide(color: line)),
      ),
      tabBarTheme: const TabBarTheme(
        labelColor: deepTeal,
        unselectedLabelColor: textMuted,
        indicatorColor: coralOrange,
        dividerColor: line,
      ),
      navigationBarTheme: const NavigationBarThemeData(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        indicatorColor: tealTint,
      ),
      navigationRailTheme: const NavigationRailThemeData(
        backgroundColor: Colors.white,
        indicatorColor: tealTint,
        selectedIconTheme: IconThemeData(color: deepTeal),
        unselectedIconTheme: IconThemeData(color: textMuted),
        selectedLabelTextStyle: TextStyle(
            fontFamily: 'Roboto',
            color: deepTeal,
            fontSize: 12,
            fontWeight: FontWeight.bold),
        unselectedLabelTextStyle:
            TextStyle(fontFamily: 'Roboto', color: textMuted, fontSize: 12),
      ),
      dialogTheme: DialogTheme(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        titleTextStyle: const TextStyle(
            fontFamily: 'Roboto',
            color: textDark,
            fontSize: 18,
            fontWeight: FontWeight.bold),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        width: 380,
        shape: rounded,
      ),
      chipTheme: ChipThemeData(
        backgroundColor: Colors.white,
        selectedColor: tealTint,
        side: const BorderSide(color: line),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: deepTeal,
          foregroundColor: Colors.white,
          elevation: 0,
          minimumSize: const Size(64, 46),
          shape: rounded,
          padding: const EdgeInsets.symmetric(horizontal: 18),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: deepTeal,
          minimumSize: const Size(64, 42),
          side: const BorderSide(color: Color(0xFF9DB0B3)),
          shape: rounded,
          padding: const EdgeInsets.symmetric(horizontal: 14),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        border: field(const Color(0xFFC3D0D2)),
        enabledBorder: field(const Color(0xFFC3D0D2)),
        focusedBorder: field(deepTeal, 2),
        labelStyle: const TextStyle(fontFamily: 'Roboto', color: textMuted),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      ),
    );
  }
}
