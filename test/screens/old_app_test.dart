// Third-party packages that have not moved to material_ui yet read the theme
// through the deprecated SDK library, so this test has to do the same.
// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart' as legacy;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zenith/screens/old_app.dart';
import 'package:zenith/screens/app_wrapper.dart';
import 'package:zenith/theme/app_theme.dart';

void main() {
  testWidgets('packages still on the SDK widgets see the app colors', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});

    await tester.pumpWidget(const WorkoutTrackerApp());

    final context = tester.element(find.byType(AppWrapper));
    expect(
      legacy.Theme.of(context).colorScheme.primary,
      AppTheme.light.colorScheme.primary,
    );
  });
}
