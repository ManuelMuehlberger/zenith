import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/services/sync/brake.dart';
import 'package:zenith/services/sync/file_name.dart';
import 'package:zenith/services/sync/sync_engine.dart';
import 'package:zenith/services/sync/sync_setup.dart';
import 'package:zenith/services/sync/sync_store.dart';

import '../merge/merge_fixtures.dart';
import 'faulty_place.dart';
import 'sync_phones.dart';
import 'sync_world.dart';

/// What a person can do while the sync is off: the sql, a question that shows
/// it, and the answer before and after.
typedef _Change = ({String sql, String look, Object before, Object after});

const _changes = <String, _Change>{
  'a new name of a plan': (
    sql: "UPDATE WorkoutTemplate SET name = 'Mine' WHERE id = 'p'",
    look: "SELECT name FROM WorkoutTemplate WHERE id = 'p'",
    before: 'Push',
    after: 'Mine',
  ),
  'other reps of a plan': (
    sql: "UPDATE WorkoutSet SET targetReps = 77 WHERE id = 'p-e0-s0'",
    look: "SELECT targetReps FROM WorkoutSet WHERE id = 'p-e0-s0'",
    before: 8,
    after: 77,
  ),
  'a corrected workout': (
    sql: "UPDATE WorkoutSet SET actualReps = 11 WHERE id = 'w0-e0-s0'",
    look: "SELECT actualReps FROM WorkoutSet WHERE id = 'w0-e0-s0'",
    before: 8,
    after: 11,
  ),
  'a deleted workout': (
    sql: "DELETE FROM Workout WHERE id = 'w1'",
    look: "SELECT count(*) FROM Workout WHERE id = 'w1'",
    before: 1,
    after: 0,
  ),
  'another goal and rest': (
    sql: 'UPDATE UserData SET weeklyGoal = 6, restSeconds = 45',
    look: "SELECT weeklyGoal || ' ' || restSeconds FROM UserData",
    before: '3 120',
    after: '6 45',
  ),
};

