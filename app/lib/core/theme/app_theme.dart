import 'package:material_ui/material_ui.dart';

/// The portal's colours (main/site/index.html), so the app and the web look like one product.
abstract final class AppColors {
  static const primary = Color(0xFF1A56DB);
  static const primaryDark = Color(0xFF1447B0);
  static const primarySoft = Color(0xFFEBF2FF);
  static const navy = Color(0xFF1A1A2E);
  static const navySub = Color(0xFF93C5FD);

  static const background = Color(0xFFF5F6FA);
  static const surface = Colors.white;
  static const subtle = Color(0xFFF9FAFB);
  static const border = Color(0xFFE5E7EB);
  static const borderStrong = Color(0xFFD1D5DB);
  static const hairline = Color(0xFFF3F4F6);

  static const text = Color(0xFF1A1A2E);
  static const body = Color(0xFF374151);
  static const muted = Color(0xFF6B7280);
  static const faint = Color(0xFF9CA3AF);

  static const green = Color(0xFF0E9F6E);
  static const amber = Color(0xFFD97706);
  static const purple = Color(0xFF7C3AED);
  static const red = Color(0xFFE02424);
}

const appRadius = 10.0;
const _fieldRadius = BorderRadius.all(Radius.circular(8));

ThemeData appTheme() {
  final scheme = ColorScheme.fromSeed(seedColor: AppColors.primary).copyWith(
    primary: AppColors.primary,
    onPrimary: Colors.white,
    secondaryContainer: AppColors.primarySoft,
    onSecondaryContainer: AppColors.primary,
    surface: AppColors.surface,
    onSurface: AppColors.text,
    onSurfaceVariant: AppColors.muted,
    surfaceContainerLowest: Colors.white,
    surfaceContainerLow: Colors.white,
    surfaceContainer: Colors.white,
    surfaceContainerHigh: Colors.white,
    surfaceContainerHighest: AppColors.hairline,
    outline: AppColors.muted, // the screens also write grey text with it
    outlineVariant: AppColors.border,
    error: AppColors.red,
    surfaceTint: Colors.transparent,
  );

  OutlineInputBorder field(Color c, [double w = 1]) => OutlineInputBorder(borderRadius: _fieldRadius, borderSide: BorderSide(color: c, width: w));
  const buttonShape = RoundedRectangleBorder(borderRadius: _fieldRadius);
    const buttonPadding = EdgeInsets.symmetric(horizontal: 14);

  final base = ThemeData(useMaterial3: true, colorScheme: scheme);
  final text = base.textTheme.apply(bodyColor: AppColors.text, displayColor: AppColors.text);
  // only the platform's font family: size, weight and colour are given where it is used
  final font = TextStyle(fontFamily: text.bodyMedium?.fontFamily, letterSpacing: 0);
  final buttonText = font.copyWith(fontSize: 13.5, fontWeight: FontWeight.w600);

  return base.copyWith(
    scaffoldBackgroundColor: AppColors.background,
    splashFactory: InkSparkle.splashFactory,
    textTheme: text.copyWith(
      titleLarge: text.titleLarge?.copyWith(fontSize: 18, fontWeight: FontWeight.w700),
      titleMedium: text.titleMedium?.copyWith(fontSize: 15, fontWeight: FontWeight.w600, letterSpacing: 0),
      titleSmall: text.titleSmall?.copyWith(fontSize: 13.5, fontWeight: FontWeight.w600, letterSpacing: 0),
      bodyLarge: text.bodyLarge?.copyWith(fontSize: 14.5, letterSpacing: 0),
      bodyMedium: text.bodyMedium?.copyWith(fontSize: 13.5, letterSpacing: 0, height: 1.4),
      bodySmall: text.bodySmall?.copyWith(fontSize: 12, letterSpacing: 0, color: AppColors.muted, height: 1.4),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: AppColors.navy,
      foregroundColor: Colors.white,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleSpacing: 12,
      titleTextStyle: font.copyWith(fontSize: 16.5, fontWeight: FontWeight.w700, color: Colors.white),
    ),
    cardTheme: const CardThemeData(
      color: AppColors.surface,
      elevation: 0,
      margin: EdgeInsets.only(bottom: 10),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(appRadius)), side: BorderSide(color: AppColors.border)),
    ),
    dividerTheme: const DividerThemeData(color: AppColors.border, thickness: 1, space: 1),
    inputDecorationTheme: InputDecorationThemeData(
      isDense: true,
      filled: true,
      fillColor: AppColors.surface,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      border: field(AppColors.borderStrong),
      enabledBorder: field(AppColors.borderStrong),
      disabledBorder: field(AppColors.border),
      focusedBorder: field(AppColors.primary, 1.6),
      errorBorder: field(AppColors.red),
      focusedErrorBorder: field(AppColors.red, 1.6),
      hintStyle: const TextStyle(color: AppColors.faint, fontSize: 13.5),
      labelStyle: const TextStyle(color: AppColors.muted, fontSize: 13.5),
      helperStyle: const TextStyle(color: AppColors.muted, fontSize: 11.5),
      helperMaxLines: 3,
      errorMaxLines: 3,
      prefixIconColor: AppColors.faint,
      suffixIconColor: AppColors.muted,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(minimumSize: const Size(64, 42), shape: buttonShape, textStyle: buttonText, padding: buttonPadding),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
          minimumSize: const Size(64, 42), shape: buttonShape, textStyle: buttonText, padding: buttonPadding, elevation: 0,
          backgroundColor: AppColors.primary, foregroundColor: Colors.white),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
          minimumSize: const Size(56, 40), shape: buttonShape, textStyle: buttonText, padding: buttonPadding,
          foregroundColor: AppColors.body, backgroundColor: AppColors.surface, side: const BorderSide(color: AppColors.borderStrong)),
    ),
    textButtonTheme: TextButtonThemeData(style: TextButton.styleFrom(minimumSize: const Size(48, 38), shape: buttonShape, textStyle: buttonText)),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(backgroundColor: AppColors.primary, foregroundColor: Colors.white, elevation: 2),
    chipTheme: base.chipTheme.copyWith(
      backgroundColor: AppColors.surface,
      selectedColor: AppColors.primarySoft,
      side: const BorderSide(color: AppColors.border),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(20))),
      labelStyle: font.copyWith(fontSize: 12.5, fontWeight: FontWeight.w500, color: AppColors.body),
      secondaryLabelStyle: font.copyWith(fontSize: 12.5, fontWeight: FontWeight.w600, color: AppColors.primary),
      checkmarkColor: AppColors.primary,
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
      labelPadding: const EdgeInsets.symmetric(horizontal: 6),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: SegmentedButton.styleFrom(
          selectedBackgroundColor: AppColors.primary, selectedForegroundColor: Colors.white, foregroundColor: AppColors.muted,
          backgroundColor: AppColors.surface, side: const BorderSide(color: AppColors.border), shape: buttonShape, textStyle: buttonText),
    ),
    tabBarTheme: TabBarThemeData(
      labelColor: AppColors.primary,
      unselectedLabelColor: AppColors.muted,
      indicatorColor: AppColors.primary,
      indicatorSize: TabBarIndicatorSize.tab,
      dividerColor: AppColors.border,
      labelStyle: font.copyWith(fontSize: 13, fontWeight: FontWeight.w600),
      unselectedLabelStyle: font.copyWith(fontSize: 13, fontWeight: FontWeight.w500),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: AppColors.surface,
      elevation: 0,
      height: 64,
      indicatorColor: AppColors.primarySoft,
      labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
      iconTheme: WidgetStateProperty.resolveWith((s) => IconThemeData(size: 22, color: s.contains(WidgetState.selected) ? AppColors.primary : AppColors.muted)),
      labelTextStyle: WidgetStateProperty.resolveWith((s) => TextStyle(
          fontFamily: 'Roboto', fontSize: 11, height: 1.2, overflow: TextOverflow.ellipsis,
          fontWeight: s.contains(WidgetState.selected) ? FontWeight.w700 : FontWeight.w500,
          color: s.contains(WidgetState.selected) ? AppColors.primary : AppColors.muted)),
    ),
    listTileTheme: ListTileThemeData(
      iconColor: AppColors.muted,
      titleTextStyle: font.copyWith(fontSize: 14, fontWeight: FontWeight.w500, color: AppColors.text),
      subtitleTextStyle: font.copyWith(fontSize: 12.5, height: 1.35, color: AppColors.muted),
      minVerticalPadding: 8,
      horizontalTitleGap: 12,
    ),
    expansionTileTheme: const ExpansionTileThemeData(shape: Border(), collapsedShape: Border(), iconColor: AppColors.primary),
    checkboxTheme: const CheckboxThemeData(side: BorderSide(color: AppColors.borderStrong, width: 1.6)),
    dialogTheme: DialogThemeData(
      backgroundColor: AppColors.surface,
      insetPadding: EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(16))),
      titleTextStyle: font.copyWith(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.text),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: AppColors.surface,
      modalBackgroundColor: AppColors.surface,
      showDragHandle: true,
      dragHandleColor: AppColors.borderStrong,
      dragHandleSize: Size(36, 4),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(18))),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: AppColors.navy,
      contentTextStyle: font.copyWith(fontSize: 13, color: Colors.white),
      actionTextColor: AppColors.navySub,
      shape: buttonShape,
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(color: AppColors.primary, linearTrackColor: AppColors.border),
    popupMenuTheme: const PopupMenuThemeData(
      color: AppColors.surface,
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: _fieldRadius, side: BorderSide(color: AppColors.border)),
    ),
    badgeTheme: const BadgeThemeData(backgroundColor: AppColors.red, textColor: Colors.white),
  );
}
