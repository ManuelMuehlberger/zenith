import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';

enum AppThemePreference {
  system('system', 'System', ThemeMode.system),
  light('light', 'Light', ThemeMode.light),
  dark('dark', 'Dark', ThemeMode.dark);

  const AppThemePreference(this.storageValue, this.label, this.themeMode);

  final String storageValue;
  final String label;
  final ThemeMode themeMode;

  static AppThemePreference fromStorage(String? value) {
    for (final preference in values) {
      if (preference.storageValue == value) {
        return preference;
      }
    }
    return AppThemePreference.system;
  }
}

@immutable
// policy: allow-public-api theme palette contract consumed by app theme tokens.
class AppThemePalette {
  const AppThemePalette({
    required this.background,
    required this.surface,
    required this.surfaceAlt,
    required this.field,
    required this.dockEdgeFade,
    required this.dockSurface,
    required this.dockSurfaceTop,
    required this.dockOutline,
    required this.dockSelected,
    required this.dockUnselected,
    required this.overlayStrong,
    required this.overlayMedium,
    required this.overlaySoft,
    required this.outline,
    required this.textPrimary,
    required this.textSecondary,
    required this.textTertiary,
    required this.accent,
    required this.onAccent,
    required this.success,
    required this.warning,
    required this.info,
    required this.danger,
    required this.shadow,
    required this.transparent,
  });

  final Color background;
  final Color surface;
  final Color surfaceAlt;
  final Color field;
  final Color dockEdgeFade;
  final Color dockSurface;
  final Color dockSurfaceTop;
  final Color dockOutline;
  final Color dockSelected;
  final Color dockUnselected;
  final Color overlayStrong;
  final Color overlayMedium;
  final Color overlaySoft;
  final Color outline;
  final Color textPrimary;
  final Color textSecondary;
  final Color textTertiary;
  final Color accent;
  final Color onAccent;
  final Color success;
  final Color warning;
  final Color info;
  final Color danger;
  final Color shadow;
  final Color transparent;
}

class AppThemeColors {
  AppThemeColors._();

  static const Color clear = Color(0x00000000);
  static const Color transparent = Color(0x00000000);

  static const AppThemePalette light = AppThemePalette(
    background: Color(0xFFF5F5F7),
    surface: Color(0xFFFFFFFF),
    surfaceAlt: Color(0xFFFFFFFF),
    field: Color(0xFFECEEF2),
    dockEdgeFade: Color(0xFFFFFFFF),
    dockSurface: Color(0xEAE8F4FF),
    dockSurfaceTop: Color(0xFFFFFFFF),
    dockOutline: Color(0x2E1D4F91),
    dockSelected: Color(0xFF075FCA),
    dockUnselected: Color(0xFF475467),
    overlayStrong: Color(0xF2FFFFFF),
    overlayMedium: Color(0xD9FFFFFF),
    overlaySoft: Color(0x99FFFFFF),
    outline: Color(0x1F101828),
    textPrimary: Color(0xFF101828),
    textSecondary: Color(0xFF667085),
    textTertiary: Color(0xFF98A2B3),
    accent: Color(0xFF0A6CDB),
    onAccent: Color(0xFFFFFFFF),
    success: Color(0xFF34C759),
    warning: Color(0xFFFF9F0A),
    info: Color(0xFF5BB8FF),
    danger: Color(0xFFFF453A),
    shadow: Color(0x14000000),
    transparent: Color(0x00000000),
  );

  static const AppThemePalette dark = AppThemePalette(
    background: Color(0xFF000000),
    surface: Color(0xFF212121),
    surfaceAlt: Color(0xFF1A1A1A),
    field: Color(0xFF2C2C2E),
    dockEdgeFade: Color(0xFF000000),
    dockSurface: Color(0xB72A3541),
    dockSurfaceTop: Color(0xBD414A55),
    dockOutline: Color(0x7AC6E2FF),
    dockSelected: Color(0xFF76B9FF),
    dockUnselected: Color(0xFFB0B0B0),
    overlayStrong: Color(0xCC000000),
    overlayMedium: Color(0x8A000000),
    overlaySoft: Color(0x33000000),
    outline: Color(0x59FFFFFF),
    textPrimary: Color(0xFFFFFFFF),
    textSecondary: Color(0xFFB0B0B0),
    textTertiary: Color(0xFF8A8A8A),
    accent: Color(0xFF76B9FF),
    onAccent: Color(0xFFFFFFFF),
    success: Color(0xFF34C759),
    warning: Color(0xFFFF9F0A),
    info: Color(0xFF8BD3FF),
    danger: Color(0xFFFF453A),
    shadow: Color(0x2E000000),
    transparent: Color(0x00000000),
  );
}