/// Turning the sync off, using the app, and turning it on again.
void main() {
  final lab = PhoneLab();
  late SyncWorld world;
  setUp(() async {
    await lab.setUp();
    world = SyncWorld(lab, 1);
  });
  tearDown(lab.tearDown);

  Data past({int workouts = 4}) {
    final data = Data()..plan('p', 'Push', slugs: ['bench-press', 'squat']);
    for (var i = 0; i < workouts; i++) {
      data.workout('w$i', plan: 'p', at: DateTime(2026, 1, 1 + i));
    }
    return data;
  }

  Future<SyncedPhone> first([Data? data]) async {
    final a = await world.phoneWith('a', data ?? past());
    await a.begin();
    await a.sync();
    return a;
  }

  Future<(SyncedPhone, SyncedPhone)> two([Data? data]) async {
    final a = await first(data);
    final b = await world.phoneWith('b', data ?? past());
    expect((await b.join()).outcome, JoinOutcome.done);
    await world.settle();
    return (a, b);
  }

  void wait([int days = 30]) =>
      world.time = world.time.add(Duration(days: days));
  Future<void> make(SyncedPhone phone, String change) =>
      phone.phone.db.execute(_changes[change]!.sql);
  Future<Object?> look(SyncedPhone phone, String change) async =>
      (await phone.phone.db.rawQuery(
        _changes[change]!.look,
      )).single.values.single;
  Future<void> expectMade(
    SyncedPhone phone,
    String change, {
    bool isMade = true,
  }) async => expect(
    await look(phone, change),
    isMade ? _changes[change]!.after : _changes[change]!.before,
    reason: '$change on ${phone.phone.name}',
  );
  Future<void> expectSame(SyncedPhone a, SyncedPhone b) async =>
      expectSameContent(await b.content, await a.content);

  for (final change in _changes.keys) {
    test('$change stays on a phone alone, also for a new one', () async {
      final a = await first();
      await expectMade(a, change, isMade: false);
      await a.turnOff();
      wait();
      await make(a, change);
      final content = await a.content;
      await a.goOn();
      final report = await a.sync();
      expect((report.outcome, report.isChanged), (SyncOutcome.done, false));
      await expectMade(a, change);
      expectSameContent(await a.content, content);
      final b = await world.phoneWith('b', past());
      final offer = await b.offer;
      expect((await b.setup.join(offer)).outcome, JoinOutcome.done);
      // Nobody knows there that it was deleted and not never seen.
      if (change != 'a deleted workout') await expectMade(b, change);
    });

    test('$change goes to a phone that stayed on', () async {
      final (a, b) = await two();
      await a.turnOff();
      wait();
      await make(a, change);
      // The other phone goes on meanwhile, without it.
      await b.phone.db.insert('WorkoutFolder', {'id': 'f', 'name': 'Gym'});
      await b.sync();
      await expectMade(b, change, isMade: false);
      await a.goOn();
      await world.settle();
      await expectMade(a, change);
      await expectMade(b, change);
      expect(await a.phone.db.query('WorkoutFolder'), hasLength(1));
      await expectSame(a, b);
    });

    for (final other in _changes.keys) {
      if (other == change) continue;
      test('$change here and $other there: both stay', () async {
        final (a, b) = await two();
        await a.turnOff();
        await b.turnOff();
        wait();
        await make(a, change);
        await make(b, other);
        await b.goOn();
        await b.sync();
        await a.goOn();
        await world.settle();
        for (final phone in [a, b]) {
          await expectMade(phone, change);
          await expectMade(phone, other);
        }
        await expectSame(a, b);
      });
    }
  }

  group('the same thing on two phones while one is off', () {
    Future<void> name(SyncedPhone phone, String name) => phone.phone.db.update(
      'WorkoutTemplate',
      {'name': name},
      where: "id = 'p'",
    );
    Future<List<Object?>> names(SyncedPhone phone) async => [
      for (final row in await phone.phone.db.query('WorkoutTemplate'))
        row['name'],
    ];

    test('the later change counts, not the later turning on', () async {
      final (a, b) = await two();
      await a.turnOff();
      wait();
      await name(a, 'Of March');
      await SyncEngine.note(a.around);
      wait();
      await name(b, 'Of April');
      await b.sync();
      wait();
      await a.goOn();
      await world.settle();
      expect([...await names(a), ...await names(b)], ['Of April', 'Of April']);
    });

    test('the other way round as well', () async {
      final (a, b) = await two();
      await a.turnOff();
      wait();
      await name(b, 'Of March');
      await b.sync();
      wait();
      await name(a, 'Of April');
      await SyncEngine.note(a.around);
      wait();
      await a.goOn();
      await world.settle();
      expect([...await names(a), ...await names(b)], ['Of April', 'Of April']);
    });

    test('noting needs no place and changes nothing that is shown', () async {
      final a = await first();
      await a.turnOff();
      a.isShut = true;
      await name(a, 'Mine');
      final content = await a.content;
      world.place.calls.clear();
      a.isRunning = true;
      await SyncEngine.note(a.around);
      expect(await a.values, isNot(contains(SyncValue.unsent)));
      a.isRunning = false;
      await SyncEngine.note(a.around);
      expect(await a.values, contains(SyncValue.unsent));
      expect(world.place.calls, isEmpty);
      expectSameContent(await a.content, content);
      // Without a sync there is nothing to note.
      final c = await world.phoneWith('c', past());
      await SyncEngine.note(c.around);
      expect(await SyncStore.exists(c.phone.db), isFalse);
    });
  });

  for (final answer in BrakeAnswer.values) {
    test('much that was deleted while off is asked: ${answer.name}', () async {
      final (a, b) = await two(past(workouts: 20));
      await a.turnOff();
      wait();
      await a.phone.db.delete('Workout', where: "id <> 'w3'");
      await SyncEngine.note(a.around);
      wait();
      await a.goOn();
      final report = await a.sync();
      expect(report.outcome, SyncOutcome.asks);
      expect(report.question!.side, BrakeSide.here);
      await a.sync(asked: report.question, answer: answer);
      await world.settle();
      final left = answer == BrakeAnswer.keep ? 20 : 1;
      expect(await a.phone.db.query('Workout'), hasLength(left));
      expect(await b.phone.db.query('Workout'), hasLength(left));
    });
  }

  test('killed at any step of turning off and on: nothing is lost', () async {
    var isDone = false;
    for (var at = 0; !isDone; at++) {
      final (a, b) = await two();
      var step = 0;
      Future<void> onStep({required bool isInTransaction}) async {
        if (step++ == at) throw Killed();
      }

      Future<void> tried(Future<void> Function() act) async {
        a.onStep = onStep;
        try {
          await act();
        } on Killed {
          a.restart();
        }
        a.onStep = null;
      }

      await tried(a.sync);
      await tried(a.turnOff);
      if (await SyncStore.turnedOffBook(a.phone.db) == null) await a.turnOff();
      for (final change in _changes.keys) {
        await make(a, change);
      }
      await tried(() => SyncEngine.note(a.around));
      await tried(a.goOn);
      if (await a.setup.remembers(SyncWorld.book)) await a.goOn();
      await tried(a.sync);
      await world.settle();
      for (final change in _changes.keys) {
        await expectMade(a, change);
        await expectMade(b, change);
      }
      await expectSame(a, b);
      isDone = step < at;
      world.place.files.clear();
      world.phones.clear();
      if (isDone) expect(at, greaterThan(8));
    }
  });

  test('the secrets are gone but the tables are not marked yet', () async {
    // As if the app was closed in the middle.
    final a = await first();
    a.identity.writer = null;
    await a.turnOff();
    await make(a, 'a new name of a plan');
    await a.goOn();
    expect((await a.sync()).outcome, SyncOutcome.done);
    await expectMade(a, 'a new name of a plan');
  });

  test('what was deleted elsewhere meanwhile is deleted here', () async {
    final (a, b) = await two();
    await a.turnOff();
    wait();
    await make(b, 'a deleted workout');
    await b.sync();
    await a.goOn();
    await a.sync();
    await expectMade(a, 'a deleted workout');
  });

  test('a phone goes on under its old id, and a copy of it does not', () async {
    final a = await first();
    final writer = a.identity.writer;
    await a.turnOff();
    final copy = await a.copy('copy', withIdentity: false);
    await a.goOn();
    await a.sync();
    expect(a.identity.writer, writer);
    await make(copy, 'a new name of a plan');
    await copy.goOn();
    await world.settle();
    final writers = {
      for (final name in world.place.files.keys) ?StateName.parse(name)?.writer,
    };
    expect(writers.length, greaterThan(1));
    expect(a.identity.writer, isNot(copy.identity.writer));
    await expectMade(a, 'a new name of a plan');
    await expectSame(a, copy);
  });

  test('a password that was changed meanwhile is taken along', () async {
    await world.protect('old');
    final (a, b) = await two();
    await a.turnOff();
    final lock = await world.seal!.lock.withPassword(
      world.crypt,
      book: SyncWorld.book,
      key: world.key,
      password: 'new',
      hardness: SyncWorld.hardness,
    );
    await b.engine.setLock(lock);
    await b.sync();
    await make(a, 'a corrected workout');
    await a.goOn();
    await world.settle();
    final locks = [
      for (final p in [a, b]) (await p.values)[SyncValue.lock],
    ];
    expect(locks.toSet(), hasLength(1));
    await expectMade(b, 'a corrected workout');
  });

  test('a known book is not joined, and an unknown one not gone on', () async {
    final a = await first();
    await expectLater(a.setup.goOn(SyncWorld.book), throwsStateError);
    await a.turnOff();
    await expectLater(a.offer, throwsStateError);
    await expectLater(a.setup.goOn('c' * 16), throwsStateError);
  });

  test(
    'once it is forgotten the place counts, and the offer says so',
    () async {
      final a = await first();
      await a.turnOff();
      for (final change in _changes.keys) {
        if (change != 'a deleted workout') await make(a, change);
      }
      await a.forget();
      final differs = (await a.offer).differs;
      expect(differs.workouts, 1);
      expect(differs.plans, ['Mine']);
      expect(differs.hasOtherSettings, isTrue);
      expect((await a.setup.join(await a.offer)).outcome, JoinOutcome.done);
      await expectMade(a, 'a new name of a plan', isMade: false);
    },
  );

  test('another book starts anew, and the old one is forgotten', () async {
    final a = await first();
    await a.turnOff();
    // Joining another one.
    final c = await world.phoneWith('c', Data(user: 'c')..workout('wc'));
    final other = 'c' * 16;
    await SyncEngine.begin(c.around, book: other);
    await c.sync();
    final offer = await a.setup.offer(other);
    expect((await a.setup.join(offer)).outcome, JoinOutcome.done);
    expect((await a.values)[SyncValue.book], other);
    expect(await a.values, isNot(contains(SyncValue.isOff)));
    a.restart();
    expect((await a.sync()).outcome, SyncOutcome.done);
    expect(await a.phone.db.query('Workout'), hasLength(5));

    // Beginning one in an empty place.
    await a.turnOff();
    world.place.files.clear();
    await SyncEngine.begin(a.around, book: 'd' * 16);
    a.restart();
    expect((await a.sync()).outcome, SyncOutcome.done);
    expect((await a.values)[SyncValue.book], 'd' * 16);
    expect(world.place.files, hasLength(1));
    // One that is on stays as it is.
    await expectLater(
      SyncEngine.begin(a.around, book: 'e' * 16),
      throwsStateError,
    );
  });

  test('a join of another book that fails keeps the old memory', () async {
    final a = await first();
    await a.turnOff();
    final c = await world.phoneWith('c', Data(user: 'c')..workout('wc'));
    final other = 'c' * 16;
    await SyncEngine.begin(c.around, book: other);
    await c.sync();
    final offer = await a.setup.offer(other);
    a.onStep = ({required isInTransaction}) async =>
        isInTransaction ? throw Killed() : null;
    await expectLater(a.setup.join(offer), throwsA(isA<Killed>()));
    a.onStep = null;
    expect(await a.setup.remembers(SyncWorld.book), isTrue);
  });

  test('the place moved: all is sent to the new one', () async {
    final a = await first();
    await a.turnOff();
    world.place.files.clear();
    await a.goOn();
    world.place.faultOf = (kind) => kind == 'write' ? Fault.offline : null;
    await expectLater(a.sync(), throwsException);
    world.place.faultOf = null;
    expect((await a.sync()).outcome, SyncOutcome.done);
    expect(world.place.files, hasLength(1));
  });
}
