import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/app/app_state.dart';
import 'package:zenith/domain/insights.dart';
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
  Scene('exercise-info', page: _info, act: _weeks),
  Scene('exercise-info--steps', page: _info, act: _steps),
  Scene('exercise-info--all', page: _info, act: _all),
  Scene('exercise-info--never', page: _never),
  Scene('exercise-info--cardio', page: _cardio),
  Scene('workouts--exercises', page: _library),
];

Future<void> _about(WidgetTester tester) => _tap(tester, 'About Front squat');

Future<void> _equipment(WidgetTester tester) => _tap(tester, 'Equipment');

Widget _info() => const ExerciseInfoPage(id: 'bench-press');
Widget _never() => const ExerciseInfoPage(id: 'plank');
Widget _cardio() => const ExerciseInfoPage(id: 'exercise-bike');

/// The pictures show four weeks.
Future<void> _weeks(WidgetTester tester) async {
  AppState.of(tester.element(find.byType(Scaffold).first)).timeframe.value =
      Timeframe.weeks4;
  await tester.pumpAndSettle();
}

Future<void> _steps(WidgetTester tester) async {
  await _weeks(tester);
  await _tap(tester, 'How to');
}

Future<void> _all(WidgetTester tester) async {
  await _weeks(tester);
  await tester.ensureVisible(find.text('All 17 workouts'));
  await tester.pumpAndSettle();
  await _tap(tester, 'All 17 workouts');
}

Widget _library() => const ExerciseLibraryPage();
