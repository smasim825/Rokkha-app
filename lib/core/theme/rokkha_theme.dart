import 'package:flutter/material.dart';

/// Rokkha visual identity ("Earth & Emerald — Environmental Intelligence").
///
/// Strictly flat surfaces without gradients, matching the website's palette:
/// - Warm white: #FFFFFF / #FAFAF7
/// - Forest green: #263B32 (deep forest #173D32, emerald action #247A5B)
/// - Limestone: #EDEBE2
/// - Sage: #78958A
/// - Amber: #C69A50
class RokkhaColors {
  RokkhaColors._();

  static const Color warmWhite = Color(0xFFFAFAF7);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color page = Color(0xFFF4F0E6);
  static const Color secondary = Color(0xFFEFE7D8);
  static const Color limestone = Color(0xFFEDEBE2);
  static const Color limestoneDark = Color(0xFFDEDAD0);
  static const Color border = Color(0xFFE0D8C8);

  static const Color forest = Color(0xFF263B32);
  static const Color forestDeep = Color(0xFF173D32);
  static const Color ink = Color(0xFF344B45);
  static const Color muted = Color(0xFF4F5F53);

  static const Color brand = Color(0xFF247A5B);
  static const Color brandStrong = Color(0xFF1B6249);
  static const Color brandSoft = Color(0xFFEAF3EE);

  static const Color sage = Color(0xFF78958A);
  static const Color mist = Color(0xFFDCEBE5);

  static const Color amber = Color(0xFFC69A50);
  static const Color warning = Color(0xFF85540F);
  static const Color warningAccent = Color(0xFFE9B949);
  static const Color warningSoft = Color(0xFFFBF1DC);

  static const Color danger = Color(0xFFA63D32);
  static const Color dangerAccent = Color(0xFFB3392D);
  static const Color dangerSoft = Color(0xFFF8E9E5);

  static const Color river = Color(0xFF6FA9B5);
  static const Color riverText = Color(0xFF2C6573);
  static const Color infoSoft = Color(0xFFE6F0F2);

  static const Color success = Color(0xFF2E7046);
  static const Color successSoft = Color(0xFFE6F2E9);

  // Flood data scale (never use "safe green" for low probability)
  static const Color riskLow = Color(0xFFCFD9CC);
  static const Color riskWatch = Color(0xFFE9B949);
  static const Color riskAlert = Color(0xFFB3392D);
  static const Color riskUnknown = Color(0xFFC9C5BA);

  // River station flow status colors
  static const Color flowHigh2 = Color(0xFF1E5A6B);
  static const Color flowHigh = Color(0xFF5E9DB3);
  static const Color flowUsual = Color(0xFFE8ECE4);
  static const Color flowLow = Color(0xFFD9C9A8);
}

class RokkhaTheme {
  RokkhaTheme._();

  static ThemeData light() {
    final base = ThemeData.light(useMaterial3: true);
    return base.copyWith(
      scaffoldBackgroundColor: RokkhaColors.page,
      colorScheme: const ColorScheme.light(
        primary: RokkhaColors.forest,
        onPrimary: Colors.white,
        secondary: RokkhaColors.sage,
        onSecondary: Colors.white,
        tertiary: RokkhaColors.amber,
        surface: RokkhaColors.surface,
        onSurface: RokkhaColors.ink,
        error: RokkhaColors.danger,
        onError: Colors.white,
        outline: RokkhaColors.border,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: RokkhaColors.page,
        foregroundColor: RokkhaColors.forest,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: RokkhaColors.forest,
          fontSize: 18,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.2,
        ),
        shape: Border(
          bottom: BorderSide(color: RokkhaColors.border, width: 1),
        ),
      ),
      cardTheme: CardThemeData(
        color: RokkhaColors.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: RokkhaColors.border, width: 1),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: RokkhaColors.forest,
          foregroundColor: Colors.white,
          elevation: 0,
          minimumSize: const Size(0, 48),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: RokkhaColors.forest,
          backgroundColor: RokkhaColors.surface,
          minimumSize: const Size(0, 48),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          side: const BorderSide(color: RokkhaColors.border, width: 1.2),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: RokkhaColors.surface,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: RokkhaColors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: RokkhaColors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: RokkhaColors.forest, width: 1.6),
        ),
        labelStyle: const TextStyle(color: RokkhaColors.muted),
        hintStyle: const TextStyle(color: RokkhaColors.muted),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: RokkhaColors.surface,
        indicatorColor: RokkhaColors.limestone,
        elevation: 0,
        height: 68,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 12,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? RokkhaColors.forest : RokkhaColors.muted,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            color: selected ? RokkhaColors.forest : RokkhaColors.muted,
            size: 22,
          );
        }),
      ),
      dividerTheme: const DividerThemeData(
        color: RokkhaColors.border,
        thickness: 1,
        space: 1,
      ),
    );
  }
}