class AppTextStyles {
  AppTextStyles._();

  static TextTheme theme(AppThemePalette palette) {
    return TextTheme(
      displayLarge: TextStyle(
        fontSize: 36,
        fontWeight: FontWeight.w800,
        color: palette.textPrimary,
        height: 1.15,
      ),
      displaySmall: TextStyle(
        fontSize: 32,
        fontWeight: FontWeight.w700,
        color: palette.textPrimary,
        height: 1.2,
      ),
      headlineSmall: TextStyle(
        fontSize: 28,
        fontWeight: FontWeight.w700,
        color: palette.textPrimary,
        height: 1.2,
      ),
      titleLarge: TextStyle(
        fontSize: 20,
        fontWeight: FontWeight.w600,
        color: palette.textPrimary,
      ),
      titleMedium: TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.w600,
        color: palette.textPrimary,
      ),
      titleSmall: TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w500,
        color: palette.textPrimary,
      ),
      bodyLarge: TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w400,
        color: palette.textPrimary,
      ),
      bodyMedium: TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w400,
        color: palette.textSecondary,
      ),
      bodySmall: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w400,
        color: palette.textTertiary,
      ),
      labelLarge: TextStyle(
        fontSize: 17,
        fontWeight: FontWeight.w600,
        color: palette.accent,
      ),
      labelMedium: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w500,
        color: palette.textSecondary,
      ),
      labelSmall: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w400,
        color: palette.textTertiary,
      ),
    );
  }
}

@immutable
class AppThemeTokens extends ThemeExtension<AppThemeTokens> {
  const AppThemeTokens({
    required this.surfaceAlt,
    required this.field,
    required this.dockEdgeFade,
    required this.dockSurface,
    required this.dockSurfaceTop,
    required this.dockOutline,
    required this.dockSelected,
    required this.dockUnselected,
    required this.overlayStrong,
    required this.overlayMedium,
    required this.overlaySoft,
    required this.textPrimary,
    required this.textSecondary,
    required this.textTertiary,
    required this.success,
    required this.warning,
    required this.info,
    required this.achievementWorkout10,
    required this.achievementWorkout50,
    required this.achievementWorkout100,
    required this.achievementWorkout200,
    required this.achievementStreak3,
    required this.achievementStreak7,
    required this.balanceZoneLow,
    required this.balanceZoneMedium,
    required this.balanceZoneHigh,
    required this.balanceSegmentChest,
    required this.balanceSegmentBack,
    required this.balanceSegmentShoulders,
    required this.balanceSegmentArms,
    required this.balanceSegmentCore,
    required this.balanceSegmentGlutes,
    required this.balanceSegmentLegs,
    required this.shadow,
    required this.transparent,
  });

  final Color surfaceAlt;
  final Color field;
  final Color dockEdgeFade;
  final Color dockSurface;
  final Color dockSurfaceTop;
  final Color dockOutline;
  final Color dockSelected;
  final Color dockUnselected;
  final Color overlayStrong;
  final Color overlayMedium;
  final Color overlaySoft;
  final Color textPrimary;
  final Color textSecondary;
  final Color textTertiary;
  final Color success;
  final Color warning;
  final Color info;
  final Color achievementWorkout10;
  final Color achievementWorkout50;
  final Color achievementWorkout100;
  final Color achievementWorkout200;
  final Color achievementStreak3;
  final Color achievementStreak7;
  final Color balanceZoneLow;
  final Color balanceZoneMedium;
  final Color balanceZoneHigh;
  final Color balanceSegmentChest;
  final Color balanceSegmentBack;
  final Color balanceSegmentShoulders;
  final Color balanceSegmentArms;
  final Color balanceSegmentCore;
  final Color balanceSegmentGlutes;
  final Color balanceSegmentLegs;
  final Color shadow;
  final Color transparent;

