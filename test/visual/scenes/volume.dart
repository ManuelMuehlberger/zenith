import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/app/app_state.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/features/volume/volume_page.dart';

import '../scene.dart';

Widget _page() => const VolumePage();

Future<void> _tap(WidgetTester tester, Pattern label) async {
  await tester.tap(find.bySemanticsLabel(label).first);
  await tester.pumpAndSettle();
}

Future<void> _back(WidgetTester tester) => _tap(tester, RegExp(r'^Back, \d'));

Future<void> _forearms(WidgetTester tester) =>
    _tap(tester, RegExp(r'^Forearms, \d'));

Future<void> _backView(WidgetTester tester) => _tap(tester, 'Show the back');

Future<void> _kg(WidgetTester tester) => _tap(tester, 'kg');

Future<void> _weeks(WidgetTester tester) async {
  AppState.of(tester.element(find.byType(VolumePage))).timeframe.value =
      Timeframe.weeks4;
}

Future<void> _months(WidgetTester tester) async {
  AppState.of(tester.element(find.byType(VolumePage))).timeframe.value =
      Timeframe.months6;
}

Future<void> _all(WidgetTester tester) async {
  AppState.of(tester.element(find.byType(VolumePage))).timeframe.value =
      Timeframe.all;
}

Future<void> _help(WidgetTester tester) async {
  await _kg(tester);
  await _tap(tester, 'How volume is counted');
}

const volumeScenes = <Scene>[
  Scene('volume-7d', page: _page),
  Scene('volume-7d--back', page: _page, act: _back),
  Scene('volume-7d--back-view', page: _page, act: _backView),
  Scene('volume-7d--forearms', page: _page, act: _forearms),
  Scene('volume-7d--kg', page: _page, act: _kg),
  Scene('volume-4w', page: _page, act: _weeks),
  Scene('volume-6m', page: _page, act: _months),
  Scene('volume--help', page: _page, act: _help, grows: false),
  Scene('volume-all', page: _page, act: _all),
];
