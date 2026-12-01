import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

abstract final class AppColors {
  static const Color green = Color(0xFF4ADE80);
  static const Color greenBright = Color(0xFF72F0A5);
  static const Color greenDeep = Color(0xFF0F9E68);
  static const Color mint = Color(0xFFB7F7D3);
  static const Color charcoal = Color(0xFF0A0E0C);
  static const Color darkSurface = Color(0xFF111714);
  static const Color darkSurfaceHigh = Color(0xFF18211C);
  static const Color darkBorder = Color(0xFF27342D);
  static const Color darkText = Color(0xFFF0F6F2);
  static const Color darkMuted = Color(0xFF99ABA1);

  static const Color lightBackground = Color(0xFFF3F7F4);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightBorder = Color(0xFFDDE7E0);
  static const Color lightText = Color(0xFF111A15);
  static const Color lightMuted = Color(0xFF5D6E64);
}

abstract final class AppPalette {
  static bool isDark(BuildContext context) => Theme.of(context).brightness == Brightness.dark;

  static Color surface(BuildContext context) => Theme.of(context).colorScheme.surface;

  static Color card(BuildContext context) =>
      isDark(context) ? AppColors.darkSurfaceHigh : AppColors.lightSurface;

  static Color border(BuildContext context) =>
      isDark(context) ? AppColors.darkBorder : AppColors.lightBorder;

  static Color muted(BuildContext context) =>
      isDark(context) ? AppColors.darkMuted : AppColors.lightMuted;

  static Color elevated(BuildContext context) =>
      isDark(context) ? const Color(0xFF1D2822) : const Color(0xFFF8FBF9);
}

abstract final class AppTheme {
  static ThemeData get dark => _build(Brightness.dark);
  static ThemeData get light => _build(Brightness.light);

