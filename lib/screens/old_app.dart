import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../services/user_service.dart';
import '../theme/app_theme.dart';
import 'app_wrapper.dart';

/// The old app. Nothing starts it anymore, it is removed with its screens.
// policy: allow-public-api kept for its test until the old screens go.
class WorkoutTrackerApp extends StatelessWidget {
  const WorkoutTrackerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: UserService.instance,
      builder: (context, _) {
        final preference = AppThemePreference.fromStorage(
          UserService.instance.currentProfile?.theme,
        );

        return MaterialApp(
          title: 'Workout Tracker',
          theme: AppTheme.light,
          darkTheme: AppTheme.dark,
          themeMode: preference.themeMode,
          builder: (context, child) {
            final brightness = Theme.of(context).brightness;
            final overlayStyle = brightness == Brightness.dark
                ? SystemUiOverlayStyle.light
                : SystemUiOverlayStyle.dark;

            return AnnotatedRegion<SystemUiOverlayStyle>(
              value: overlayStyle,
              // pull_down_button, fl_chart and confetti still use the SDK's
              // Material and Cupertino libraries. Without the bridge their
              // widgets get the default theme. Remove once they have moved.
              // ignore: deprecated_member_use
              child: MaterialUiCompatibilityBridge(
                child: child ?? const SizedBox.shrink(),
              ),
            );
          },
          home: const AppWrapper(),
          debugShowCheckedModeBanner: false,
        );
      },
    );
  }
}
