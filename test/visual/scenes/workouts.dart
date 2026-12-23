import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/dev/sample_stores.dart';

import '../scene.dart';

Future<void> _tap(WidgetTester tester, String label) async {
  await tester.tap(find.bySemanticsLabel(label).first);
  await tester.pumpAndSettle();
}

/// The pictures show the tab with its bars, so the app opens on it.
Future<void> _tab(WidgetTester tester) => _tap(tester, 'Workouts');

Future<void> _other(WidgetTester tester) async {
  await _tab(tester);
  await _tap(tester, 'Pull day, Sat 19 Dec');
}

Future<void> _add(WidgetTester tester) async {
  await _tab(tester);
  await _tap(tester, 'New workout or folder');
}

Future<void> _folder(WidgetTester tester) async {
  await _tab(tester);
  await _tap(tester, 'Travel, 2 workouts');
}

Future<void> _editFolder(WidgetTester tester) async {
  await _folder(tester);
  await _tap(tester, 'Edit folder Travel');
}

const workoutsScenes = <Scene>[
  Scene('workouts', act: _tab),
  Scene('workouts--add-menu', act: _add),
  Scene('workouts--other-card', act: _other),
  Scene('workouts-folder', act: _folder),
  Scene('workouts-folder--edit-folder', act: _editFolder),
  Scene('running-workouts', variant: SampleVariant.running, act: _tab),
];