  static ThemeData _build(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final seed = isDark ? AppColors.green : AppColors.greenDeep;

    final scheme = ColorScheme.fromSeed(
      seedColor: seed,
      brightness: brightness,
    ).copyWith(
      primary: isDark ? AppColors.green : AppColors.greenDeep,
      onPrimary: isDark ? const Color(0xFF062013) : Colors.white,
      primaryContainer: isDark ? const Color(0xFF143D29) : const Color(0xFFD8F7E5),
      onPrimaryContainer: isDark ? AppColors.mint : const Color(0xFF073A24),
      secondary: isDark ? const Color(0xFF9EE9BF) : const Color(0xFF2E7D5B),
      onSecondary: isDark ? const Color(0xFF062013) : Colors.white,
      surface: isDark ? AppColors.darkSurface : AppColors.lightBackground,
      onSurface: isDark ? AppColors.darkText : AppColors.lightText,
      onSurfaceVariant: isDark ? AppColors.darkMuted : AppColors.lightMuted,
      outline: isDark ? AppColors.darkBorder : AppColors.lightBorder,
      outlineVariant: isDark ? const Color(0xFF1E2A24) : const Color(0xFFE8EFEB),
      error: isDark ? const Color(0xFFFF8A8A) : const Color(0xFFC0392B),
      onError: isDark ? const Color(0xFF2A0505) : Colors.white,
      surfaceContainerHighest: isDark ? const Color(0xFF1C2722) : const Color(0xFFEDF3EF),
      surfaceContainerHigh: isDark ? const Color(0xFF19231E) : const Color(0xFFF2F7F4),
      surfaceContainer: isDark ? const Color(0xFF151E1A) : const Color(0xFFF7FAF8),
    );

    final base = ThemeData(brightness: brightness, colorScheme: scheme, useMaterial3: true);
    final textTheme = base.textTheme.apply(
      fontFamily: 'Manrope',
      bodyColor: scheme.onSurface,
      displayColor: scheme.onSurface,
    );

    final inputFill = isDark ? const Color(0xFF0D1410) : const Color(0xFFF8FBF9);
    final borderColor = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    const radius = BorderRadius.all(Radius.circular(18));

    return base.copyWith(
      scaffoldBackgroundColor: scheme.surface,
      textTheme: textTheme.copyWith(
        displaySmall: textTheme.displaySmall?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -1.0),
        headlineLarge: textTheme.headlineLarge?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -0.9),
        headlineMedium: textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -0.7),
        headlineSmall: textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700, letterSpacing: -0.5),
        titleLarge: textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700, letterSpacing: -0.3),
        titleMedium: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600, letterSpacing: -0.1),
        titleSmall: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
        bodyLarge: textTheme.bodyLarge?.copyWith(height: 1.5),
        bodyMedium: textTheme.bodyMedium?.copyWith(height: 1.45),
        bodySmall: textTheme.bodySmall?.copyWith(height: 1.4),
        labelLarge: textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w600, letterSpacing: 0.1),
        labelMedium: textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w600, letterSpacing: 0.2),
        labelSmall: textTheme.labelSmall?.copyWith(fontWeight: FontWeight.w600, letterSpacing: 0.5),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        iconTheme: IconThemeData(color: scheme.onSurface),
        titleTextStyle: textTheme.titleLarge?.copyWith(color: scheme.onSurface),
        systemOverlayStyle: isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: inputFill,
        contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 17),
        hintStyle: textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
        prefixIconColor: scheme.onSurfaceVariant,
        suffixIconColor: scheme.onSurfaceVariant,
        border: const OutlineInputBorder(borderRadius: radius, borderSide: BorderSide.none),
        enabledBorder: OutlineInputBorder(
          borderRadius: radius,
          borderSide: BorderSide(color: borderColor),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: radius,
          borderSide: BorderSide(color: scheme.primary, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: radius,
          borderSide: BorderSide(color: scheme.error, width: 1.2),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: radius,
          borderSide: BorderSide(color: scheme.error, width: 1.5),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: scheme.primary,
          foregroundColor: scheme.onPrimary,
          minimumSize: const Size(0, 54),
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
          shape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(16))),
          textStyle: textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700, fontSize: 15),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: scheme.onSurface,
          minimumSize: const Size(0, 54),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          side: BorderSide(color: borderColor),
          shape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(16))),
          textStyle: textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w600, fontSize: 15),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: scheme.primary,
          textStyle: textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          foregroundColor: scheme.onSurface,
          shape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(14))),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 70,
        backgroundColor: isDark ? const Color(0xFF0F1512) : Colors.white,
        surfaceTintColor: Colors.transparent,
        indicatorColor: scheme.primary.withValues(alpha: isDark ? 0.16 : 0.12),
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        elevation: 0,
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            color: selected ? scheme.primary : scheme.onSurfaceVariant,
            size: 24,
          );
        }),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return textTheme.labelSmall?.copyWith(
            color: selected ? scheme.primary : scheme.onSurfaceVariant,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
            fontSize: 11.5,
          );
        }),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: isDark ? const Color(0xFF23312A) : const Color(0xFF17251E),
        contentTextStyle: textTheme.bodyMedium?.copyWith(color: Colors.white),
        actionTextColor: isDark ? AppColors.green : AppColors.greenBright,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(14))),
        insetPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: scheme.primary,
        linearTrackColor: scheme.primary.withValues(alpha: 0.14),
        circularTrackColor: scheme.primary.withValues(alpha: 0.14),
      ),
      dividerTheme: DividerThemeData(color: borderColor, thickness: 1, space: 1),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: isDark ? AppColors.darkSurface : Colors.white,
        surfaceTintColor: Colors.transparent,
        modalBackgroundColor: isDark ? AppColors.darkSurface : Colors.white,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        showDragHandle: true,
        dragHandleColor: borderColor,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: isDark ? AppColors.darkSurface : Colors.white,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(24))),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected) ? scheme.onPrimary : scheme.onSurfaceVariant,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? scheme.primary
              : scheme.onSurface.withValues(alpha: 0.12),
        ),
        trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
      ),
      splashFactory: InkRipple.splashFactory,
    );
  }
}
