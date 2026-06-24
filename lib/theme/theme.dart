import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:smart_job/theme/tokens.dart';

// ───────────── Brand ─────────────
const _accentLight = Color(0xFF0A8379);
const _accentDark = Color(0xFF2BAEA1);

// ───────────── Public API ─────────────
ThemeData smartJobLight() => _build(_lightScheme, isDark: false);
ThemeData smartJobDark() => _build(_darkScheme, isDark: true);

const _lightScheme = ColorScheme(
  brightness: Brightness.light,
  primary: _accentLight,
  onPrimary: Color(0xFFFDFCF8),
  primaryContainer: Color(0xFFD6F2EE),
  onPrimaryContainer: Color(0xFF00756B),
  secondary: _accentLight,
  onSecondary: Color(0xFFFDFCF8),
  secondaryContainer: Color(0xFFD6F2EE),
  onSecondaryContainer: Color(0xFF00756B),
  tertiary: Color(0xFF4C759F),
  onTertiary: Color(0xFFFFFFFF),
  error: Color(0xFFCB473F),
  onError: Color(0xFFFFFFFF),
  errorContainer: Color(0xFFFFE7E4),
  onErrorContainer: Color(0xFF7C1F1A),
  surface: Color(0xFFFEFBF6), // card
  onSurface: Color(0xFF1E1A13),
  surfaceContainerLowest: Color(0xFFF9F5ED), // scaffold bg
  surfaceContainerLow: Color(0xFFFCF9F2),
  surfaceContainer: Color(0xFFF3EEE3), // input fill / sunken
  surfaceContainerHigh: Color(0xFFFEFBF6),
  surfaceContainerHighest: Color(0xFFFFFDF9), // bottom sheet
  onSurfaceVariant: Color(0xFF504D46),
  outline: Color(0xFFDEDAD2),
  outlineVariant: Color(0xFFEBE7E0),
  shadow: Color(0xFF000000),
  scrim: Color(0xFF000000),
  inverseSurface: Color(0xFF1E1A13),
  onInverseSurface: Color(0xFFFAF8F5),
  inversePrimary: Color(0xFF2BAEA1),
);

const _darkScheme = ColorScheme(
  brightness: Brightness.dark,
  primary: _accentDark,
  onPrimary: Color(0xFF050A0A),
  primaryContainer: Color(0xFF0D2F2B),
  onPrimaryContainer: Color(0xFF45C1B4),
  secondary: _accentDark,
  onSecondary: Color(0xFF050A0A),
  secondaryContainer: Color(0xFF0D2F2B),
  onSecondaryContainer: Color(0xFF45C1B4),
  tertiary: Color(0xFF7EA9D5),
  onTertiary: Color(0xFF0C1A28),
  error: Color(0xFFF66D62),
  onError: Color(0xFF2A0908),
  errorContainer: Color(0xFF391A17),
  onErrorContainer: Color(0xFFF47C70),
  surface: Color(0xFF171613),
  onSurface: Color(0xFFF0EEEB),
  surfaceContainerLowest: Color(0xFF0E0D0B),
  surfaceContainerLow: Color(0xFF131210),
  surfaceContainer: Color(0xFF13110F),
  surfaceContainerHigh: Color(0xFF1C1A17),
  surfaceContainerHighest: Color(0xFF1E1D19),
  onSurfaceVariant: Color(0xFFA7A49F),
  outline: Color(0xFF2B2924),
  outlineVariant: Color(0xFF211F1C),
  shadow: Color(0xFF000000),
  scrim: Color(0xFF000000),
  inverseSurface: Color(0xFFF0EEEB),
  onInverseSurface: Color(0xFF0C0B09),
  inversePrimary: Color(0xFF0A8379),
);

