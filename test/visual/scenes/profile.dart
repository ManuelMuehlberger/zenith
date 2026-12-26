import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/features/profile/plates_page.dart';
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

Future<void> _appearance(WidgetTester tester) =>
    _tap(tester, RegExp('^Appearance'));

Future<void> _goal(WidgetTester tester) => _tap(tester, RegExp('^Weekly goal'));

Future<void> _saved(WidgetTester tester) =>
    _tap(tester, RegExp('^Save a backup'));

/// The picture has the 25 kg plate switched off.
Future<void> _without25(WidgetTester tester) => _tap(tester, '25 kg');

const profileScenes = <Scene>[
  Scene('profile', page: ProfilePage.new),
  // The picture shows the training settings alone.
  Scene('profile-training', page: ProfilePage.new),
  Scene('profile-plates', page: PlatesPage.new, act: _without25),
  Scene('profile-edit', page: ProfilePage.new, act: _edit),
  Scene('profile--rest', page: ProfilePage.new, act: _rest),
  Scene('profile--unit', page: ProfilePage.new, act: _unit),
  Scene('profile--appearance', page: ProfilePage.new, act: _appearance),
  Scene('profile--weekly-goal', page: ProfilePage.new, act: _goal),
  Scene('profile--saved', page: ProfilePage.new, act: _saved),
];
