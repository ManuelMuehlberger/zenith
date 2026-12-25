import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/app/app_state.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/features/strength/exercise_progress_page.dart';
import 'package:zenith/features/strength/strength_page.dart';

import '../scene.dart';

Widget _strength() => const StrengthPage();
Widget _progress() => const ExerciseProgressPage(id: 'bench-press');

Future<void> _tap(WidgetTester tester, Pattern label) async {
  final target = find.bySemanticsLabel(label).first;
  // A row below the fold is scrolled to first.
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

/// The pictures show four weeks.
Future<void> _weeks(WidgetTester tester) async {
  AppState.of(tester.element(find.byType(Scaffold).first)).timeframe.value =
      Timeframe.weeks4;
  await tester.pumpAndSettle();
}

Future<void> _figure(WidgetTester tester) async {
  await _weeks(tester);
  await _tap(tester, 'Show muscles');
}

Future<void> _one(WidgetTester tester) async {
  await _weeks(tester);
  await _tap(tester, RegExp(r'^Bench press, \d'));
}

Future<void> _quads(WidgetTester tester) async {
  await _weeks(tester);
  await _tap(tester, 'Quads');
}

Future<void> _choose(WidgetTester tester) async {
  await _weeks(tester);
  await _tap(tester, 'Choose another lift');
}

const strengthScenes = <Scene>[
  Scene('strength', page: _strength, act: _weeks),
  Scene('strength--figure', page: _strength, act: _figure),
  Scene('strength--one', page: _strength, act: _one),
  Scene('strength--quads', page: _strength, act: _quads),
  Scene('exercise-progress', page: _progress, act: _weeks),
  Scene('exercise-progress--choose', page: _progress, act: _choose),
];
