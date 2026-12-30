import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zenith/data/rest_timer.dart';
import 'package:zenith/domain/plan_trace.dart';
import 'package:zenith/domain/session.dart';

void main() {
  /// Runs [body] with a countdown whose clock follows the fake time.
  void counting(
    void Function(
      FakeAsync time,
      RestCountdown countdown,
      List<Duration> ends,
      List<int> changes,
    )
    body,
  ) => fakeAsync((time) {
    final start = DateTime(2026, 6, 1, 12);
    final ends = <Duration>[];
    final changes = <int>[];
    final countdown = RestCountdown(
      now: () => start.add(time.elapsed),
      onChanged: () => changes.add(time.elapsed.inSeconds),
      onEnded: ends.add,
    );
    body(time, countdown, ends, changes);
    countdown.clear();
  });

  test('ends once, stays for 10 seconds, then disappears', () {
    counting((time, countdown, ends, changes) {
      countdown.start(90);

      time.elapse(const Duration(seconds: 89));
      expect(ends, isEmpty);
      expect(changes, isEmpty);
      time.elapse(const Duration(seconds: 1));
      expect(ends, [Duration.zero]);
      expect(changes, [90]);
      time.elapse(const Duration(seconds: 9));
      expect(countdown.rest, isNotNull);
      time.elapse(const Duration(seconds: 1));

      expect(countdown.rest, isNull);
      expect(ends, [Duration.zero]);
      expect(changes, [90, 100]);
      expect(time.pendingTimers, isEmpty);
    });
  });

  test('0 seconds is no rest and ends the one that runs', () {
    counting((time, countdown, ends, changes) {
      countdown.start(60);
      countdown.start(0);

      expect(countdown.rest, isNull);
      expect(time.pendingTimers, isEmpty);
    });
  });

  test('more time moves the end, and counts from now after it', () {
    counting((time, countdown, ends, changes) {
      countdown.extend(const Duration(seconds: 30));
      expect(countdown.rest, isNull);

      countdown.start(60);
      countdown.extend(const Duration(seconds: 30));
      time.elapse(const Duration(seconds: 95));
      expect(ends, hasLength(1));
      countdown.extend(const Duration(seconds: 30));

      final rest = countdown.rest!;
      expect(rest.endsAt.difference(rest.startedAt).inSeconds, 125);
      time.elapse(const Duration(seconds: 30));
      expect(ends, hasLength(2));
    });
  });

  test('a stored rest that ended is not announced again', () {
    counting((time, countdown, ends, changes) {
      final start = DateTime(2026, 6, 1, 12);
      countdown.restore(
        RestTimer(
          startedAt: start.subtract(const Duration(seconds: 65)),
          endsAt: start.subtract(const Duration(seconds: 5)),
        ),
      );

      time.elapse(const Duration(seconds: 6));

      expect(ends, isEmpty);
      expect(countdown.rest, isNull);
      expect(changes, [5]);
    });
  });

  test('tells how late the end was noticed after the device slept', () {
    var now = DateTime(2026, 6, 1, 12);
    fakeAsync((time) {
      final ends = <Duration>[];
      final countdown = RestCountdown(
        now: () => now,
        onChanged: () {},
        onEnded: ends.add,
      );
      countdown.start(60);

      now = now.add(const Duration(seconds: 65));
      expect(countdown.rest, isNotNull);
      time.elapse(const Duration(seconds: 1));

      expect(ends, [const Duration(seconds: 5)]);
      countdown.clear();
    });
  });

  group('memory', () {
    test('keeps everything it was given', () async {
      SharedPreferences.setMockInitialValues({});
      final time = DateTime(2026, 6, 1, 12);
      await SessionMemory(
        workoutId: 'w',
        currentExerciseId: 'e',
        lastLoggedAt: time,
        rest: RestTimer(startedAt: time, endsAt: time),
        clocks: [
          CardioClock(
            exerciseId: 'c',
            elapsed: const Duration(seconds: 7),
            runningSince: time,
          ),
          const CardioClock(exerciseId: 'd', elapsed: Duration(seconds: 3)),
        ],
        appliedTap: 7,
        keptAt: time,
        askedFor: time,
        trace: const PlanTrace(
          plan: [(plannedId: 'p', slug: 'bench', sets: 4)],
          holders: {'e': 'p'},
          left: {'o': 'p'},
        ),
        drafts: const {'s': <Object>[]},
      ).write();

      final read = (await SessionMemory.read())!;

      expect((read.workoutId, read.currentExerciseId), ('w', 'e'));
      expect((read.lastLoggedAt, read.rest!.endsAt), (time, time));
      expect(
        [for (final c in read.clocks) (c.exerciseId, c.elapsed.inSeconds)],
        [('c', 7), ('d', 3)],
      );
      expect(read.clocks.first.runningSince, time);
      expect(read.appliedTap, 7);
      expect((read.keptAt, read.askedFor), (time, time));
      expect(read.trace!.plan.single.sets, 4);
      expect(read.trace!.holders, {'e': 'p'});
      expect(read.trace!.left, {'o': 'p'});
      expect(read.drafts, {'s': <Object>[]});
    });

    test('reads the one clock of an older version', () async {
      SharedPreferences.setMockInitialValues({
        SessionMemory.key:
            '{"workoutId":"w","cardio":'
            '{"exerciseId":"c","elapsed":7000,"runningSince":null}}',
      });

      final memory = (await SessionMemory.read())!;
      final clock = memory.clocks.single;

      expect((clock.exerciseId, clock.elapsed.inSeconds), ('c', 7));
      expect(memory.appliedTap, 0);
      expect(memory.trace, isNull);
    });

    test('is nothing when it cannot be read', () async {
      SharedPreferences.setMockInitialValues({SessionMemory.key: '{"x":1}'});

      expect(await SessionMemory.read(), isNull);
    });
  });

  test('keeps the set the rest follows', () async {
    SharedPreferences.setMockInitialValues({});
    await const SessionMemory(workoutId: 'w', restSetId: 's').write();

    expect((await SessionMemory.read())!.restSetId, 's');
  });

  test('keeps what was chosen after a break', () async {
    SharedPreferences.setMockInitialValues({});
    await const SessionMemory(
      workoutId: 'w',
      lighter: (days: 40, percent: 20),
    ).write();

    expect((await SessionMemory.read())!.lighter, (days: 40, percent: 20));
  });

  test('takes a choice it does not know as none', () async {
    SharedPreferences.setMockInitialValues({
      SessionMemory.key: '{"workoutId":"w","lighter":[40,55]}',
    });

    final memory = (await SessionMemory.read())!;

    expect((memory.workoutId, memory.lighter), ('w', null));
  });
}