ThemeData _build(ColorScheme cs, {required bool isDark}) {
  final base = isDark ? ThemeData.dark().textTheme : ThemeData.light().textTheme;
  final txt = GoogleFonts.interTextTheme(base).apply(
    bodyColor: cs.onSurface,
    displayColor: cs.onSurface,
  );

  return ThemeData(
    useMaterial3: true,
    brightness: cs.brightness,
    colorScheme: cs,
    scaffoldBackgroundColor: cs.surfaceContainerLowest,
    canvasColor: cs.surface,
    cardColor: cs.surface,
    dividerColor: cs.outlineVariant,
    splashFactory: InkRipple.splashFactory,
    fontFamily: GoogleFonts.inter().fontFamily,
    extensions: [isDark ? SmartJobTokens.dark : SmartJobTokens.light],
    textTheme: txt.copyWith(
      displayLarge: txt.displayLarge?.copyWith(
          fontSize: 28,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.4,
          height: 1.15),
      displayMedium: txt.displayMedium?.copyWith(
          fontSize: 24, fontWeight: FontWeight.w700, letterSpacing: -0.3),
      headlineSmall: txt.headlineSmall?.copyWith(
          fontSize: 22,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.3,
          height: 1.2),
      titleLarge: txt.titleLarge?.copyWith(
          fontSize: 18,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.2,
          height: 1.25),
      titleMedium: txt.titleMedium?.copyWith(
          fontSize: 16,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.1,
          height: 1.3),
      titleSmall: txt.titleSmall
          ?.copyWith(fontSize: 14, fontWeight: FontWeight.w500, height: 1.4),
      bodyLarge: txt.bodyLarge
          ?.copyWith(fontSize: 15, fontWeight: FontWeight.w400, height: 1.5),
      bodyMedium: txt.bodyMedium
          ?.copyWith(fontSize: 14, fontWeight: FontWeight.w400, height: 1.45),
      bodySmall: txt.bodySmall?.copyWith(
          fontSize: 13,
          fontWeight: FontWeight.w400,
          height: 1.4,
          color: cs.onSurfaceVariant),
      labelLarge: txt.labelLarge?.copyWith(
          fontSize: 14, fontWeight: FontWeight.w600, letterSpacing: -0.1),
      labelMedium: txt.labelMedium?.copyWith(
          fontSize: 12, fontWeight: FontWeight.w600, letterSpacing: 0.1),
      labelSmall: txt.labelSmall?.copyWith(
          fontSize: 11, fontWeight: FontWeight.w600, letterSpacing: 0.5),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: cs.surfaceContainerLowest,
      foregroundColor: cs.onSurface,
      elevation: 0,
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
      centerTitle: false,
      titleTextStyle: TextStyle(
        fontFamily: GoogleFonts.inter().fontFamily,
        fontSize: 17,
        fontWeight: FontWeight.w600,
        color: cs.onSurface,
        letterSpacing: -0.1,
      ),
      iconTheme: IconThemeData(color: cs.onSurface, size: 20),
    ),
    cardTheme: CardThemeData(
      color: cs.surface,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: cs.outline, width: 1),
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: cs.primary,
        foregroundColor: cs.onPrimary,
        disabledBackgroundColor: cs.surfaceContainer,
        disabledForegroundColor: cs.onSurface.withOpacity(0.38),
        elevation: 0,
        minimumSize: const Size(0, 44),
        padding: const EdgeInsets.symmetric(horizontal: 18),
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        textStyle: const TextStyle(
            fontSize: 14, fontWeight: FontWeight.w600, letterSpacing: -0.1),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: cs.onSurface,
        side: BorderSide(color: cs.outline, width: 1),
        minimumSize: const Size(0, 44),
        padding: const EdgeInsets.symmetric(horizontal: 18),
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        textStyle: const TextStyle(
            fontSize: 14, fontWeight: FontWeight.w600, letterSpacing: -0.1),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: cs.primary,
        minimumSize: const Size(0, 36),
        padding: const EdgeInsets.symmetric(horizontal: 10),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        textStyle:
            const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: cs.surfaceContainer,
      isDense: true,
      contentPadding:
          const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      hintStyle:
          TextStyle(color: cs.onSurface.withOpacity(0.45), fontSize: 14),
      labelStyle: TextStyle(
          color: cs.onSurfaceVariant,
          fontSize: 12,
          fontWeight: FontWeight.w600),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: cs.outline, width: 1),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: cs.outline, width: 1),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: cs.primary, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: cs.error, width: 1.5),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: cs.error, width: 1.5),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: cs.surfaceContainer,
      selectedColor: cs.primaryContainer,
      disabledColor: cs.surfaceContainer.withOpacity(0.5),
      side: BorderSide(color: cs.outlineVariant, width: 1),
      labelStyle: TextStyle(
        fontFamily: GoogleFonts.inter().fontFamily,
        fontSize: 11.5,
        fontWeight: FontWeight.w600,
        color: cs.onSurfaceVariant,
        letterSpacing: 0.1,
      ),
      secondaryLabelStyle: TextStyle(
        fontFamily: GoogleFonts.inter().fontFamily,
        fontSize: 11.5,
        fontWeight: FontWeight.w600,
        color: cs.primary,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
      showCheckmark: false,
    ),
    bottomNavigationBarTheme: BottomNavigationBarThemeData(
      backgroundColor: cs.surface,
      selectedItemColor: cs.primary,
      unselectedItemColor: cs.onSurface.withOpacity(0.55),
      type: BottomNavigationBarType.fixed,
      elevation: 0,
      selectedIconTheme: const IconThemeData(size: 22),
      unselectedIconTheme: const IconThemeData(size: 20),
      selectedLabelStyle:
          const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
      unselectedLabelStyle:
          const TextStyle(fontSize: 11, fontWeight: FontWeight.w500),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: cs.surface,
      indicatorColor: cs.primaryContainer,
      height: 68,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      labelTextStyle: WidgetStateProperty.resolveWith((s) => TextStyle(
            fontSize: 11,
            fontWeight: s.contains(WidgetState.selected)
                ? FontWeight.w600
                : FontWeight.w500,
            color: s.contains(WidgetState.selected)
                ? cs.primary
                : cs.onSurface.withOpacity(0.55),
          )),
      iconTheme: WidgetStateProperty.resolveWith((s) => IconThemeData(
            size: 20,
            color: s.contains(WidgetState.selected)
                ? cs.primary
                : cs.onSurface.withOpacity(0.55),
          )),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: cs.surfaceContainerHighest,
      surfaceTintColor: Colors.transparent,
      modalBackgroundColor: cs.surfaceContainerHighest,
      elevation: 0,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      dragHandleColor: cs.outline,
      dragHandleSize: const Size(36, 4),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: cs.surfaceContainerHighest,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      shape:
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      titleTextStyle: TextStyle(
        fontFamily: GoogleFonts.inter().fontFamily,
        fontSize: 18,
        fontWeight: FontWeight.w600,
        color: cs.onSurface,
      ),
      contentTextStyle: TextStyle(
        fontFamily: GoogleFonts.inter().fontFamily,
        fontSize: 14,
        color: cs.onSurface,
        height: 1.45,
      ),
    ),
    dividerTheme: DividerThemeData(
      color: cs.outlineVariant,
      thickness: 1,
      space: 1,
    ),
    iconTheme: IconThemeData(
      color: cs.onSurface.withOpacity(0.85),
      size: 20,
    ),
    tabBarTheme: TabBarThemeData(
      labelColor: cs.primary,
      unselectedLabelColor: cs.onSurfaceVariant,
      indicatorColor: cs.primary,
      indicatorSize: TabBarIndicatorSize.label,
      dividerColor: cs.outlineVariant,
      labelStyle: const TextStyle(
          fontSize: 14, fontWeight: FontWeight.w600, letterSpacing: -0.1),
      unselectedLabelStyle:
          const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: cs.surfaceContainerHighest,
      surfaceTintColor: Colors.transparent,
      elevation: 8,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: cs.outline, width: 1),
      ),
      textStyle: TextStyle(
        fontFamily: GoogleFonts.inter().fontFamily,
        fontSize: 14,
        color: cs.onSurface,
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: cs.inverseSurface,
      contentTextStyle:
          TextStyle(color: cs.onInverseSurface, fontSize: 14),
      behavior: SnackBarBehavior.floating,
      shape:
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: cs.primary,
      linearTrackColor: cs.surfaceContainer,
      circularTrackColor: cs.surfaceContainer,
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? Colors.white : cs.outline),
      trackColor: WidgetStateProperty.resolveWith((s) =>
          s.contains(WidgetState.selected) ? cs.primary : cs.surfaceContainer),
      trackOutlineColor: WidgetStateProperty.all(cs.outline),
    ),
  );
}