  @override
  AppThemeTokens copyWith({
    Color? surfaceAlt,
    Color? field,
    Color? dockEdgeFade,
    Color? dockSurface,
    Color? dockSurfaceTop,
    Color? dockOutline,
    Color? dockSelected,
    Color? dockUnselected,
    Color? overlayStrong,
    Color? overlayMedium,
    Color? overlaySoft,
    Color? textPrimary,
    Color? textSecondary,
    Color? textTertiary,
    Color? success,
    Color? warning,
    Color? info,
    Color? achievementWorkout10,
    Color? achievementWorkout50,
    Color? achievementWorkout100,
    Color? achievementWorkout200,
    Color? achievementStreak3,
    Color? achievementStreak7,
    Color? balanceZoneLow,
    Color? balanceZoneMedium,
    Color? balanceZoneHigh,
    Color? balanceSegmentChest,
    Color? balanceSegmentBack,
    Color? balanceSegmentShoulders,
    Color? balanceSegmentArms,
    Color? balanceSegmentCore,
    Color? balanceSegmentGlutes,
    Color? balanceSegmentLegs,
    Color? shadow,
    Color? transparent,
  }) {
    return AppThemeTokens(
      surfaceAlt: surfaceAlt ?? this.surfaceAlt,
      field: field ?? this.field,
      dockEdgeFade: dockEdgeFade ?? this.dockEdgeFade,
      dockSurface: dockSurface ?? this.dockSurface,
      dockSurfaceTop: dockSurfaceTop ?? this.dockSurfaceTop,
      dockOutline: dockOutline ?? this.dockOutline,
      dockSelected: dockSelected ?? this.dockSelected,
      dockUnselected: dockUnselected ?? this.dockUnselected,
      overlayStrong: overlayStrong ?? this.overlayStrong,
      overlayMedium: overlayMedium ?? this.overlayMedium,
      overlaySoft: overlaySoft ?? this.overlaySoft,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textTertiary: textTertiary ?? this.textTertiary,
      success: success ?? this.success,
      warning: warning ?? this.warning,
      info: info ?? this.info,
      achievementWorkout10: achievementWorkout10 ?? this.achievementWorkout10,
      achievementWorkout50: achievementWorkout50 ?? this.achievementWorkout50,
      achievementWorkout100:
          achievementWorkout100 ?? this.achievementWorkout100,
      achievementWorkout200:
          achievementWorkout200 ?? this.achievementWorkout200,
      achievementStreak3: achievementStreak3 ?? this.achievementStreak3,
      achievementStreak7: achievementStreak7 ?? this.achievementStreak7,
      balanceZoneLow: balanceZoneLow ?? this.balanceZoneLow,
      balanceZoneMedium: balanceZoneMedium ?? this.balanceZoneMedium,
      balanceZoneHigh: balanceZoneHigh ?? this.balanceZoneHigh,
      balanceSegmentChest: balanceSegmentChest ?? this.balanceSegmentChest,
      balanceSegmentBack: balanceSegmentBack ?? this.balanceSegmentBack,
      balanceSegmentShoulders:
          balanceSegmentShoulders ?? this.balanceSegmentShoulders,
      balanceSegmentArms: balanceSegmentArms ?? this.balanceSegmentArms,
      balanceSegmentCore: balanceSegmentCore ?? this.balanceSegmentCore,
      balanceSegmentGlutes: balanceSegmentGlutes ?? this.balanceSegmentGlutes,
      balanceSegmentLegs: balanceSegmentLegs ?? this.balanceSegmentLegs,
      shadow: shadow ?? this.shadow,
      transparent: transparent ?? this.transparent,
    );
  }

