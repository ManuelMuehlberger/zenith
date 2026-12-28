import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/app/app_scope.dart';
import 'package:zenith/dev/sample_data.dart';
import 'package:zenith/dev/sample_session_store.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/domain/cover.dart';
import 'package:zenith/domain/history.dart';
import 'package:zenith/domain/plan.dart';
import 'package:zenith/domain/plan_trace.dart';
import 'package:zenith/domain/session.dart';
import 'package:zenith/features/finish/finish_page.dart';
import 'package:zenith/ui/cover.dart';

import '../../helpers/gold.dart';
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
  const _Finished(
    this.sets, {
    required this.minutes,
    this.weekBefore = 0,
    this.changed = const {},
  });
  final _Sets sets;

  /// What was done in another place of the plan, or on top of it, by index.
  /// With any, the page offers to keep what differs from Push day.
  final Map<int, String> changed;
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
    final running = sessionFromPlan(
      data,
      _with(data, plan, widget.sets),
      startedAt: data.now().subtract(Duration(minutes: widget.minutes)),
      logged: [
        for (final (kg, reps) in widget.sets) [for (final r in reps) (r, kg)],
      ],
    );
    data
      ..running = running
      ..trace = widget.changed.isEmpty ? null : _trace(plan, running)
      ..rest = null;
  }

  /// Each exercise stands where the one of the plan with its number stood.
  PlanTrace _trace(WorkoutPlan plan, RunningWorkout running) => PlanTrace(
    plan: PlanTrace.of(plan, const []).plan,
    holders: {
      for (final (index, exercise) in running.exercises.indexed)
        if (index < plan.exercises.length)
          exercise.id: plan.exercises[index].id,
    },
  );

  WorkoutPlan _with(SampleData data, WorkoutPlan plan, _Sets sets) =>
      WorkoutPlan(
        id: plan.id,
        name: plan.name,
        style: plan.style,
        color: plan.color,
        exercises: [
          for (final (index, (kg, reps)) in sets.indexed)
            PlannedExercise(
              id: 'today-$index',
              exercise: switch (widget.changed[index]) {
                final name? => data.exerciseNamed(name),
                null => plan.exercises[index].exercise,
              },
              restSeconds: 90,
              sets: [for (final r in reps) SetEntry.strength(reps: r, kg: kg)],
            ),
        ],
      );

  @override
  Widget build(BuildContext context) => const FinishPage();
}

/// A fifth set of bench press, another exercise for the incline press and the
/// lateral raise left out, with pull-ups on top.
Widget _keep() => const _Finished(
  [
    (62.5, [8, 8, 8, 7, 6]),
    (40, [8, 8, 7]),
    (22, [10, 9, 9]),
  ],
  minutes: 48,
  changed: {2: 'Leg press'},
);

/// More changes than the card shows at once.
Widget _keepMore() => const _Finished(
  [
    (62.5, [8, 8, 8, 7, 6]),
    (40, [8, 8, 7, 6]),
    (22, [10, 9, 9, 8]),
    (10, [12, 12, 12, 10]),
    (0, [8, 8]),
  ],
  minutes: 58,
  changed: {4: 'Pull-up'},
);

Future<void> _keepOn(WidgetTester tester) async {
  await _tap(tester, 'Bench press, 5 sets, was 4, keep in Push day');
}

Widget _finish() => const _Finished(_full, minutes: 48);
Widget _firstWorkout() => const _Finished(_first, minutes: 52);
Widget _shortWorkout() => const _Finished(_short, minutes: 19, weekBefore: 1);

Future<void> _tap(WidgetTester tester, Pattern label) async {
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

Future<void> _leave(WidgetTester tester) async {
  await tester.binding.handlePopRoute();
  await tester.pumpAndSettle();
}

/// The medal of the tile in its sheet.
Future<void> _tileMedal(WidgetTester tester) async {
  await _tap(tester, RegExp('^New best'));
  await drawMedals(tester);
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

/// The finish page of a great jump, opened only when the picture asks for it,
/// so that its opening can be caught.
class _Jump extends StatefulWidget {
  const _Jump(this.style, this.color, {this.picture = false});
  final CoverStyle style;
  final CoverColor color;

  /// With an own picture instead of the style.
  final bool picture;

  @override
  State<_Jump> createState() => _JumpState();
}

class _JumpState extends State<_Jump> {
  var _open = false;

  void open() {
    greatJump(
      (AppScope.of(context).session as SampleSessionStore).data,
      style: widget.style,
      color: widget.color,
      image: widget.picture ? 'finish.webp' : null,
      whole: true,
    );
    setState(() => _open = true);
  }

  @override
  Widget build(BuildContext context) {
    if (!_open) return const SizedBox();
    if (!widget.picture) return const FinishPage();
    return CoverFolder(
      folderOf: () => 'docs/design/screens',
      child: const FinishPage(),
    );
  }
}

/// To the middle of the pause in which the jump is named.
Future<void> _named(WidgetTester tester) async {
  tester.state<_JumpState>(find.byType(_Jump)).open();
  await tester.pump();
  await tester.pump();
  // A picture is read in real time.
  await drawMedals(tester, rounds: 6);
  await tester.pump(const Duration(milliseconds: 2900));
  await tester.pump(const Duration(milliseconds: 300));
}

Scene _jump(String name, Widget Function() page) => Scene(
  'finish-great-jump--$name',
  page: page,
  variant: _variant,
  act: _named,
  still: true,
);

Widget _rings() => const _Jump(CoverStyle.rings, CoverColor.night);
Widget _mosaic() => const _Jump(CoverStyle.mosaic, CoverColor.night);
Widget _horizon() => const _Jump(CoverStyle.horizon, CoverColor.orange);
Widget _bloom() => const _Jump(CoverStyle.bloom, CoverColor.night);
Widget _peach() => const _Jump(CoverStyle.rings, CoverColor.white);
Widget _picture() =>
    const _Jump(CoverStyle.rings, CoverColor.steel, picture: true);

const _variant = SampleVariant.running;

final finishScenes = <Scene>[
  _jump('rings', _rings),
  _jump('mosaic', _mosaic),
  _jump('horizon', _horizon),
  _jump('bloom', _bloom),
  _jump('peach', _peach),
  _jump('picture', _picture),
  Scene('finish', page: _finish, variant: _variant),
  Scene(
    'finish--new-medal',
    page: _newMedal,
    variant: _variant,
    act: _done,
    grows: false,
  ),
  Scene(
    'finish--medal',
    page: _finish,
    variant: _variant,
    act: _tileMedal,
    grows: false,
  ),
  Scene(
    'finish--leave',
    page: _finish,
    variant: _variant,
    act: _leave,
    grows: false,
  ),
  Scene('finish--keep', page: _keep, variant: _variant),
  Scene('finish--keep-on', page: _keep, variant: _variant, act: _keepOn),
  Scene('finish--keep-more', page: _keepMore, variant: _variant),
  Scene('finish-first', page: _firstWorkout, variant: SampleVariant.firstDay),
  Scene('finish-short', page: _shortWorkout, variant: _variant),
  Scene('finish--body-weight', page: _finish, variant: _variant, act: _weight),
  Scene('finish--edit-time', page: _finish, variant: _variant, act: _time),
  Scene('finish--mood-note', page: _finish, variant: _variant, act: _moodNote),
];
