import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/app/app_state.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/features/strength/strength_page.dart';
import 'package:zenith/features/strength/waves_graph.dart';

import '../scene.dart';

Widget _strength() => const StrengthPage();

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

Future<void> _overall(WidgetTester tester) async {
  await _weeks(tester);
  await _tap(tester, RegExp('^Overall'));
  tester
      .state<ScrollableState>(find.byType(Scrollable).first)
      .position
      .jumpTo(0);
  await tester.pumpAndSettle();
}

/// Overall, held at a day in the past.
Future<void> _overallBack(WidgetTester tester) async {
  await _overall(tester);
  final graph = find.byType(WavesGraph);
  final gesture = await tester.startGesture(tester.getCenter(graph));
  await gesture.moveBy(const Offset(40, 0));
  await gesture.moveBy(const Offset(10, 0));
  await tester.pumpAndSettle();
}

Future<void> _quads(WidgetTester tester) async {
  await _weeks(tester);
  await _tap(tester, 'Quads');
}

const strengthScenes = <Scene>[
  Scene('strength', page: _strength, act: _weeks),
  Scene('strength--figure', page: _strength, act: _figure),
  Scene('strength--one', page: _strength, act: _one),
  Scene('strength--overall', page: _strength, act: _overall),
  Scene('strength--overall-back', page: _strength, act: _overallBack),
  Scene('strength--quads', page: _strength, act: _quads),
];
