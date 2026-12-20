import 'package:flutter/material.dart';

/// The app's bright, kid-friendly palette.
class AppColors {
  static const blue = Color(0xFF1E4FD8);
  static const blueSoft = Color(0xFFE3EDFF);
  static const blueOnDark = Color(0xFFD6E0FF);
  static const yellow = Color(0xFFFFC93C);
  static const yellowDeep = Color(0xFFE0A800);
  static const yellowSoft = Color(0xFFFFF3CC);
  static const purple = Color(0xFF7B3FE4);
  static const ink = Color(0xFF1B2240);
  static const muted = Color(0xFF5A6385);
  static const line = Color(0xFFE1E6F2);
  static const background = Color(0xFFF4F7FF);
  static const easyBg = Color(0xFFE2F5E8);
  static const easyFg = Color(0xFF1F5E39);
  static const reviewBg = Color(0xFFFFE3E3);
  static const reviewFg = Color(0xFFA12E2E);
  static const newBg = Color(0xFFECEEF4);
  static const newFg = Color(0xFF4D5670);
}

const bodyFont = 'Nunito';
const displayFont = 'Baloo2';

/// The rounded heading face, used for titles and big numbers.
TextStyle displayStyle(double size, {Color color = AppColors.ink, FontWeight weight = FontWeight.w800}) =>
    TextStyle(fontFamily: displayFont, fontSize: size, fontWeight: weight, color: color, height: 1.15);

/// Soft shadow under white cards.
const cardShadow = [BoxShadow(color: Color(0x0F1B2240), blurRadius: 10, offset: Offset(0, 2))];

ThemeData buildTheme() {
  final scheme = ColorScheme.fromSeed(seedColor: AppColors.blue).copyWith(
    primary: AppColors.blue,
    onPrimary: Colors.white,
    primaryContainer: AppColors.blueSoft,
    onPrimaryContainer: AppColors.blue,
    secondary: AppColors.yellow,
    onSecondary: AppColors.ink,
    secondaryContainer: AppColors.yellowSoft,
    onSecondaryContainer: const Color(0xFF7A4700),
    surface: Colors.white,
    onSurface: AppColors.ink,
    onSurfaceVariant: AppColors.muted,
    outline: const Color(0xFFC9D3EE),
    outlineVariant: AppColors.line,
    surfaceContainerHighest: AppColors.blueSoft,
  );
  final base = ThemeData(useMaterial3: true, colorScheme: scheme, fontFamily: bodyFont);
  final text = base.textTheme.copyWith(
    headlineSmall: displayStyle(26),
    titleLarge: displayStyle(22),
    titleMedium: displayStyle(18),
    labelLarge: const TextStyle(fontFamily: bodyFont, fontWeight: FontWeight.w800, fontSize: 14),
  );
  final pill = const StadiumBorder();
  return base.copyWith(
    scaffoldBackgroundColor: AppColors.background,
    textTheme: text,
    appBarTheme: AppBarTheme(
      backgroundColor: AppColors.blue,
      foregroundColor: Colors.white,
      elevation: 0,
      centerTitle: false,
      titleTextStyle: displayStyle(22, color: Colors.white),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(bottom: Radius.circular(24))),
    ),
    cardTheme: const CardThemeData(
      color: Colors.white,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      margin: EdgeInsets.symmetric(vertical: 5),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(20))),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.yellow,
        foregroundColor: AppColors.ink,
        disabledBackgroundColor: AppColors.line,
        textStyle: const TextStyle(fontFamily: bodyFont, fontWeight: FontWeight.w800, fontSize: 16),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        shape: pill,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.blue,
        side: const BorderSide(color: Color(0xFFC9D3EE), width: 1.5),
        textStyle: const TextStyle(fontFamily: bodyFont, fontWeight: FontWeight.w800),
        shape: pill,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: AppColors.blue,
        textStyle: const TextStyle(fontFamily: bodyFont, fontWeight: FontWeight.w800),
      ),
    ),
    chipTheme: base.chipTheme.copyWith(
      shape: pill,
      side: const BorderSide(color: Color(0xFFC9D3EE), width: 1.5),
      labelStyle: const TextStyle(fontFamily: bodyFont, fontWeight: FontWeight.w800, color: AppColors.blue),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: SegmentedButton.styleFrom(
        textStyle: const TextStyle(fontFamily: bodyFont, fontWeight: FontWeight.w800),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: AppColors.line)),
      enabledBorder:
          OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: AppColors.line)),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      indicatorColor: AppColors.blueSoft,
      elevation: 8,
      shadowColor: const Color(0x331B2240),
      labelTextStyle: WidgetStateProperty.resolveWith((states) => TextStyle(
            fontFamily: bodyFont,
            fontSize: 12,
            fontWeight: states.contains(WidgetState.selected) ? FontWeight.w800 : FontWeight.w700,
            color: states.contains(WidgetState.selected) ? AppColors.blue : AppColors.muted,
          )),
      iconTheme: WidgetStateProperty.resolveWith((states) => IconThemeData(
            color: states.contains(WidgetState.selected) ? AppColors.blue : AppColors.muted,
          )),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    ),
    dialogTheme: const DialogThemeData(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(24))),
    ),
    snackBarTheme: const SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: AppColors.ink,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(14))),
    ),
  );
}
