import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/features/profile/profile_page.dart';

import '../scene.dart';

Future<void> _tap(WidgetTester tester, Pattern label) async {
  await tester.tap(find.bySemanticsLabel(label).first);
  await tester.pumpAndSettle();
}

/// The pictures show the male figure.
Future<void> _edit(WidgetTester tester) async {
  await _tap(tester, RegExp('Edit profile'));
  await _tap(tester, 'Male');
}

Future<void> _rest(WidgetTester tester) =>
    _tap(tester, RegExp('^Rest between sets'));

Future<void> _unit(WidgetTester tester) => _tap(tester, RegExp('^Weight unit'));

Future<void> _goal(WidgetTester tester) => _tap(tester, RegExp('^Weekly goal'));

Future<void> _saved(WidgetTester tester) => _tap(tester, 'Save a backup');

const profileScenes = <Scene>[
  Scene('profile', page: ProfilePage.new),
  Scene('profile-edit', page: ProfilePage.new, act: _edit),
  Scene('profile--rest', page: ProfilePage.new, act: _rest),
  Scene('profile--unit', page: ProfilePage.new, act: _unit),
  Scene('profile--weekly-goal', page: ProfilePage.new, act: _goal),
  Scene('profile--saved', page: ProfilePage.new, act: _saved),
];
