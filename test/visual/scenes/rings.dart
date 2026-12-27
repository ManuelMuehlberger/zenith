import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/app/app_scope.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/domain/strength_rings.dart';
import 'package:zenith/features/insights/insights_page.dart';
import 'package:zenith/features/strength/strength_page.dart';

import '../../features/insights/insights_harness.dart';
import '../../helpers/rings.dart';
import '../scene.dart';

// The sample history has no great jump and few kinds of weeks, so these show
// hand made rings.

Widget _with(StrengthRings? rings, Widget page) {
  final stores = SampleStores(now: () => DateTime(2026, 12, 22, 18));
  final insights = FakeInsights(stores.insights)..ringsShown = rings;
  return AppScope(stores: withInsights(stores, insights), child: page);
}

Scene _page(
  String name,
  StrengthRings Function() rings, {
  Future<void> Function(WidgetTester)? act,
  double width = 390,
  double textScale = 1,
  bool grows = true,
}) => Scene(
  name,
  width: width,
  grows: grows,
  page: () => _Scaled(textScale, _with(rings(), const StrengthPage())),
  act: act,
);

class _Scaled extends StatelessWidget {
  const _Scaled(this.scale, this.child);
  final double scale;
  final Widget child;

  @override
  Widget build(BuildContext context) => scale == 1
      ? child
      : MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(scale)),
          child: child,
        );
}

Future<void> _tap(WidgetTester tester, Pattern label) async {
  await tester.tap(find.bySemanticsLabel(label).first);
  await tester.pumpAndSettle();
}

Future<void> _help(WidgetTester tester) =>
    _tap(tester, 'How to read the rings');

/// The sheet lies above the scaled page, so the phone itself is set.
Future<void> _helpLarge(WidgetTester tester) async {
  tester.platformDispatcher.textScaleFactorTestValue = 2;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  await tester.pumpAndSettle();
  await _help(tester);
}

Future<void> _ham(WidgetTester tester) => _tap(tester, RegExp('^Hamstrings'));

StrengthRings _full() => ringWeek(RingWeek.full);
StrengthRings _jump() => ringWeek(RingWeek.jump);
StrengthRings _one() => ringWeek(RingWeek.oneWorkout);
StrengthRings _break() => ringWeek(RingWeek.afterBreak);

final ringsScenes = <Scene>[
  _page('rings-full', _full),
  _page('rings-jump', _jump),
  _page('rings-muscle', _jump, act: _ham),
  _page('rings-one', _one),
  _page('rings-break', _break),
  _page('rings-first', ringFirstWeek),
  _page('rings-untrained', ringsUntrained),
  _page('rings-new', ringsOnlyNew),
  _page('rings-bodyweight', ringsWithoutWeight),
  _page('rings-huge', ringsHuge),
  _page('rings-help', _jump, act: _help, grows: false),
  _page('rings-help-three', _one, act: _help, grows: false),
  _page('rings-help-large', _jump, act: _helpLarge, grows: false),
  _page('rings-320', _jump, width: 320),
  _page('rings-large', _jump, textScale: 2),
  _page('rings-320-large', _jump, width: 320, textScale: 2),
  _page(
    'rings-help-320-large',
    _jump,
    act: _helpLarge,
    width: 320,
    grows: false,
  ),
  const Scene('rings-sample', page: _sample),
  Scene('rings-card', page: () => _with(_jump(), const InsightsPage())),
  Scene(
    'rings-card-first',
    page: () => _with(ringFirstWeek(), const InsightsPage()),
  ),
  Scene('rings-card-sample', page: () => const InsightsPage()),
];

Widget _sample() => const StrengthPage();
