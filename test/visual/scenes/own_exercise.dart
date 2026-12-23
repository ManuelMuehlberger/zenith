import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/features/own_exercise/own_exercise_page.dart';

import '../scene.dart';

Widget _page() => const OwnExercisePage(name: 'Zercher squat');

Future<void> _tap(WidgetTester tester, String label) async {
  await tester.tap(find.bySemanticsLabel(label).first);
  await tester.pumpAndSettle();
}

/// The middle of the box around one muscle can lie on another.
Future<void> _muscle(WidgetTester tester, String label) async {
  tester.semantics.tap(find.semantics.byLabel(label).first);
  await tester.pumpAndSettle();
}

Future<void> _mainActive(WidgetTester tester) async {
  await _muscle(tester, 'Quads');
  await _muscle(tester, 'Glutes');
  await _muscle(tester, 'Core');
  await _tap(tester, 'Barbell');
  await _tap(tester, 'Main muscle');
}

Future<void> _filled(WidgetTester tester) async {
  await _mainActive(tester);
  await _tap(tester, 'Helping muscles');
}

Future<void> _cardio(WidgetTester tester) async {
  await tester.enterText(find.byType(TextField).first, 'Stair climber');
  FocusManager.instance.primaryFocus?.unfocus();
  await _tap(tester, 'Cardio');
  await _tap(tester, 'Machine');
}

const ownExerciseScenes = <Scene>[
  Scene('exercise-own', page: _page, act: _filled),
  Scene('exercise-own--main-active', page: _page, act: _mainActive),
  Scene('exercise-own-cardio', page: _page, act: _cardio),
];
