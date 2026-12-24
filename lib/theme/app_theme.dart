import 'package:flutter/material.dart';

class AppTheme {
  static const Color accentAmber = Color(0xFFE69A4D);
  static const Color accentTeal = Color(0xFF4ABDAC);

  static ThemeData dark() {
    const bg = Color(0xFF0E1013);
    const surface = Color(0xFF16191F);
    const card = Color(0xFF1C2028);
    const border = Color(0xFF282D38);

    final colorScheme = ColorScheme.fromSeed(
      seedColor: accentAmber,
      brightness: Brightness.dark,
      primary: accentAmber,
      onPrimary: const Color(0xFF1A1208),
      secondary: accentTeal,
      onSecondary: const Color(0xFF071A18),
      surface: surface,
      onSurface: const Color(0xFFF1F3F5),
      surfaceContainerLowest: bg,
      surfaceContainerLow: surface,
      surfaceContainer: card,
      surfaceContainerHigh: const Color(0xFF232833),
      surfaceContainerHighest: const Color(0xFF2C3240),
      outline: border,
      outlineVariant: const Color(0xFF222732),
      error: const Color(0xFFE56B6F),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: bg,
      appBarTheme: const AppBarTheme(
        backgroundColor: bg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: Color(0xFFF1F3F5),
          fontSize: 22,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.4,
        ),
      ),
      cardTheme: CardThemeData(
        color: card,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: border),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        indicatorColor: accentAmber.withValues(alpha: 0.2),
        height: 68,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 12,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
            color: selected ? accentAmber : const Color(0xFF9BA3B2),
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            color: selected ? accentAmber : const Color(0xFF9BA3B2),
          );
        }),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: card,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: accentAmber, width: 1.5),
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: accentAmber,
        inactiveTrackColor: const Color(0xFF313746),
        thumbColor: accentAmber,
        overlayColor: accentAmber.withValues(alpha: 0.16),
        trackHeight: 4,
      ),
      dividerColor: border,
      snackBarTheme: SnackBarThemeData(
        backgroundColor: const Color(0xFF282F3D),
        contentTextStyle: const TextStyle(color: Color(0xFFF1F3F5)),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  static ThemeData light() {
    const bg = Color(0xFFF6F5F2);
    const surface = Color(0xFFFFFFFF);
    const card = Color(0xFFFFFFFF);
    const border = Color(0xFFE3E0D8);
    const primary = Color(0xFFC26E1F);

    final colorScheme = ColorScheme.fromSeed(
      seedColor: primary,
      brightness: Brightness.light,
      primary: primary,
      onPrimary: Colors.white,
      secondary: const Color(0xFF2A8C82),
      onSecondary: Colors.white,
      surface: surface,
      onSurface: const Color(0xFF1A1C20),
      surfaceContainerLowest: bg,
      surfaceContainerLow: const Color(0xFFF1EFEA),
      surfaceContainer: card,
      surfaceContainerHigh: const Color(0xFFECE9E2),
      surfaceContainerHighest: const Color(0xFFE4E0D7),
      outline: border,
      outlineVariant: const Color(0xFFECE9E2),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: bg,
      appBarTheme: const AppBarTheme(
        backgroundColor: bg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: Color(0xFF1A1C20),
          fontSize: 22,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.4,
        ),
      ),
      cardTheme: CardThemeData(
        color: card,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: border),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        indicatorColor: primary.withValues(alpha: 0.14),
        height: 68,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 12,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
            color: selected ? primary : const Color(0xFF5D626E),
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            color: selected ? primary : const Color(0xFF5D626E),
          );
        }),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surface,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: primary, width: 1.5),
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: primary,
        inactiveTrackColor: border,
        thumbColor: primary,
        overlayColor: primary.withValues(alpha: 0.14),
        trackHeight: 4,
      ),
      dividerColor: border,
      snackBarTheme: SnackBarThemeData(
        backgroundColor: const Color(0xFF23262D),
        contentTextStyle: const TextStyle(color: Colors.white),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }
}
