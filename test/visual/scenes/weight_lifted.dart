import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/app/app_state.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/features/weight_lifted/lifted_card.dart';
import 'package:zenith/features/weight_lifted/weight_lifted_page.dart';

import '../scene.dart';

Widget _page() => const WeightLiftedPage();

void _choose(WidgetTester tester, Timeframe frame) =>
    AppState.of(tester.element(find.byType(WeightLiftedPage))).timeframe.value =
        frame;

Future<void> Function(WidgetTester) _shows(Timeframe frame) => (tester) async {
  _choose(tester, frame);
  await tester.pumpAndSettle();
};

/// With the largest text of most phones.
Future<void> Function(WidgetTester) _large(Timeframe frame) => (tester) async {
  tester.platformDispatcher.textScaleFactorTestValue = 1.5;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  await _shows(frame)(tester);
};

/// The card [ms] after another timeframe was chosen.
Future<void> Function(WidgetTester) _moves(
  Timeframe from,
  Timeframe to,
  int ms,
) => (tester) async {
  await _shows(from)(tester);
  _choose(tester, to);
  await tester.pump();
  await tester.pump(Duration(milliseconds: ms));
};

/// A tap at a place of the card, [ms] ago.
Future<void> Function(WidgetTester) _taps(
  Timeframe frame,
  Offset at, [
  int ms = 2000,
]) => (tester) async {
  await _shows(frame)(tester);
  await tester.tapAt(tester.getTopLeft(find.byType(LiftedCard)) + at);
  await tester.pump();
  await tester.pump(Duration(milliseconds: ms));
};

final weightLiftedScenes = <Scene>[
  Scene(
    'lifted-7d--320',
    page: _page,
    width: 320,
    act: _large(Timeframe.days7),
  ),
  Scene(
    'lifted-6m--320',
    page: _page,
    width: 320,
    act: _large(Timeframe.months6),
  ),
  Scene('lifted-7d', page: _page, act: _shows(Timeframe.days7)),
  Scene('lifted-4w', page: _page, act: _shows(Timeframe.weeks4)),
  Scene('lifted-6m', page: _page, act: _shows(Timeframe.months6)),
  Scene('lifted-all', page: _page, act: _shows(Timeframe.all)),
  Scene(
    'lifted-7d--block',
    page: _page,
    act: _taps(Timeframe.days7, const Offset(80, 420)),
  ),
  Scene(
    'lifted-6m--month',
    page: _page,
    act: _taps(Timeframe.months6, const Offset(250, 520)),
  ),
  for (final ms in [200, 400, 550, 700, 900])
    Scene(
      'lifted-sunrise--$ms',
      page: _page,
      still: true,
      act: _moves(Timeframe.weeks4, Timeframe.months6, ms),
    ),
  for (final ms in [300, 700])
    Scene(
      'lifted-longer--$ms',
      page: _page,
      still: true,
      act: _moves(Timeframe.months6, Timeframe.all, ms),
    ),
  for (final ms in [150, 350])
    Scene(
      'lifted-ripple--$ms',
      page: _page,
      still: true,
      act: _taps(Timeframe.days7, const Offset(80, 420), ms),
    ),
];