  @override
  AppThemeTokens lerp(ThemeExtension<AppThemeTokens>? other, double t) {
    if (other is! AppThemeTokens) {
      return this;
    }

    return AppThemeTokens(
      surfaceAlt: Color.lerp(surfaceAlt, other.surfaceAlt, t) ?? surfaceAlt,
      field: Color.lerp(field, other.field, t) ?? field,
      dockEdgeFade:
          Color.lerp(dockEdgeFade, other.dockEdgeFade, t) ?? dockEdgeFade,
      dockSurface: Color.lerp(dockSurface, other.dockSurface, t) ?? dockSurface,
      dockSurfaceTop:
          Color.lerp(dockSurfaceTop, other.dockSurfaceTop, t) ?? dockSurfaceTop,
      dockOutline: Color.lerp(dockOutline, other.dockOutline, t) ?? dockOutline,
      dockSelected:
          Color.lerp(dockSelected, other.dockSelected, t) ?? dockSelected,
      dockUnselected:
          Color.lerp(dockUnselected, other.dockUnselected, t) ?? dockUnselected,
      overlayStrong:
          Color.lerp(overlayStrong, other.overlayStrong, t) ?? overlayStrong,
      overlayMedium:
          Color.lerp(overlayMedium, other.overlayMedium, t) ?? overlayMedium,
      overlaySoft: Color.lerp(overlaySoft, other.overlaySoft, t) ?? overlaySoft,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t) ?? textPrimary,
      textSecondary:
          Color.lerp(textSecondary, other.textSecondary, t) ?? textSecondary,
      textTertiary:
          Color.lerp(textTertiary, other.textTertiary, t) ?? textTertiary,
      success: Color.lerp(success, other.success, t) ?? success,
      warning: Color.lerp(warning, other.warning, t) ?? warning,
      info: Color.lerp(info, other.info, t) ?? info,
      achievementWorkout10:
          Color.lerp(achievementWorkout10, other.achievementWorkout10, t) ??
          achievementWorkout10,
      achievementWorkout50:
          Color.lerp(achievementWorkout50, other.achievementWorkout50, t) ??
          achievementWorkout50,
      achievementWorkout100:
          Color.lerp(achievementWorkout100, other.achievementWorkout100, t) ??
          achievementWorkout100,
      achievementWorkout200:
          Color.lerp(achievementWorkout200, other.achievementWorkout200, t) ??
          achievementWorkout200,
      achievementStreak3:
          Color.lerp(achievementStreak3, other.achievementStreak3, t) ??
          achievementStreak3,
      achievementStreak7:
          Color.lerp(achievementStreak7, other.achievementStreak7, t) ??
          achievementStreak7,
      balanceZoneLow:
          Color.lerp(balanceZoneLow, other.balanceZoneLow, t) ?? balanceZoneLow,
      balanceZoneMedium:
          Color.lerp(balanceZoneMedium, other.balanceZoneMedium, t) ??
          balanceZoneMedium,
      balanceZoneHigh:
          Color.lerp(balanceZoneHigh, other.balanceZoneHigh, t) ??
          balanceZoneHigh,
      balanceSegmentChest:
          Color.lerp(balanceSegmentChest, other.balanceSegmentChest, t) ??
          balanceSegmentChest,
      balanceSegmentBack:
          Color.lerp(balanceSegmentBack, other.balanceSegmentBack, t) ??
          balanceSegmentBack,
      balanceSegmentShoulders:
          Color.lerp(
            balanceSegmentShoulders,
            other.balanceSegmentShoulders,
            t,
          ) ??
          balanceSegmentShoulders,
      balanceSegmentArms:
          Color.lerp(balanceSegmentArms, other.balanceSegmentArms, t) ??
          balanceSegmentArms,
      balanceSegmentCore:
          Color.lerp(balanceSegmentCore, other.balanceSegmentCore, t) ??
          balanceSegmentCore,
      balanceSegmentGlutes:
          Color.lerp(balanceSegmentGlutes, other.balanceSegmentGlutes, t) ??
          balanceSegmentGlutes,
      balanceSegmentLegs:
          Color.lerp(balanceSegmentLegs, other.balanceSegmentLegs, t) ??
          balanceSegmentLegs,
      shadow: Color.lerp(shadow, other.shadow, t) ?? shadow,
      transparent: Color.lerp(transparent, other.transparent, t) ?? transparent,
    );
  }
}

