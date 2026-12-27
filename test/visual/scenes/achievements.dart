import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/app/app_scope.dart';
import 'package:zenith/dev/sample_library_stores.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/features/achievements/achievements_page.dart';
import 'package:zenith/features/achievements/all_medals_page.dart';
import 'package:zenith/ui/awards.dart';

import '../../features/achievements/achievements_harness.dart';
import '../../helpers/medals.dart';
import '../scene.dart';

SampleStores _stores(WidgetTester tester) =>
    AppScope.of(tester.element(find.byType(AchievementsPage))) as SampleStores;

Future<void> _firstWorkout(WidgetTester tester) async {
  final stores = _stores(tester);
  stores.profile.saveBodyWeight(76.8).ignore();
  bench(stores, stores.now(), 42.5);
  (stores.history as SampleHistoryStore).data.changed();
}

/// The latest body weight is older than 14 days.
Future<void> _needsWeight(WidgetTester tester) async {
  final data = (_stores(tester).history as SampleHistoryStore).data;
  data.bodyWeights.removeWhere(
    (entry) => entry.date.isAfter(DateTime(2026, 12, 1)),
  );
  data.changed();
}

Future<void> _medal(WidgetTester tester) async {
  await tester.tap(find.bySemanticsLabel(RegExp('^Front squat, new best')));
  await tester.pumpAndSettle();
  // To the end of the entrance.
  await drawMedals(tester);
  await tester.pumpAndSettle();
}

Widget _allNewBests() => const AllMedalsPage(kind: AwardKind.record);

Widget _allBodyWeight() => const AllMedalsPage(kind: AwardKind.bodyWeight);

const achievementsScenes = <Scene>[
  Scene('achievements', page: AchievementsPage.new),
  Scene(
    'achievements--first-workout',
    page: AchievementsPage.new,
    variant: SampleVariant.empty,
    act: _firstWorkout,
  ),
  Scene(
    'achievements--needs-weight',
    page: AchievementsPage.new,
    act: _needsWeight,
  ),
  Scene(
    'achievements--medal',
    page: AchievementsPage.new,
    act: _medal,
    grows: false,
  ),
  Scene('achievements--all', page: _allNewBests),
  Scene('achievements--all-body-weight', page: _allBodyWeight),
];
