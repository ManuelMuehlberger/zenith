import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'zenith_tokens.dart';

/// Dark icons in both bars of the system, for the light pages.
/// [SystemUiOverlayStyle.dark] has light ones in the lower bar of Android.
// policy: allow-public-api used by the app and its start.
const zenithBars = SystemUiOverlayStyle(
  statusBarBrightness: Brightness.light,
  statusBarIconBrightness: Brightness.dark,
  systemNavigationBarIconBrightness: Brightness.dark,
);

/// The theme of the new app. Light only for now.
// policy: allow-public-api redesign contract
ThemeData zenithTheme() {
  const colors = ZColors.light;
  final textTheme = const TextTheme(
    displayLarge: ZText.number,
    headlineMedium: ZText.title,
    titleLarge: ZText.heading,
    titleMedium: ZText.label,
    bodyLarge: ZText.body,
    bodyMedium: ZText.body,
    bodySmall: ZText.small,
    labelLarge: ZText.label,
    labelMedium: ZText.smallStrong,
    labelSmall: ZText.tiny,
  ).apply(bodyColor: colors.ink, displayColor: colors.ink);

  return ThemeData(
    useMaterial3: true,
    brightness: Brightness.light,
    fontFamily: ZText.body.fontFamily,
    colorScheme: ColorScheme.light(
      primary: colors.ink,
      onPrimary: colors.onSelected,
      secondary: colors.accent,
      onSecondary: colors.onAccent,
      surface: colors.page,
      onSurface: colors.ink,
      error: colors.danger,
    ),
    scaffoldBackgroundColor: colors.page,
    canvasColor: colors.page,
    textTheme: textTheme,
    splashFactory: NoSplash.splashFactory,
    splashColor: colors.page.withValues(alpha: 0),
    highlightColor: colors.page.withValues(alpha: 0),
    hoverColor: colors.page.withValues(alpha: 0),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: colors.ink,
      selectionColor: colors.peach,
      selectionHandleColor: colors.ink,
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: colors.card,
      modalBackgroundColor: colors.card,
      modalBarrierColor: colors.backdrop,
      surfaceTintColor: colors.card.withValues(alpha: 0),
    ),
    pageTransitionsTheme: PageTransitionsTheme(
      builders: {
        TargetPlatform.android: const ZPageTransitionsBuilder(),
        TargetPlatform.iOS:
            const PageTransitionsTheme().builders[TargetPlatform.iOS]!,
      },
    ),
    extensions: const [colors],
  );
}

/// Android: a page comes in from [distance] to the right and fades in.
// policy: allow-public-api redesign contract
class ZPageTransitionsBuilder extends PageTransitionsBuilder {
  const ZPageTransitionsBuilder();

  static const double distance = 28;

  @override
  Duration get transitionDuration => ZMotion.page;

  @override
  Duration get reverseTransitionDuration => ZMotion.page;

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (ZMotion.calm(context)) return child;
    final eased = animation.drive(CurveTween(curve: Curves.easeOut));
    return AnimatedBuilder(
      animation: eased,
      child: child,
      builder: (context, child) => Opacity(
        opacity: eased.value,
        child: Transform.translate(
          offset: Offset(distance * (1 - eased.value), 0),
          child: child,
        ),
      ),
    );
  }
}

var _fontLicenseRegistered = false;

/// Adds the licence of Archivo to the licence page, once.
// policy: allow-public-api redesign contract
void registerFontLicense() {
  if (_fontLicenseRegistered) return;
  _fontLicenseRegistered = true;
  LicenseRegistry.addLicense(() async* {
    final text = await rootBundle.loadString('assets/fonts/OFL.txt');
    yield LicenseEntryWithLineBreaks(const ['Archivo'], text);
  });
}
