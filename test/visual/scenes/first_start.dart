import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/features/first_start/first_start_page.dart';

import '../scene.dart';

Future<void> _tap(WidgetTester tester, String label) async {
  await tester.tap(find.bySemanticsLabel(label).first);
  await tester.pumpAndSettle();
}

Future<void> _name(WidgetTester tester) => _tap(tester, 'Get started');

Future<void> _figure(WidgetTester tester) async {
  await _name(tester);
  await tester.enterText(find.byType(TextField), 'Alex');
  await tester.pump();
  await _tap(tester, 'Continue');
  await _tap(tester, 'Male figure');
}

Future<void> _weight(WidgetTester tester) async {
  await _figure(tester);
  await _tap(tester, 'Continue');
}

Future<void> _gym(WidgetTester tester) async {
  await _weight(tester);
  await _tap(tester, 'Continue');
}

Future<void> _goal(WidgetTester tester) async {
  await _gym(tester);
  await _tap(tester, 'Continue');
}

Future<void> _plan(WidgetTester tester) async {
  await _goal(tester);
  await _tap(tester, 'Continue');
}

Future<void> _picked(WidgetTester tester) async {
  await _plan(tester);
  await _tap(tester, 'Push, pull, legs, 3 workouts ready to use');
}

const firstStartScenes = <Scene>[
  Scene('start-welcome', page: FirstStartPage.new),
  Scene('start-name', page: FirstStartPage.new, act: _name),
  Scene('start-figure', page: FirstStartPage.new, act: _figure),
  Scene('start-weight', page: FirstStartPage.new, act: _weight),
  Scene('start-gym', page: FirstStartPage.new, act: _gym),
  Scene('start-goal', page: FirstStartPage.new, act: _goal),
  Scene('start-plan', page: FirstStartPage.new, act: _plan),
  Scene('start-plan--picked', page: FirstStartPage.new, act: _picked),
];