class AppTheme {
  AppTheme._();

  static const double mainDockHeight = 64;
  static const double mainDockOffset = 18;
  static const double mainDockMaxWidth = 420;
  static const double mainDockBlurSigma = 6;
  static const double mainDockEdgeFadeMidStop = 0.6;
  static const double mainDockEdgeFadeShoulderOpacity = 0.12;
  static const double mainDockEdgeFadeBottomOpacity = 0.78;
  static const double mainDockIconSize = 28;
  static const double mainDockSelectedIconSize = 30;
  static const double mainDockPrimaryWidth = 236;
  static const double mainDockCompactWidth = 188;
  static const double mainDockActionSize = 64;
  static const double mainDockActionGap = 14;
  static const BorderRadius mainDockBorderRadius = BorderRadius.all(
    Radius.circular(28),
  );
  static const BorderRadius workoutCardBorderRadius = mainDockBorderRadius;
  static const double mainDockClearance = mainDockHeight + mainDockOffset;

  static final AppThemeTokens lightTokens = AppThemeTokens(
    surfaceAlt: AppThemeColors.light.surfaceAlt,
    field: AppThemeColors.light.field,
    dockEdgeFade: AppThemeColors.light.dockEdgeFade,
    dockSurface: AppThemeColors.light.dockSurface,
    dockSurfaceTop: AppThemeColors.light.dockSurfaceTop,
    dockOutline: AppThemeColors.light.dockOutline,
    dockSelected: AppThemeColors.light.dockSelected,
    dockUnselected: AppThemeColors.light.dockUnselected,
    overlayStrong: AppThemeColors.light.overlayStrong,
    overlayMedium: AppThemeColors.light.overlayMedium,
    overlaySoft: AppThemeColors.light.overlaySoft,
    textPrimary: AppThemeColors.light.textPrimary,
    textSecondary: AppThemeColors.light.textSecondary,
    textTertiary: AppThemeColors.light.textTertiary,
    success: AppThemeColors.light.success,
    warning: AppThemeColors.light.warning,
    info: AppThemeColors.light.info,
    achievementWorkout10: const Color(0xFF26A69A),
    achievementWorkout50: const Color(0xFF8B6A45),
    achievementWorkout100: const Color(0xFF00A6B8),
    achievementWorkout200: const Color(0xFFE53935),
    achievementStreak3: const Color(0xFF34C759),
    achievementStreak7: const Color(0xFF7E57C2),
    balanceZoneLow: const Color(0xFFE5484D),
    balanceZoneMedium: const Color(0xFFE68A00),
    balanceZoneHigh: const Color(0xFF24A148),
    balanceSegmentChest: const Color(0xFFE5484D),
    balanceSegmentBack: const Color(0xFF1D6FD6),
    balanceSegmentShoulders: const Color(0xFF8B5CF6),
    balanceSegmentArms: const Color(0xFFD97706),
    balanceSegmentCore: const Color(0xFF0F9F8F),
    balanceSegmentGlutes: const Color(0xFFDB2777),
    balanceSegmentLegs: const Color(0xFF16A34A),
    shadow: AppThemeColors.light.shadow,
    transparent: AppThemeColors.light.transparent,
  );

