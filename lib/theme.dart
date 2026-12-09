import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

// The web dashboard's daisyUI light theme, so both look like one product.
const ink = Color(0xFF18181B);
const muted = Color(0x9918181B);
const hairline = Color(0x1A18181B);
const canvas = Color(0xFFF8F8F8);
const primary = Color(0xFF422AD5);
const success = Color(0xFF00D390);
const warning = Color(0xFFFCB700);
const danger = Color(0xFFFF627D);
const dangerText = Color(0xFFC70036);

const tabular = [FontFeature.tabularFigures()];

const systemBars = SystemUiOverlayStyle(
  statusBarColor: Colors.transparent,
  statusBarIconBrightness: Brightness.dark,
  statusBarBrightness: Brightness.light,
  systemNavigationBarColor: canvas,
  systemNavigationBarIconBrightness: Brightness.dark,
);

const _field = BorderRadius.all(Radius.circular(4));
const _box = BorderRadius.all(Radius.circular(8));

ThemeData buildTheme() {
  const scheme = ColorScheme.light(
    primary: primary,
    onPrimary: Colors.white,
    secondary: primary,
    onSecondary: Colors.white,
    error: dangerText,
    surface: Colors.white,
    onSurface: ink,
    onSurfaceVariant: muted,
    outline: Color(0x3318181B),
    outlineVariant: hairline,
    surfaceContainerLowest: Colors.white,
    surfaceContainerLow: Colors.white,
    surfaceContainer: Colors.white,
    surfaceContainerHigh: Colors.white,
    surfaceContainerHighest: Color(0xFFEEEEEE),
  );

  final text = GoogleFonts.instrumentSansTextTheme(
    ThemeData.light().textTheme,
  ).apply(bodyColor: ink, displayColor: ink);
  final button = WidgetStatePropertyAll(
    text.titleMedium!.copyWith(fontSize: 16, fontWeight: FontWeight.w600),
  );

  return ThemeData(
    colorScheme: scheme,
    scaffoldBackgroundColor: canvas,
    textTheme: text.copyWith(
      titleLarge: text.titleLarge!.copyWith(
        fontSize: 20,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.2,
      ),
      titleMedium: text.titleMedium!.copyWith(fontWeight: FontWeight.w600),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.white,
      foregroundColor: ink,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      systemOverlayStyle: systemBars,
      shape: const Border(bottom: BorderSide(color: hairline)),
      titleTextStyle: text.titleLarge!.copyWith(
        fontSize: 18,
        fontWeight: FontWeight.w600,
      ),
    ),
    cardTheme: const CardThemeData(
      color: Colors.white,
      elevation: 0,
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: _box,
        side: BorderSide(color: hairline),
      ),
    ),
    dividerTheme: const DividerThemeData(
      color: hairline,
      thickness: 1,
      space: 1,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: ButtonStyle(
        minimumSize: const WidgetStatePropertyAll(Size(64, 52)),
        shape: const WidgetStatePropertyAll(
          RoundedRectangleBorder(borderRadius: _field),
        ),
        textStyle: button,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: ButtonStyle(
        minimumSize: const WidgetStatePropertyAll(Size(64, 44)),
        shape: const WidgetStatePropertyAll(
          RoundedRectangleBorder(borderRadius: _field),
        ),
        side: const WidgetStatePropertyAll(
          BorderSide(color: Color(0x3318181B)),
        ),
        foregroundColor: const WidgetStatePropertyAll(ink),
        textStyle: button,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: ButtonStyle(
        minimumSize: const WidgetStatePropertyAll(Size(48, 44)),
        shape: const WidgetStatePropertyAll(
          RoundedRectangleBorder(borderRadius: _field),
        ),
        textStyle: WidgetStatePropertyAll(
          text.titleMedium!.copyWith(fontSize: 15, fontWeight: FontWeight.w600),
        ),
      ),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        shape: const WidgetStatePropertyAll(
          RoundedRectangleBorder(borderRadius: _field),
        ),
        side: const WidgetStatePropertyAll(
          BorderSide(color: Color(0x3318181B)),
        ),
        backgroundColor: WidgetStateProperty.resolveWith(
          (states) =>
              states.contains(WidgetState.selected) ? ink : Colors.white,
        ),
        foregroundColor: WidgetStateProperty.resolveWith(
          (states) =>
              states.contains(WidgetState.selected) ? Colors.white : ink,
        ),
        textStyle: WidgetStatePropertyAll(
          text.titleMedium!.copyWith(fontSize: 15, fontWeight: FontWeight.w600),
        ),
      ),
    ),
    inputDecorationTheme: const InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: _field,
        borderSide: BorderSide(color: Color(0x3318181B)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: _field,
        borderSide: BorderSide(color: Color(0x3318181B)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: _field,
        borderSide: BorderSide(color: primary, width: 2),
      ),
    ),
    chipTheme: ChipThemeData(
      color: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected) ? ink : Colors.white,
      ),
      side: const BorderSide(color: Color(0x3318181B)),
      shape: const RoundedRectangleBorder(borderRadius: _field),
      labelStyle: text.bodyMedium!.copyWith(
        fontWeight: FontWeight.w500,
        color: WidgetStateColor.resolveWith(
          (states) =>
              states.contains(WidgetState.selected) ? Colors.white : ink,
        ),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: ink,
      actionTextColor: const Color(0xFFA5B4FC),
      contentTextStyle: text.bodyLarge!.copyWith(color: Colors.white),
      shape: const RoundedRectangleBorder(borderRadius: _box),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: Colors.white,
      showDragHandle: true,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(12)),
      ),
    ),
    dialogTheme: const DialogThemeData(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: _box),
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(color: primary),
  );
}
