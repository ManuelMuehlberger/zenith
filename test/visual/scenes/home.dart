import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/app/app_scope.dart';
import 'package:zenith/dev/sample_data.dart';
import 'package:zenith/dev/sample_session_store.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/domain/cover.dart';
import 'package:zenith/domain/history.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/domain/muscle.dart';
import 'package:zenith/domain/plan.dart';
import 'package:zenith/features/home/home_page.dart';
import 'package:zenith/ui/surfaces.dart';
import 'package:zenith/features/home/insight_tiles.dart';
import 'package:zenith/features/home/home_data.dart';
import 'package:zenith/domain/volume_focus.dart';

import '../../helpers/gold.dart';
import '../scene.dart';

/// The pictures show the male figure, the sample profile has the female one.
Future<void> _male(WidgetTester tester) async {
  final stores = AppScope.of(tester.element(find.byType(HomePage)));
  final profile = stores.profile.profile!;
  await stores.profile.save(profile.copyWith(figure: FigureShape.male));
  await tester.pumpAndSettle();
}

/// Adds a Push day done today with [weights] per exercise, as planned else.
Future<void> _trained(
  WidgetTester tester, {
  required List<double> weights,
  required int minutes,
}) async {
  final stores = AppScope.of(tester.element(find.byType(HomePage)));
  final data = (stores.session as SampleSessionStore).data;
  final plan = data.plans.firstWhere((plan) => plan.id == 'push-day');
  data
    ..history.insert(
      0,
      PastWorkout(
        id: 'today',
        planId: plan.id,
        name: plan.name,
        style: plan.style,
        color: plan.color,
        startedAt: DateTime(2026, 12, 22, 17),
        minutes: minutes,
        exercises: [
          for (final (index, planned) in plan.exercises.indexed)
            PastExercise(
              id: planned.id,
              exercise: planned.exercise,
              sets: [
                for (final set in planned.sets)
                  SetEntry.strength(reps: set.reps, kg: weights[index]),
              ],
            ),
        ],
      ),
    )
    ..changed();
  await tester.pumpAndSettle();
}

Future<void> _calendar(WidgetTester tester) async {
  await _male(tester);
  final open = find.bySemanticsLabel(RegExp('Open the calendar'));
  await tester.ensureVisible(open);
  await tester.pumpAndSettle();
  await tester.tap(open);
  await tester.pumpAndSettle();
  // The pictures show the page from its top.
  tester
      .state<ScrollableState>(find.byType(Scrollable).first)
      .position
      .jumpTo(0);
}

Future<void> _afterWorkout(WidgetTester tester) async {
  await _male(tester);
  await _trained(tester, weights: [62.5, 40, 22, 10], minutes: 48);
}

Future<void> _afterFirst(WidgetTester tester) async {
  await _male(tester);
  await _trained(tester, weights: [40, 25, 12, 5], minutes: 52);
}

/// Replaces the history by one exercise on those days, to reach or nearly
/// reach one kind of medal.
Future<void> _history(
  WidgetTester tester,
  List<DateTime> days,
  double Function(int i) kg, {
  double? bodyWeight,
}) async {
  await _male(tester);
  final stores = AppScope.of(tester.element(find.byType(HomePage)));
  final data = (stores.session as SampleSessionStore).data;
  final base = data.exercises.firstWhere((e) => e.id == 'bench-press');
  data.bodyWeights.clear();
  if (bodyWeight != null) {
    data.bodyWeights.add(
      BodyWeightEntry(date: DateTime(2026, 12, 15), kg: bodyWeight),
    );
  }
  data
    ..history.clear()
    ..history.addAll([
      for (final (i, day) in days.indexed.toList().reversed)
        PastWorkout(
          id: 'medal-$i',
          name: 'Push day',
          style: CoverStyle.mosaic,
          color: CoverColor.orange,
          startedAt: day,
          minutes: 50,
          exercises: [
            PastExercise(
              id: 'medal-$i-bench',
              exercise: base,
              sets: [SetEntry.strength(reps: 8, kg: kg(i))],
            ),
          ],
        ),
    ])
    ..changed();
  await tester.pumpAndSettle();
}

/// Days [apart] up to the one [ago] days before today.
List<DateTime> _days(int count, {int ago = 3, int apart = 1}) => [
  for (var i = count - 1; i >= 0; i--) DateTime(2026, 12, 22 - ago - i * apart),
];

/// Three workouts in each of the last [weeks] weeks before this one.
List<DateTime> _weekDays(int weeks) => [
  for (var week = weeks - 1; week >= 0; week--)
    for (var day = 0; day < 3; day++) DateTime(2026, 12, 14 + day - week * 7),
];

Future<void> _newBest(WidgetTester tester) =>
    _history(tester, _days(2, ago: 0), (i) => 60 + i * 2.5);
Future<void> _newWorkouts(WidgetTester tester) =>
    _history(tester, _days(10, ago: 0), (_) => 1);
Future<void> _newWeeks(WidgetTester tester) => _history(tester, [
  ..._weekDays(2),
  DateTime(2026, 12, 21, 9),
  DateTime(2026, 12, 21, 18),
  DateTime(2026, 12, 22, 9),
], (_) => 1);
Future<void> _newBodyWeight(WidgetTester tester) =>
    _history(tester, _days(2, ago: 1), (i) => i == 0 ? 20 : 80, bodyWeight: 80);
Future<void> _newLifted(WidgetTester tester) =>
    _history(tester, _days(3), (_) => 450);
