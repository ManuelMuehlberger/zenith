import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/app/live_running_bar.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/theme/palettes.dart';
import 'package:zenith/ui/cover.dart';
import 'package:zenith/ui/navigation.dart';

import '../helpers/redesign_checks.dart';
import 'package:zenith/domain/plan.dart';

class _Clock {
  DateTime time = DateTime(2026, 12, 22, 18);
  DateTime call() => time;
}

Future<SampleStores> _pump(WidgetTester tester, _Clock clock) async {
  final stores = SampleStores(variant: SampleVariant.running, now: clock.call);
  await pumpZ(
    tester,
    LiveRunningBar(
      workout: stores.session.current!,
      session: stores.session,
      now: clock.call,
      onTap: () {},
    ),
    stores: stores,
  );
  return stores;
}

Future<void> _pass(WidgetTester tester, _Clock clock, int seconds) async {
  clock.time = clock.time.add(Duration(seconds: seconds));
  await tester.pump(Duration(seconds: seconds));
}

ZRunningBar _bar(WidgetTester tester) =>
    tester.widget(find.byType(ZRunningBar));

void main() {
  testWidgets('has the tint of the cover of the workout', (tester) async {
    final stores = await _pump(tester, _Clock());
    final color = stores.session.current!.color;

    expect(_bar(tester).tint, RunningTones.light.coverTints[color.index]);
  });

  testWidgets('counts the rest down, says Go and shows the time', (
    tester,
  ) async {
    final clock = _Clock();
    await _pump(tester, clock);

    expect(find.text('Overhead press'), findsOneWidget);
    expect(find.text('Set 2 of 3'), findsOneWidget);
    expect(find.text('1:12'), findsOneWidget);
    expect(_bar(tester).restShare, moreOrLessEquals(0.6));

    await _pass(tester, clock, 1);
    expect(find.text('1:11'), findsOneWidget);

    await _pass(tester, clock, 71);
    expect(find.text('Go'), findsOneWidget);

    // Gone 10 s after the end of the rest.
    await _pass(tester, clock, 11);
    expect(find.text('Go'), findsNothing);
    expect(find.text('20:07'), findsOneWidget);
    await _pass(tester, clock, 1);
    expect(find.text('20:08'), findsOneWidget);
  });

  testWidgets('during a break names its exercise, not the one looked at', (
    tester,
  ) async {
    final clock = _Clock();
    final stores = await _pump(tester, clock);
    final session = stores.session;
    await session.selectExercise(session.current!.exercises[2].id);
    Future<void> show() => pumpZ(
      tester,
      LiveRunningBar(
        workout: session.current!,
        session: session,
        now: clock.call,
        onTap: () {},
      ),
      stores: stores,
    );

    await show();
    expect(find.text('Overhead press'), findsOneWidget);

    session.skipRest();
    await show();
    expect(find.text('Incline dumbbell'), findsOneWidget);
  });

  testWidgets('shows the full cover without a ring on white', (tester) async {
    await _pump(tester, _Clock());

    final cover = tester.widget<WorkoutCover>(find.byType(WorkoutCover));

    expect(cover.ring, isFalse);
    expect(cover.spec.exercises, isNotEmpty);
  });

  testWidgets('a workout without exercises shows its name', (tester) async {
    final clock = _Clock();
    final stores = SampleStores(now: clock.call);
    await stores.session.startEmpty();

    await pumpZ(
      tester,
      LiveRunningBar(
        workout: stores.session.current!,
        session: stores.session,
        now: clock.call,
        onTap: () {},
      ),
      stores: stores,
    );

    expect(find.text('Workout'), findsOneWidget);
    expect(find.text('0:00'), findsOneWidget);
  });

  testWidgets('names a warm-up in place of the number of its set', (
    tester,
  ) async {
    final clock = _Clock();
    final stores = await _pump(tester, clock);
    final exercise = stores.session.current!.exercises[1];
    final open = exercise.sets.firstWhere((set) => set.logged == null);

    await stores.session.setKind(exercise.id, open.id, SetKind.warmUp);
    await pumpZ(
      tester,
      LiveRunningBar(
        workout: stores.session.current!,
        session: stores.session,
        now: clock.call,
        onTap: () {},
      ),
      stores: stores,
    );

    expect(find.text('Warm-up'), findsOneWidget);
  });
}
