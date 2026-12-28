import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/app/app_scope.dart';
import 'package:zenith/dev/sample_library_stores.dart';
import 'package:zenith/domain/history.dart';
import 'package:zenith/domain/plan.dart';
import 'package:zenith/features/history/history_page.dart';
import 'package:zenith/features/history/past_workout_page.dart';
import 'package:zenith/features/history/workout_time_page.dart';

import '../../helpers/medals.dart';
import '../scene.dart';

/// The Push day of 16 December, which the pictures show.
class _PushDay extends StatelessWidget {
  const _PushDay();

  @override
  Widget build(BuildContext context) => PastWorkoutPage(
    id: AppScope.of(context).history.workouts
        .firstWhere((w) => w.startedAt.month == 12 && w.startedAt.day == 16)
        .id,
  );
}

/// The past workout of a day of December.
class _Day extends StatelessWidget {
  const _Day(this.day);
  final int day;

  @override
  Widget build(BuildContext context) => PastWorkoutPage(
    id: AppScope.of(context).history.workouts
        .firstWhere((w) => w.startedAt.month == 12 && w.startedAt.day == day)
        .id,
  );
}

/// One new best.
Widget _oneMedal() => const _Day(14);

/// A new best and the body weight medal of the same exercise.
Widget _twoMedals() => const _Day(21);

/// Weeks, workouts and two new bests.
Widget _fourMedals() => const _Day(19);

Future<void> _medalTile(WidgetTester tester) async {
  await _tap(tester, 'Medal, 50 workouts');
  await drawMedals(tester);
}

Future<void> _tap(WidgetTester tester, Pattern label) async {
  final target = find.bySemanticsLabel(label).first;
  // A row below the fold is scrolled to first.
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

/// The sample history has other sets for 9 December and no note for the 16th
/// than the pictures show.
Future<void> _asDrawn(WidgetTester tester) async {
  final history = AppScope.of(
    tester.element(find.byType(PastWorkoutPage)),
  ).history;
  PastWorkout on(int day) => history.workouts.firstWhere(
    (w) => w.startedAt.month == 12 && w.startedAt.day == day,
  );
  const earlier = [
    (60.0, [8, 8, 8, 7]),
    (40.0, [8, 8, 7]),
    (22.0, [10, 10, 9]),
    (10.0, [12, 12, 11]),
  ];
  final before = on(9);
  for (final (i, done) in before.exercises.indexed) {
    final (kg, reps) = earlier[i];
    await history.correctSets(before.id, done.id, [
      for (final count in reps) SetEntry.strength(reps: count, kg: kg),
    ]);
  }
  await history.saveMood(
    on(16).id,
    mood: 4,
    note: 'Slept well, the bar felt light.',
  );
  await tester.pumpAndSettle();
}

Future<void> _list(WidgetTester tester) => _tap(tester, 'List');

Future<void> _correct(WidgetTester tester) async {
  await _asDrawn(tester);
  await _tap(tester, RegExp('^Correct Bench press'));
}

Future<void> _mood(WidgetTester tester) async {
  await _asDrawn(tester);
  await _tap(tester, RegExp('^Good'));
}

Future<void> _menu(WidgetTester tester) async {
  await _asDrawn(tester);
  await _tap(tester, 'More');
}

Future<void> _time(WidgetTester tester) async {
  await _asDrawn(tester);
  await _tap(tester, RegExp('^Workout time'));
}

Future<void> _delete(WidgetTester tester) async {
  await _tap(tester, 'Wed 16 December, Push day');
  await _tap(tester, 'More');
  await _tap(tester, 'Delete workout');
}

/// Only the Push day, in the calendar and in the list.
Future<void> _one(WidgetTester tester) =>
    _tap(tester, RegExp(r'^Push day, \d+ times'));

Future<void> _oneList(WidgetTester tester) async {
  await _list(tester);
  await _one(tester);
}

/// A second workout on 16 December, in the morning.
Future<void> _twoADay(WidgetTester tester) async {
  final stores = AppScope.of(tester.element(find.byType(HistoryPage)));
  final other = stores.history.workouts.firstWhere(
    (w) => w.name != stores.history.workouts.first.name,
  );
  final data = (stores.history as SampleHistoryStore).data;
  data.addWorkout(
    PastWorkout(
      id: 'early',
      name: other.name,
      style: other.style,
      color: other.color,
      startedAt: DateTime(2026, 12, 16, 7, 10),
      minutes: 57,
      exercises: other.exercises,
    ),
  );
  data.changed();
  await tester.pumpAndSettle();
}

const historyScenes = <Scene>[
  Scene('history--two-a-day', page: HistoryPage.new, act: _twoADay),
  Scene('history', page: HistoryPage.new),
  Scene('history--list', page: HistoryPage.new, act: _list),
  Scene('history--one', page: HistoryPage.new, act: _one),
  Scene('history--list-one', page: HistoryPage.new, act: _oneList),
  Scene('history--overview', page: WorkoutTimePage.new),
  Scene('past-workout', page: _PushDay.new, act: _asDrawn),
  Scene('past-workout--one-medal', page: _oneMedal),
  Scene('past-workout--two-medals', page: _twoMedals),
  Scene('past-workout--four-medals', page: _fourMedals),
  Scene(
    'past-workout--medal-sheet',
    page: _fourMedals,
    act: _medalTile,
    grows: false,
  ),
  Scene('past-workout--correct', page: _PushDay.new, act: _correct),
  Scene('past-workout--edit-time', page: _PushDay.new, act: _time),
  Scene('past-workout--mood', page: _PushDay.new, act: _mood),
  Scene('past-workout--menu', page: _PushDay.new, act: _menu),
  Scene('past-workout--delete', page: HistoryPage.new, act: _delete),
];
