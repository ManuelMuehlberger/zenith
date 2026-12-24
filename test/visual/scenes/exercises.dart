import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/features/exercises/exercise_info_page.dart';
import 'package:zenith/features/exercises/exercise_library_page.dart';
import 'package:zenith/features/exercises/exercise_picker_page.dart';

import '../scene.dart';

Widget _picker() => const ExercisePickerPage();

Future<void> _tap(WidgetTester tester, String label) async {
  await tester.tap(find.bySemanticsLabel(label).first);
  await tester.pumpAndSettle();
}

/// The first and the fifth row, where the picture has its two marks.
Future<void> _twoAdded(WidgetTester tester) async {
  await _tap(tester, 'Add Barbell row');
  await _tap(tester, 'Add Front squat');
}

Future<void> _none(WidgetTester tester) async {
  await tester.enterText(find.byType(TextField), 'zercher squat');
  await tester.pumpAndSettle();
  FocusManager.instance.primaryFocus?.unfocus();
}

const exercisesScenes = <Scene>[
  Scene('exercise-picker', page: _picker),
  Scene('exercise-picker--two-added', page: _picker, act: _twoAdded),
  Scene('exercise-picker--about', page: _picker, act: _about),
  Scene('exercise-picker--equipment', page: _picker, act: _equipment),
  Scene('exercise-picker-none', page: _picker, act: _none),
  Scene('exercise-info', page: _info),
  Scene('workouts--exercises', page: _library),
];

Future<void> _about(WidgetTester tester) => _tap(tester, 'About Front squat');

Future<void> _equipment(WidgetTester tester) => _tap(tester, 'Equipment');

Widget _info() => const ExerciseInfoPage(id: 'bench-press');

Widget _library() => const ExerciseLibraryPage();
