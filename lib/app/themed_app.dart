import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/appearance.dart';
import '../theme/zenith_theme.dart';

/// The app around the pages, light or dark. The start and the app itself share
/// it, so that nothing changes its colour between them.
class ThemedApp extends StatelessWidget {
  const ThemedApp({
    required this.appearance,
    required this.home,
    this.navigatorKey,
    super.key,
  });
  final Appearance appearance;
  final Widget home;
  final GlobalKey<NavigatorState>? navigatorKey;

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Zenith',
    navigatorKey: navigatorKey,
    theme: zenithTheme(),
    darkTheme: zenithTheme(Brightness.dark),
    themeMode: switch (appearance) {
      Appearance.automatic => ThemeMode.system,
      Appearance.light => ThemeMode.light,
      Appearance.dark => ThemeMode.dark,
    },
    // The roles cannot be mixed, so the theme around them does not fade.
    themeAnimationStyle: AnimationStyle.noAnimation,
    debugShowCheckedModeBanner: false,
    // The theme in use decides, which need not be the one of the phone.
    builder: (context, child) => AnnotatedRegion<SystemUiOverlayStyle>(
      value: zenithBars(Theme.of(context).brightness),
      child: child!,
    ),
    home: home,
  );
}
