import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/app/app_state.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/features/body_weight/body_weight_page.dart';
import 'package:zenith/features/body_weight/history_chart.dart';

import '../scene.dart';

Widget _page() => const BodyWeightPage();

Future<void> Function(WidgetTester) _over(Timeframe frame) => (tester) async {
  AppState.of(tester.element(find.byType(Scaffold).first)).timeframe.value =
      frame;
  await tester.pumpAndSettle();
};

/// The picture shows four weeks.
final _weeks = _over(Timeframe.weeks4);

Future<void> _choose(WidgetTester tester) async {
  await _weeks(tester);
  await tester.tapAt(tester.getCenter(find.byType(HistoryChart)));
  await tester.pumpAndSettle();
}

Future<void> _change(WidgetTester tester) async {
  await _choose(tester);
  await tester.tap(find.text('Change').first);
  await tester.pumpAndSettle();
}

Future<void> _save(WidgetTester tester) async {
  await _weeks(tester);
  await tester.tap(find.text('Save for today'));
  await tester.pumpAndSettle();
}

final bodyWeightScenes = <Scene>[
  Scene('body-weight', page: _page, act: _weeks),
  Scene('body-weight-6m', page: _page, act: _over(Timeframe.months6)),
  const Scene('body-weight-day', page: _page, act: _choose),
  const Scene('body-weight-change', page: _page, act: _change),
  const Scene('body-weight-saved', page: _page, act: _save),
];