Future<void> _closeWorkouts(WidgetTester tester) =>
    _history(tester, _days(23), (_) => 1);
Future<void> _closeWeeks(WidgetTester tester) =>
    _history(tester, _weekDays(2), (_) => 1);
Future<void> _closeBodyWeight(WidgetTester tester) =>
    _history(tester, _days(1), (_) => 77.5, bodyWeight: 80);
Future<void> _closeLifted(WidgetTester tester) =>
    _history(tester, _days(3), (_) => 400);

/// One workout yesterday of [sets] per exercise, for one view of the body in
/// the Volume tile.
Future<void> _volume(
  WidgetTester tester,
  Map<String, int> sets, {
  bool male = true,
}) async {
  if (male) await _male(tester);
  final stores = AppScope.of(tester.element(find.byType(HomePage)));
  final data = (stores.session as SampleSessionStore).data;
  data
    ..history.clear()
    ..history.add(
      PastWorkout(
        id: 'view',
        name: 'Push day',
        style: CoverStyle.mosaic,
        color: CoverColor.orange,
        startedAt: DateTime(2026, 12, 21, 17),
        minutes: 50,
        exercises: [
          for (final MapEntry(key: id, value: count) in sets.entries)
            PastExercise(
              id: 'view-$id',
              exercise: data.exercises.firstWhere((e) => e.id == id),
              sets: [
                for (var i = 0; i < count; i++)
                  const SetEntry.strength(reps: 8, kg: 40),
              ],
            ),
        ],
      ),
    )
    ..changed();
  await tester.pumpAndSettle();
}

const _views = {
  'front': {'bench-press': 9, 'overhead-press': 4, 'incline-dumbbell': 3},
  'back': {'barbell-row': 9, 'lat-pulldown': 7, 'face-pull': 3},
  'legs': {'front-squat': 8, 'leg-press': 6},
  'legs-back': {'romanian-deadlift': 8, 'calf-raise': 6},
  'whole': {'bench-press': 6, 'front-squat': 6},
};

Future<void> _largeText(WidgetTester tester) async {
  tester.platformDispatcher.textScaleFactorTestValue = 2;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  await _volume(tester, _views['front']!);
}

/// The Volume tile alone takes the full width, as without a medal.
Widget _wide(VolumeView view, FigureShape shape) => ZPage(
  header: const SizedBox(),
  children: [
    InsightTiles(
      volume: HomeVolume(
        sets: 14,
        byMuscle: const {
          Muscle.chest: 9,
          Muscle.back: 6,
          Muscle.quads: 12,
          Muscle.hamstrings: 8,
          Muscle.glutes: 5,
          Muscle.calves: 3,
          Muscle.biceps: 2,
        },
        focus: (view: view, partSets: 14),
      ),
      shape: shape,
      onVolume: () {},
      onAward: () {},
    ),
  ],
);

final _volumeScenes = <Scene>[
  for (final MapEntry(key: view, value: sets) in _views.entries) ...[
    Scene('home-volume-$view', act: (tester) => _volume(tester, sets)),
    Scene(
      'home-volume-$view-female',
      act: (tester) => _volume(tester, sets, male: false),
    ),
  ],
  const Scene('home-volume-large-text', act: _largeText),
  for (final (view, shape) in const [
    (VolumeView.front, FigureShape.male),
    (VolumeView.legs, FigureShape.female),
  ])
    Scene(
      'home-volume-wide-${view.name}',
      page: () => _wide(view, shape),
      grows: false,
    ),
];

/// Changes the sample data below Home.
Future<void> _gold(
  WidgetTester tester,
  void Function(SampleData data) change,
) async {
  await _male(tester);
  final stores = AppScope.of(tester.element(find.byType(HomePage)));
  change((stores.session as SampleSessionStore).data);
  await tester.pumpAndSettle();
}

Future<void> _goldDay(WidgetTester tester) => _gold(tester, fiftyWorkouts);

Future<void> _goldCalendar(WidgetTester tester) async {
  await _goldDay(tester);
  await _calendar(tester);
  await tester.tap(find.bySemanticsLabel(RegExp('50 workouts')).first);
}

Future<void> _year(WidgetTester tester) => _gold(tester, yearToday);

final homeScenes = <Scene>[
  ..._volumeScenes,
  Scene('home-gold-day', act: _goldDay),
  Scene('home-gold-calendar', act: _goldCalendar),
  Scene('home-gold-year', act: _year),
  Scene('home-new-best', act: _newBest),
  Scene('home-new-workouts', act: _newWorkouts),
  Scene('home-new-weeks', act: _newWeeks),
  Scene('home-new-body-weight', act: _newBodyWeight),
  Scene('home-new-lifted', act: _newLifted),
  Scene('home-close-workouts', act: _closeWorkouts),
  Scene('home-close-weeks', act: _closeWeeks),
  Scene('home-close-body-weight', act: _closeBodyWeight),
  Scene('home-close-lifted', act: _closeLifted),
  Scene('home', act: _male),
  Scene('home-calendar', act: _calendar),
  Scene('home-after-workout', act: _afterWorkout),
  Scene('home-after-first', variant: SampleVariant.firstDay, act: _afterFirst),
  Scene('home-first-day', variant: SampleVariant.firstDay),
  Scene('home-no-plan', variant: SampleVariant.empty),
  Scene('running-home', variant: SampleVariant.running, act: _male),
];