  static final AppThemeTokens darkTokens = AppThemeTokens(
    surfaceAlt: AppThemeColors.dark.surfaceAlt,
    field: AppThemeColors.dark.field,
    dockEdgeFade: AppThemeColors.dark.dockEdgeFade,
    dockSurface: AppThemeColors.dark.dockSurface,
    dockSurfaceTop: AppThemeColors.dark.dockSurfaceTop,
    dockOutline: AppThemeColors.dark.dockOutline,
    dockSelected: AppThemeColors.dark.dockSelected,
    dockUnselected: AppThemeColors.dark.dockUnselected,
    overlayStrong: AppThemeColors.dark.overlayStrong,
    overlayMedium: AppThemeColors.dark.overlayMedium,
    overlaySoft: AppThemeColors.dark.overlaySoft,
    textPrimary: AppThemeColors.dark.textPrimary,
    textSecondary: AppThemeColors.dark.textSecondary,
    textTertiary: AppThemeColors.dark.textTertiary,
    success: AppThemeColors.dark.success,
    warning: AppThemeColors.dark.warning,
    info: AppThemeColors.dark.info,
    achievementWorkout10: const Color(0xFF26A69A),
    achievementWorkout50: const Color(0xFF8B6A45),
    achievementWorkout100: const Color(0xFF00A6B8),
    achievementWorkout200: const Color(0xFFE53935),
    achievementStreak3: const Color(0xFF34C759),
    achievementStreak7: const Color(0xFF7E57C2),
    balanceZoneLow: const Color(0xFFFF6B6B),
    balanceZoneMedium: const Color(0xFFFFB74D),
    balanceZoneHigh: const Color(0xFF4ADE80),
    balanceSegmentChest: const Color(0xFFFF6B6B),
    balanceSegmentBack: const Color(0xFF5AA9FF),
    balanceSegmentShoulders: const Color(0xFFC084FC),
    balanceSegmentArms: const Color(0xFFFBBF24),
    balanceSegmentCore: const Color(0xFF2DD4BF),
    balanceSegmentGlutes: const Color(0xFFF472B6),
    balanceSegmentLegs: const Color(0xFF86EFAC),
    shadow: AppThemeColors.dark.shadow,
    transparent: AppThemeColors.dark.transparent,
  );

  static ThemeData _buildTheme(
    AppThemePalette palette,
    Brightness brightness,
    AppThemeTokens tokens,
  ) {
    final colorScheme = ColorScheme(
      brightness: brightness,
      primary: palette.accent,
      onPrimary: palette.onAccent,
      secondary: palette.accent,
      onSecondary: palette.onAccent,
      error: palette.danger,
      onError: palette.onAccent,
      surface: palette.surface,
      onSurface: palette.textPrimary,
    );
    final textTheme = AppTextStyles.theme(palette);

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      splashFactory: InkRipple.splashFactory,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: palette.background,
      textTheme: textTheme,
      dividerColor: palette.outline,
      appBarTheme: AppBarTheme(
        backgroundColor: palette.background,
        foregroundColor: palette.textPrimary,
        elevation: 0,
        surfaceTintColor: AppThemeColors.clear,
      ),
      cardTheme: CardThemeData(
        color: palette.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        surfaceTintColor: AppThemeColors.clear,
      ),
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        backgroundColor: AppThemeColors.clear,
        selectedItemColor: palette.accent,
        unselectedItemColor: palette.textSecondary,
        type: BottomNavigationBarType.fixed,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: palette.accent,
          foregroundColor: palette.onAccent,
          elevation: 0,
          textStyle: textTheme.titleMedium,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: palette.accent,
          foregroundColor: palette.onAccent,
          textStyle: textTheme.titleMedium,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: palette.textSecondary,
          textStyle: textTheme.titleMedium?.copyWith(
            color: palette.textSecondary,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
      ),
      cupertinoOverrideTheme: NoDefaultCupertinoThemeData(
        brightness: brightness,
        primaryColor: palette.accent,
        scaffoldBackgroundColor: palette.background,
        barBackgroundColor: palette.background,
        textTheme: CupertinoTextThemeData(
          primaryColor: palette.accent,
          textStyle: textTheme.bodyLarge,
        ),
      ),
      extensions: <ThemeExtension<dynamic>>[tokens],
    );
  }

  static final ThemeData light = _buildTheme(
    AppThemeColors.light,
    Brightness.light,
    lightTokens,
  );

  static final ThemeData dark = _buildTheme(
    AppThemeColors.dark,
    Brightness.dark,
    darkTokens,
  );

  static AppThemeTokens tokensFor(Brightness brightness) {
    return brightness == Brightness.dark ? darkTokens : lightTokens;
  }
}

extension AppThemeContext on BuildContext {
  ColorScheme get appScheme => Theme.of(this).colorScheme;

  TextTheme get appText => Theme.of(this).textTheme;

  AppThemeTokens get appColors =>
      Theme.of(this).extension<AppThemeTokens>() ??
      AppTheme.tokensFor(Theme.of(this).brightness);
}
