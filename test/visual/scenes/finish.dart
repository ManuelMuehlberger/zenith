import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/app/app_scope.dart';
import 'package:zenith/dev/sample_session_store.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/domain/history.dart';
import 'package:zenith/domain/plan.dart';
import 'package:zenith/domain/session.dart';
import 'package:zenith/features/finish/finish_page.dart';

import '../../helpers/medals.dart';
import '../scene.dart';

/// Reps and weight of every set of Push day, as the pictures have them.
typedef _Sets = List<(double, List<int>)>;

const _Sets _full = [
  (62.5, [8, 8, 8, 7]),
  (40, [8, 8, 7]),
  (22, [10, 9, 9]),
  (10, [12, 12, 12]),
];

/// The bench press far above the body weight.
const _Sets _heavy = [
  (100, [8, 8, 8, 7]),
  (40, [8, 8, 7]),
  (22, [10, 9, 9]),
  (10, [12, 12, 12]),
];
const _Sets _first = [
  (40, [8, 8, 8, 8]),
  (25, [8, 8, 8]),
  (12, [10, 10, 10]),
  (5, [12, 12, 12]),
];
const _Sets _short = [
  (60, [8, 8, 8, 7]),
  (40, [8]),
];

/// Logs a Push day and only then shows the page, which reads the workout once.
class _Finished extends StatefulWidget {
  const _Finished(this.sets, {required this.minutes, this.weekBefore = 0});
  final _Sets sets;
  final int minutes;

  /// Workouts to add to this week.
  final int weekBefore;

  @override
  State<_Finished> createState() => _FinishedState();
}

class _FinishedState extends State<_Finished> {
  var _ready = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_ready) return;
    _ready = true;
    final stores = AppScope.of(context);
    final data = (stores.session as SampleSessionStore).data;
    for (var i = 0; i < widget.weekBefore; i++) {
      final workout = data.history.first;
      data.addWorkout(
        PastWorkout(
          id: 'extra-$i',
          name: workout.name,
          style: workout.style,
          color: workout.color,
          startedAt: DateTime(2026, 12, 22, 7),
          minutes: workout.minutes,
          exercises: workout.exercises,
        ),
      );
    }
    final plan = data.plans.firstWhere((plan) => plan.id == 'push-day');
    data
      ..running = sessionFromPlan(
        data,
        _with(plan, widget.sets),
        startedAt: data.now().subtract(Duration(minutes: widget.minutes)),
        logged: [
          for (final (kg, reps) in widget.sets) [for (final r in reps) (r, kg)],
        ],
      )
      ..rest = null;
  }

  WorkoutPlan _with(WorkoutPlan plan, _Sets sets) => WorkoutPlan(
    id: plan.id,
    name: plan.name,
    style: plan.style,
    color: plan.color,
    exercises: [
      for (final (index, (kg, reps)) in sets.indexed)
        PlannedExercise(
          id: plan.exercises[index].id,
          exercise: plan.exercises[index].exercise,
          restSeconds: plan.exercises[index].restSeconds,
          sets: [for (final r in reps) SetEntry.strength(reps: r, kg: kg)],
        ),
    ],
  );

  @override
  Widget build(BuildContext context) => const FinishPage();
}

Widget _finish() => const _Finished(_full, minutes: 48);
Widget _firstWorkout() => const _Finished(_first, minutes: 52);
Widget _shortWorkout() => const _Finished(_short, minutes: 19, weekBefore: 1);

Future<void> _tap(WidgetTester tester, String label) async {
  final target = find.bySemanticsLabel(label);
  // The list builds only what is near the screen.
  await tester.scrollUntilVisible(
    target,
    200,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

Future<void> _weight(WidgetTester tester) => _tap(tester, 'Body weight, add');

Future<void> _time(WidgetTester tester) =>
    _tap(tester, 'Workout time, 48 minutes, change');

Future<void> _moodNote(WidgetTester tester) async {
  await _tap(tester, 'Good');
  await _tap(tester, 'Add a note');
  FocusManager.instance.primaryFocus?.unfocus();
  await tester.pumpAndSettle();
}

Widget _newMedal() => const _Finished(_heavy, minutes: 48);

/// Saves, which opens the screen of the medal.
Future<void> _done(WidgetTester tester) async {
  await tester.tap(find.text('Done'));
  await tester.pump();
  await tester.pump(const Duration(seconds: 1));
  // To the end of the entrance.
  await drawMedals(tester);
}

const _variant = SampleVariant.running;

const finishScenes = <Scene>[
  Scene('finish', page: _finish, variant: _variant),
  Scene(
    'finish--new-medal',
    page: _newMedal,
    variant: _variant,
    act: _done,
    grows: false,
  ),
  Scene('finish-first', page: _firstWorkout, variant: SampleVariant.firstDay),
  Scene('finish-short', page: _shortWorkout, variant: _variant),
  Scene('finish--body-weight', page: _finish, variant: _variant, act: _weight),
  Scene('finish--edit-time', page: _finish, variant: _variant, act: _time),
  Scene('finish--mood-note', page: _finish, variant: _variant, act: _moodNote),
];
