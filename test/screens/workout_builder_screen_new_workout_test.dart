import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:zenith/screens/main_screen.dart';
import 'package:zenith/screens/create_workout_screen.dart';
import 'package:zenith/services/app_navigation_service.dart';
import 'package:zenith/services/database_helper.dart';
import 'package:zenith/services/exercise_service.dart';
import 'package:zenith/theme/app_theme.dart';

void main() {
  late Directory documents;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    documents = Directory.systemTemp.createTempSync('zenith_builder');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (_) async => documents.path,
        );
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfiNoIsolate;
    await ExerciseService.instance.loadExercises();
  });

  tearDownAll(() async {
    await DatabaseHelper().close();
    documents.deleteSync(recursive: true);
  });

  /// Lets database work finish and animations run.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 20; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 200));
    }
  }

  testWidgets('a workout created with the dock button is listed at once', (
    tester,
  ) async {
    AppNavigationService.instance.goToTab(1);
    await tester.pumpWidget(
      MaterialApp(theme: AppTheme.light, home: const MainScreen()),
    );
    await settle(tester);

    await tester.tap(find.byIcon(Icons.add_rounded).last);
    await settle(tester);
    final create = tester.state(find.byType(CreateWorkoutScreen)) as dynamic;
    create.addExerciseForTest(ExerciseService.instance.exercises.first);
    await tester.enterText(find.byType(EditableText).first, 'Dock Created');
    await tester.pump();
    await tester.tap(find.text('Save'));
    await settle(tester);

    expect(find.byType(CreateWorkoutScreen), findsNothing);
    expect(find.text('Dock Created'), findsOneWidget);
  });
}
