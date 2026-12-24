import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/app/app_scope.dart';
import 'package:zenith/app/app_state.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/features/insights/insights_page.dart';
import 'package:zenith/ui/navigation.dart';

import '../scene.dart';

// The pictures show the page with its tab bar, so the whole app is started and
// the tab chosen.

Future<void> _show(
  WidgetTester tester, [
  Timeframe frame = Timeframe.days7,
]) async {
  final state = AppState.of(tester.element(find.byType(ZTabBar)));
  state.tab.value = ZTab.insights;
  state.timeframe.value = frame;
  await tester.pumpAndSettle();
  expect(find.byType(InsightsPage), findsOneWidget);
}

Future<void> _weeks(WidgetTester tester) => _show(tester, Timeframe.weeks4);

Future<void> _months(WidgetTester tester) => _show(tester, Timeframe.months6);

Future<void> _all(WidgetTester tester) => _show(tester, Timeframe.all);

Future<void> _open(WidgetTester tester) async {
  await _show(tester);
  await tester.tap(
    find.bySemanticsLabel('Timeframe, now 7 days. Change it').first,
  );
}

const insightsScenes = <Scene>[
  Scene('insights-7d', act: _show),
  Scene('insights-7d--timeframe-open', act: _open),
  Scene('insights-4w', act: _weeks),
  Scene('insights-6m', act: _months),
  Scene('insights-all', act: _all),
  Scene('insights-empty', variant: SampleVariant.empty, act: _empty),
  Scene('insights-first-week', variant: SampleVariant.firstWeek, act: _show),
];

/// The picture has a body weight from the first start.
Future<void> _empty(WidgetTester tester) async {
  await AppScope.of(
    tester.element(find.byType(ZTabBar)),
  ).profile.saveBodyWeight(78.4);
  await _show(tester);
}
