import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/services/database_safety.dart';
import 'package:zenith/services/sync/brake.dart';
import 'package:zenith/services/sync/file_name.dart';
import 'package:zenith/services/sync/part.dart';
import 'package:zenith/services/sync/place.dart';
import 'package:zenith/services/sync/safety_copies.dart';
import 'package:zenith/services/sync/state_file.dart';
import 'package:zenith/services/sync/sync_engine.dart';
import 'package:zenith/services/sync/sync_setup.dart';
import 'package:zenith/services/sync/sync_store.dart';

import '../merge/merge_fixtures.dart';
import 'faulty_place.dart';
import 'sync_phones.dart';
import 'sync_world.dart';

/// The first join of a phone, against the real database code.
void main() {
  final lab = PhoneLab();
  late SyncWorld world;
  setUp(() async {
    await lab.setUp();
    world = SyncWorld(lab, 1);
  });
  tearDown(lab.tearDown);

  FaultyPlace place() => world.place;

  /// Phone a with [first] has begun, and phone b with [second] has not.
  Future<(SyncedPhone, SyncedPhone)> phones(Data first, Data second) async {
    final a = await world.phoneWith('a', first);
    await a.begin();
    await a.sync();
    world.time = world.time.add(const Duration(days: 1));
    return (a, await world.phoneWith('b', second));
  }

  Future<Set<Object?>> ids(SyncedPhone phone, String table) async => {
    for (final row in await phone.phone.db.query(table)) row['id'],
  };
  Future<Map<String, Object?>> profile(SyncedPhone phone) async =>
      (await phone.phone.db.query('UserData')).single;
  SafetyCopies copiesOf(SyncedPhone phone) =>
      SafetyCopies(DatabaseFiles(phone.phone.db.path));
  List<String> before() => [
    for (final name in place().files.keys)
      if (StateName.parse(name, kind: FileKind.before) != null) name,
  ];

  /// Both have the same in the end, and nothing is sent any more.
  Future<Map<String, List<String>>> expectSame(
    SyncedPhone a,
    SyncedPhone b,
  ) async {
    await world.settle();
    final content = await a.content;
    expectSameContent(await b.content, content);
    place().calls.clear();
    expect((await a.sync()).isChanged, isFalse);
    expect((await b.sync()).isChanged, isFalse);
    expect(place().calls, ['list', 'list']);
    return content;
  }

  Data past() => Data()
    ..exercise('custom-a', 'Sled')
    ..folder('f', 'Gym')
    ..plan('p', 'Push', slugs: ['custom-a', 'squat'], folder: 'f')
    ..workout('w1', plan: 'p', slugs: ['custom-a'])
    ..workout('w2')
    ..award('a1', 'w1')
    ..switched(1, 'w1', 'squat', 'custom-a')
    ..weight('k1', DateTime(2026, 1, 2, 8), 80);

  test('both phones have the same restored backup: nothing changes', () async {
    final (a, b) = await phones(past(), past());
    final all = await b.phone.everything;
    final offer = await b.offer;
    expect(offer.contents.hasNothingNew, isTrue);
    expect(offer.contents.inBoth, 2);
    expect(offer.contents.changed, 0);
    expect(offer.phones.single.name, 'phone a');
    final result = await b.setup.join(offer);
    expect(result.outcome, JoinOutcome.done);
    expect(await copiesOf(b).list(), isEmpty);
    final now = await b.phone.everything;
    for (final MapEntry(:key, :value) in all.entries) {
      expect(now[key], value, reason: key);
    }
    await expectSame(a, b);
  });

  test('both have different data: both have all of it', () async {
    final (a, b) = await phones(
      past(),
      Data(user: 'other')
        ..folder('g', 'Travel')
        ..folder('empty', 'Empty')
        ..plan('q', 'Pull', folder: 'g')
        ..workout('w3', plan: 'q')
        ..weight('k2', DateTime(2026, 1, 3, 8), 81)
        ..weight('k3', DateTime(2026, 1, 3, 20), 82),
    );
    final offer = await b.offer;
    expect(offer.contents.onlyInBackup, 1);
    expect(offer.contents.onlyOnPhone, 2);
    var told = 0;
    b.onShown = () async => told++;
    expect((await b.setup.join(offer)).outcome, JoinOutcome.done);
    expect(told, 1);
    await expectSame(a, b);
    for (final phone in [a, b]) {
      expect(await ids(phone, 'Workout'), {'w1', 'w2', 'w3'});
      expect(await ids(phone, 'WorkoutTemplate'), {'p', 'q'});
      expect(await ids(phone, 'WorkoutFolder'), {'f', 'g', 'empty'});
      expect(await ids(phone, 'WeightEntry'), {'k1', 'k2', 'k3'});
    }
  });

  test('an empty phone gets everything, and leaves no copies', () async {
    final (a, b) = await phones(past(), Data.empty());
    expect((await b.join()).outcome, JoinOutcome.done);
    expect(before(), isEmpty);
    expect(await copiesOf(b).list(), isEmpty);
    expect(await ids(b, 'Workout'), {'w1', 'w2'});
    await expectSame(a, b);
  });

  group('the profile', () {
    Data fresh(String user) => Data(user: user)
      ..['UserData'].single.addAll({
        'name': 'New',
        'units': 'imperial',
        'weeklyGoal': 1,
        'createdAt': '2026-12-01T00:00:00.000',
      });

    test('of a phone that was only set up does not count', () async {
      final (a, b) = await phones(past(), fresh('new'));
      expect((await b.join()).outcome, JoinOutcome.done);
      final content = await expectSame(a, b);
      expect(content['UserData'], (await a.content)['UserData']);
      final now = await profile(b);
      expect(
        (now['name'], now['units'], now['restSeconds']),
        ('Alex', 'metric', 120),
      );
      expect(now['createdAt'], startsWith('2026-01-01'));
    });

    test('of a phone with a past counts where the place has none', () async {
      final (a, b) = await phones(fresh('new'), past());
      expect((await b.join()).outcome, JoinOutcome.done);
      await expectSame(a, b);
      expect((await profile(a))['name'], 'Alex');
      expect((await profile(a))['units'], 'metric');
    });

    test('of the place counts if both have a past', () async {
      final (a, b) = await phones(
        past(),
        fresh('new')..workout('w3', at: DateTime(2026, 5)),
      );
      expect((await b.join()).outcome, JoinOutcome.done);
      await expectSame(a, b);
      expect((await profile(b))['name'], 'Alex');
    });
  });

  test('plans with the same name are one only if they are the same', () async {
    final (a, b) = await phones(
      Data()
        ..plan('p', 'Push', slugs: ['squat', 'bench-press'], kg: 60)
        ..plan('q', 'Legs', slugs: ['squat'])
        ..workout('w1'),
      Data(user: 'other')
        ..plan('same', ' push', slugs: ['squat', 'bench-press'], kg: 100)
        ..plan('other', 'legs', slugs: ['leg-press'])
        ..workout('w3', plan: 'same'),
    );
    expect((await b.join()).outcome, JoinOutcome.done);
    await expectSame(a, b);
    for (final phone in [a, b]) {
      expect(await ids(phone, 'WorkoutTemplate'), {'p', 'q', 'other'});
      final workout = await phone.phone.db.query('Workout', where: "id = 'w3'");
      // The workout goes on from the plan that is there.
      expect(workout.single['templateId'], 'p');
    }
  });

  test('the same plan, renamed and changed since: that of the place', () async {
    final (a, b) = await phones(
      past()..plan('q', 'Legs', kg: 80),
      past()..plan('q', 'Legs and back', slugs: ['pull-up'], kg: 100),
    );
    expect((await b.join()).outcome, JoinOutcome.done);
    await expectSame(a, b);
    final plan = await b.phone.db.query('WorkoutTemplate', where: "id = 'q'");
    expect(plan.single['name'], 'Legs');
    // The other one can still be found.
    final name = before().single;
    final state = StateFile.decode(name, place().files[name]!);
    expect(state.parts['plan/q/name']!.value, contains('Legs and back'));
  });

  test('two own exercises with the same old slug stay two', () async {
    final (a, b) = await phones(
      past(),
      Data(user: 'other')
        ..exercise('custom-a', 'Rope')
        ..workout('w3', slugs: ['custom-a']),
    );
    expect((await b.join()).outcome, JoinOutcome.done);
    await expectSame(a, b);
    for (final phone in [a, b]) {
      final names = {
        for (final row in await phone.phone.db.rawQuery(
          'SELECT w.workoutId, e.name FROM WorkoutExercise w '
          "JOIN Exercise e ON e.slug = w.exerciseSlug WHERE w.workoutId != ''",
        ))
          row['workoutId']: row['name'],
      };
      expect(names['w1'], 'Sled');
      expect(names['w3'], 'Rope');
    }
  });

  test('a body weight of the same day on both: that of the place', () async {
    final (a, b) = await phones(
      past(),
      Data(user: 'other')
        ..weight('x1', DateTime(2026, 1, 2, 21), 79)
        ..weight('x2', DateTime(2026, 1, 3, 21), 78),
    );
    expect((await b.join()).outcome, JoinOutcome.done);
    await expectSame(a, b);
    expect(await ids(b, 'WeightEntry'), {'k1', 'x2'});
  });

  group('a join that would empty a lot', () {
    Data many({required bool isEmptied}) {
      final data = Data();
      for (var i = 0; i < 12; i++) {
        data.workout('w$i', at: DateTime(2026, 1, i + 1));
      }
      if (isEmptied) data['WorkoutSet'].clear();
      return data;
    }

    test('is asked about, and nothing has happened by then', () async {
      final (_, b) = await phones(
        many(isEmptied: true),
        many(isEmptied: false),
      );
      final all = await b.phone.everything;
      final result = await b.join();
      expect(result.outcome, JoinOutcome.asks);
      expect(result.question!.workouts, 12);
      expect(await b.phone.everything, all);
      expect(await copiesOf(b).list(), isEmpty);
    });

    for (final answer in BrakeAnswer.values) {
      test('goes on with the answer ${answer.name}', () async {
        final (a, b) = await phones(
          many(isEmptied: true),
          many(isEmptied: false),
        );
        final content = await b.content;
        expect((await b.join(answer)).outcome, JoinOutcome.done);
        expect(before(), hasLength(1), reason: 'sent once');
        final now = await expectSame(a, b);
        final isKept = answer == BrakeAnswer.keep;
        expect(now['workouts'], isKept ? content['workouts'] : isNot(isEmpty));
        expect(
          await a.phone.db.query('WorkoutSet'),
          hasLength(isKept ? 24 : 0),
        );
      });
    }
  });

  test('nothing is joined while a workout is running', () async {
    final (_, b) = await phones(past(), Data()..workout('r', status: 1));
    b.isRunning = true;
    final all = await b.phone.everything;
    expect((await b.join()).outcome, JoinOutcome.workout);
    expect(await b.phone.everything, all);
    expect(before(), isEmpty);
  });

  test('a workout that starts in the last moment stops the join', () async {
    final (_, b) = await phones(past(), Data()..workout('w3'));
    final all = await b.phone.everything;
    final offer = await b.offer;
    b.onStep = ({required isInTransaction}) async =>
        b.isRunning = isInTransaction;
    expect((await b.setup.join(offer)).outcome, JoinOutcome.workout);
    expect(await b.phone.everything, all);
    expect(await copiesOf(b).list(), isEmpty);
  });

  test('something new since the offer makes another offer', () async {
    final (a, b) = await phones(past(), Data(user: 'other')..workout('w3'));
    final offer = await b.offer;
    await b.phone.add(
      (Data.empty()..workout('w4', at: DateTime(2026, 6))).rows,
    );
    final all = await b.phone.everything;
    final result = await b.setup.join(offer);
    expect(result.outcome, JoinOutcome.changed);
    expect(await b.phone.everything, all);
    expect(result.offer!.contents.onlyInBackup, 2);
    final next = await b.setup.join(result.offer!);
    expect(next.outcome, JoinOutcome.done);
    await expectSame(a, b);
    expect(await ids(a, 'Workout'), {'w1', 'w2', 'w3', 'w4'});
  });

  test('a phone that is set up cannot join', () async {
    final (a, _) = await phones(past(), Data());
    await expectLater(a.join(), throwsStateError);
  });

  group('the safety copy', () {
    test('is there and can be opened before the first change', () async {
      final (_, b) = await phones(past(), Data()..workout('w3'));
      final content = await b.content;
      var looked = 0;
      b.onStep = ({required isInTransaction}) async {
        if (!isInTransaction || looked++ > 0) return;
        final path = copiesOf(b).pathOf((await copiesOf(b).list()).single);
        final copy = await lab.phone('c', bytes: File(path).readAsBytesSync());
        expectSameContent(await copy.content(), content);
        expect(await SyncStore.exists(copy.db), isFalse);
        // The phone itself is still as it was for everybody else.
        final same = await lab.phone('d', bytes: b.phone.bytes);
        expectSameContent(await same.content(), content);
      };
      expect((await b.join()).outcome, JoinOutcome.done);
      expect(looked, greaterThan(0));
      final name = (await copiesOf(b).list()).single;
      expect((await b.values)[SyncValue.safetyCopy], name);
    });

    test('is never written over, and the last three stay', () async {
      final (_, b) = await phones(past(), Data()..workout('w3'));
      final path = b.phone.db.path;
      for (var i = 1; i < 9; i += 2) {
        File('$path.before-sync-$i').writeAsStringSync('$i');
      }
      expect((await b.join()).outcome, JoinOutcome.done);
      expect(await copiesOf(b).list(), [
        'before-sync-5',
        'before-sync-7',
        'before-sync-8',
      ]);
      expect(File('$path.before-sync-7').readAsStringSync(), '7');
    });

    test('that cannot be made stops the join', () async {
      final (_, b) = await phones(past(), Data()..workout('w3'));
      final all = await b.phone.everything;
      // Nothing can be copied to where a folder is.
      Directory('${b.phone.db.path}.check').createSync();
      await expectLater(b.join(), throwsA(isA<NoSafetyCopy>()));
      expect(await b.phone.everything, all);
    });
  });

  test('what the phone had is in the place before it joins', () async {
    final (a, b) = await phones(past(), Data(user: 'other')..workout('w3'));
    final content = await b.content;
    expect((await b.join()).outcome, JoinOutcome.done);
    final name = before().single;
    final state = StateFile.decode(name, place().files[name]!);
    expect(state.parts.keys, contains('workout/w3/life'));
    expect(state.parts.keys, isNot(contains('workout/w1/life')));
    expect(state.phone, 'phone b');
    expect(content['workouts'], hasLength(4));
    // Nobody joins it, and nobody takes it for the data of somebody else.
    for (final phone in [a, b]) {
      final report = await phone.sync();
      expect(report.hasOtherBook, isFalse);
      expect(report.damaged, 0);
      final files = await SyncStore.readFiles(phone.phone.db);
      expect(files, isNot(contains(name)));
    }
    expect(place().files, contains(name));
  });

  test('nothing is joined if that did not arrive whole', () async {
    final (_, b) = await phones(past(), Data(user: 'other')..workout('w3'));
    final content = await b.content;
    for (final fault in [Fault.nothingSaidWhole, Fault.halfFileSaidWhole]) {
      place().faultOf = (kind) => kind == 'write' ? fault : null;
      await expectLater(b.join(), throwsA(isA<PlaceError>()));
      expectSameContent(await b.content, content);
      expect(await SyncStore.exists(b.phone.db), isFalse);
    }
    place().faultOf = null;
    expect((await b.join()).outcome, JoinOutcome.done);
  });

  group('whatever fails', () {
    late SyncedPhone b;
    late Map<String, Uint8List> files;
    late Map<String, Uint8List> start;
    late Map<String, List<String>> old;
    late Map<String, List<String>> joined;
    late int steps;

    setUp(() async {
      (_, b) = await phones(past(), Data(user: 'other')..workout('w3'));
      old = await b.phone.everything;
      files = {...place().files};
      b.phone.waitsForDisk = true;
      start = b.phone.filesNow;
      await b.phone.startWith(start);
      steps = 0;
      b.onStep = ({required isInTransaction}) async => steps++;
      expect((await b.join()).outcome, JoinOutcome.done);
      b.onStep = null;
      joined = await b.content;
    });

    Future<void> goBack() async {
      await b.phone.startWith(start);
      b.onStep = null;
      place()
        ..faultOf = null
        ..files.clear()
        ..files.addAll(files);
    }

    test('the app is closed at any step', () async {
      expect(steps, greaterThan(4));
      for (var at = 0; at < steps; at++) {
        await goBack();
        final offer = await b.offer;
        var step = 0;
        late Map<String, Uint8List> disk;
        b.onStep = ({required isInTransaction}) async {
          if (step++ != at) return;
          disk = b.phone.filesNow;
          throw Killed();
        };
        await expectLater(b.setup.join(offer), throwsA(isA<Killed>()));
        // What a phone finds whose battery went empty in that moment.
        await b.phone.startWith(disk);
        expect(await b.phone.everything, old, reason: 'step $at');
        b.onStep = null;
        expect((await b.join()).outcome, JoinOutcome.done);
        expectSameContent(await b.content, joined, reason: 'step $at');
      }
    });

    test('the place fails in any call', () async {
      for (final kind in ['list', 'read', 'write']) {
        for (final fault in Fault.values) {
          if (kind != 'write' &&
              const [
                Fault.full,
                Fault.halfFile,
                Fault.halfFileSaidWhole,
                Fault.nothingSaidWhole,
              ].contains(fault)) {
            continue;
          }
          for (var at = 0; at < (kind == 'read' ? 2 : 1); at++) {
            await goBack();
            var call = 0;
            place().faultOf = (now) =>
                now == kind && call++ == at ? fault : null;
            try {
              await b.join();
              expectSameContent(await b.content, joined);
            } on PlaceError {
              expect(await b.phone.everything, old, reason: '$kind $fault');
            } on CannotJoin {
              expect(await b.phone.everything, old, reason: '$kind $fault');
            }
            place().faultOf = null;
            if (await SyncStore.exists(b.phone.db)) continue;
            expect((await b.join()).outcome, JoinOutcome.done);
            expectSameContent(await b.content, joined);
          }
        }
      }
    });
  });

  group('what is in the place', () {
    test('is listed by book', () async {
      final b = await world.phone('b', isSetUp: false);
      expect(await b.setup.look(), isEmpty);
      final (_, _) = await phones(past(), Data());
      final savedAt = StateName.parse(place().files.keys.single)!.savedAt;
      expect(await b.setup.look(), [
        (book: SyncWorld.book, phones: 1, isLocked: false, savedAt: savedAt),
      ]);
      await world.protect('correct horse');
      final c = await world.phone('c', isSetUp: false);
      await SyncEngine.begin(c.around, book: 'c' * 16, lock: world.seal!.lock);
      await c.sync();
      final later = StateName.parse(place().files.keys.last)!.savedAt;
      expect(await b.setup.look(), [
        (book: SyncWorld.book, phones: 1, isLocked: false, savedAt: savedAt),
        (book: 'c' * 16, phones: 1, isLocked: true, savedAt: later),
      ]);
    });

    test('is not joined if a file, or a part of it, is too new', () async {
      final (a, b) = await phones(past(), Data());
      final state = StateFile.decode(
        place().files.keys.single,
        place().files.values.single,
      );
      await a.edit('finish');
      await a.sync();
      final last = place().files.keys.last;
      final odd = PhoneState(
        book: state.book,
        writer: state.writer,
        phone: state.phone,
        app: state.app,
        saved: state.saved,
        parts: {
          ...state.parts,
          'weight/x': Part(state.parts.values.first.stamp, '{"value":"heavy"}'),
        },
      );
      for (final bytes in [
        StateFile.encode(last, state, needs: 99),
        StateFile.encode(last, odd),
      ]) {
        place().files[last] = bytes;
        await expectLater(
          b.offer,
          throwsA(
            isA<CannotJoin>().having(
              (error) => error.problem,
              'problem',
              JoinProblem.tooNew,
            ),
          ),
        );
      }
    });

    test('is read from an older file if the last is damaged', () async {
      final (a, b) = await phones(past(), Data());
      await a.edit('finish');
      world.time = world.time.add(const Duration(minutes: 1));
      await a.sync();
      final last = place().files.keys.last;
      place().files[last] = Uint8List.sublistView(place().files[last]!, 0, 99);
      for (final saysSizes in [true, false]) {
        place().saysSizes = saysSizes;
        final offer = await b.offer;
        expect(offer.damaged, 1);
        expect(offer.contents.onlyOnPhone, 2);
      }
    });

    test(
      'is read again, not from an older file, if an answer is cut',
      () async {
        final (a, b) = await phones(past(), Data());
        await a.edit('finish');
        world.time = world.time.add(const Duration(minutes: 1));
        await a.sync();
        for (final saysSizes in [true, false]) {
          place().saysSizes = saysSizes;
          var reads = 0;
          place().faultOf = (kind) =>
              kind == 'read' && reads++ == 0 ? Fault.cutAnswer : null;
          await expectLater(b.offer, throwsA(isA<PlaceError>()));
          place().faultOf = null;
          expect((await b.offer).damaged, 0);
        }
      },
    );

    test('cannot be joined if it is empty or all is damaged', () async {
      final (_, b) = await phones(past(), Data());
      Matcher because(JoinProblem problem) => throwsA(
        isA<CannotJoin>().having((e) => e.problem, 'problem', problem),
      );
      final name = place().files.keys.single;
      place().files[name] = Uint8List(10);
      await expectLater(b.offer, because(JoinProblem.damaged));
      place().files.clear();
      await expectLater(b.offer, because(JoinProblem.nothing));
    });

    test('can have a password, which the phone takes along', () async {
      await world.protect('correct horse');
      final (a, b) = await phones(past(), Data(user: 'other')..workout('w3'));
      final lock = await world.seal!.lock.withPassword(
        world.crypt,
        book: SyncWorld.book,
        key: world.key,
        password: 'another one',
        hardness: SyncWorld.hardness,
      );
      await a.engine.setLock(lock);
      await a.sync();
      expect((await b.join()).outcome, JoinOutcome.done);
      expect(
        (await b.values)[SyncValue.lock],
        (await a.values)[SyncValue.lock],
      );
      expect(
        StateFile.isLocked(before().single, place().files[before().single]!),
        isTrue,
      );
      await expectSame(a, b);
    });
  });
}
