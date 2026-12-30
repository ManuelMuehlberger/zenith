import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/appearance.dart';
import '../theme/zenith_theme.dart';
import '../theme/zenith_tokens.dart';
import '../ui/close_layer.dart';
import 'keyboard_room.dart';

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

  /// The largest size of the system that the pages are made for.
  static const _maxTextScale = 2.0;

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
      // Here, so that sheets, notes and dialogs are inside as well.
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: _maxTextScale,
        // For what opens over a sheet, such as the standing wheel of a field.
        // A page with a layer of its own goes before it.
        child: KeyboardRoom(
          child: _ButtonStrip(child: CloseLayerHost(child: child!)),
        ),
      ),
    ),
    home: home,
  );
}

/// Paints the ground of the three buttons of Android. The system would take the
/// colour that the window had at its start, which is wrong once the appearance
/// changes or differs from the phone.
class _ButtonStrip extends StatelessWidget {
  const _ButtonStrip({required this.child});
  final Widget child;

  /// The line for gestures is lower and has no ground.
  static const _leastHeight = 40.0;

  @override
  Widget build(BuildContext context) {
    final height = MediaQuery.viewPaddingOf(context).bottom;
    final buttons =
        defaultTargetPlatform == TargetPlatform.android &&
        height >= _leastHeight;
    return Stack(
      fit: StackFit.expand,
      children: [
        child,
        if (buttons)
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: height,
            child: IgnorePointer(
              child: ColoredBox(color: context.z.page.withValues(alpha: 0.8)),
            ),
          ),
      ],
    );
  }
}
