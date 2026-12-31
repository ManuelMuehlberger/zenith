import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/services/dao/plan_dao.dart';
import 'package:zenith/services/dao/workout_dao.dart';
import 'package:zenith/services/dao/workout_exercise_dao.dart';
import 'package:zenith/services/sync/brake.dart';
import 'package:zenith/services/sync/file_name.dart';
import 'package:zenith/services/sync/part.dart';
import 'package:zenith/services/sync/phone_book.dart';
import 'package:zenith/services/sync/place.dart';
import 'package:zenith/services/sync/state_file.dart';
import 'package:zenith/services/sync/sync_engine.dart';
import 'package:zenith/services/sync/sync_schema.dart';
import 'package:zenith/services/sync/sync_store.dart';

import 'faulty_place.dart';
import 'random_edits.dart';
import 'sync_phones.dart';
import 'sync_world.dart';

/// Every rule that keeps data safe, one by one, against the real engine. What
/// they do together is in random_sync_test.dart.
void main() {
  final lab = PhoneLab();
  late SyncWorld world;
  late SyncedPhone a;
  late SyncedPhone b;

  setUp(() async {
    await lab.setUp();
    world = SyncWorld(lab, 1);
    a = await world.phone('a');
    b = await world.phone('b');
    await setUpProfile(a.phone);
  });
  tearDown(lab.tearDown);

  FaultyPlace place() => world.place;
  List<String> callsOf(String kind) => [
    for (final call in place().calls)
      if (call.startsWith(kind)) call,
  ];

  Future<SyncReport> sync(SyncedPhone phone) async {
    world.time = world.time.add(const Duration(minutes: 1));
    return phone.sync();
  }

  Future<void> make(SyncedPhone phone, String kind, [int count = 1]) async {
    for (var i = 0; i < count; i++) {
      world.time = world.time.add(const Duration(minutes: 1));
      await phone.edit(kind);
    }
  }

  Future<int> count(SyncedPhone phone, String table) async =>
      (await phone.phone.db.query(table)).length;

  Future<void> rename(SyncedPhone phone, String name) async {
    world.time = world.time.add(const Duration(minutes: 1));
    await phone.phone.db.update('WorkoutTemplate', {'name': name});
  }

  /// A run without a network notes when something was changed.
  Future<void> syncOffline(SyncedPhone phone) async {
    place().faultOf = (_) => Fault.offline;
    await expectLater(sync(phone), throwsA(isA<PlaceError>()));
    place().faultOf = null;
  }

  Future<Object?> nameOn(SyncedPhone phone) async =>
      (await phone.phone.db.query('WorkoutTemplate')).single['name'];

  Future<void> expectSame([Iterable<SyncedPhone>? phones]) async {
    final contents = [
      for (final phone in phones ?? world.phones) await phone.content,
    ];
    for (final content in contents.skip(1)) {
      expectSameContent(content, contents.first);
    }
  }

  List<String> filesOf(String writer) => [
    for (final name in place().files.keys)
      if (StateName.parse(name)?.writer == writer) name,
  ]..sort();

  Future<String> writerOf(SyncedPhone phone) async =>
      (await phone.values)[SyncValue.writer]!;

  /// Puts a file with [parts] into the place, as another phone would.
  String put(
    Book parts, {
    String writer = 'cccccccccccccccc',
    String book = SyncWorld.book,
    int needs = StateFile.format,
  }) {
    final name = StateName.of(
      book: book,
      stamp:
          '${(place().files.length + 1).toString().padLeft(9, '0')}-0000-$writer',
      random: world.newId(),
    ).text;
    place().files[name] = StateFile.encode(
      name,
      PhoneState(
        book: book,
        writer: writer,
        phone: 'c',
        app: '9.9.9',
        saved: DateTime(2026),
        parts: parts,
      ),
      needs: needs,
    );
    return name;
  }

  test('two phones have the same, and then nothing happens', () async {
    await make(a, 'finish', 3);
    await make(a, 'plan', 2);
    await make(b, 'folder');
    await sync(a);
    expect((await sync(b)).outcome, SyncOutcome.done);
    final report = await sync(a);
    expect((report.outcome, report.isChanged), (SyncOutcome.done, true));
    await expectSame();
    expect(await count(b, 'Workout'), 3);

    // The first runs still read what the other one sent last.
    await sync(b);
    place().calls.clear();
    for (final phone in [a, b, a, b]) {
      final before = await phone.phone.everything;
      expect((await sync(phone)).isChanged, isFalse);
      expectSameContent(await phone.phone.everything, before);
    }
    expect(place().calls, ['list', 'list', 'list', 'list']);
  });

  test('a new and empty phone takes everything and empties nobody', () async {
    await make(a, 'finish', 12);
    await make(a, 'plan', 4);
    await sync(a);
    final before = await a.content;
    final report = await sync(b);
    expect(report.question, isNull);
    await sync(a);
    expectSameContent(await a.content, before);
    expectSameContent(await b.content, before);
  });

  test('two callers at once share one run', () async {
    final runs = await Future.wait([a.engine.run(), a.engine.run()]);
    expect(identical(runs[0], runs[1]), isTrue);
    expect(callsOf('list'), hasLength(1));
  });

  group('sending', () {
    test('comes before anything of others is taken', () async {
      await make(a, 'plan');
      await sync(a);
      await sync(b);
      await rename(a, 'A');
      await syncOffline(a);
      await rename(b, 'B');
      await sync(b);
      place().faultOf = (kind) => kind == 'write' ? Fault.full : null;
      await expectLater(sync(a), throwsA(isA<PlaceError>()));
      // The A is only here, so the later B must not replace it yet.
      expect(await nameOn(a), 'A');
      place().faultOf = null;
      await sync(a);
      expect(await nameOn(a), 'B');
      final sent = [
        for (final name in filesOf(await writerOf(a)))
          for (final part in StateFile.decode(
            name,
            place().files[name]!,
          ).parts.values)
            part.value,
      ];
      expect(sent, contains('{"name":"A"}'));
    });

    test('of a change made during a run comes before it is replaced', () async {
      await make(a, 'plan');
      await sync(a);
      await sync(b);
      b.skew = const Duration(days: 1);
      await rename(b, 'Won');
      await sync(b);
      // After this phone looked for changes, and before it takes the other's.
      a.onStep = ({required isInTransaction}) async {
        if (isInTransaction || callsOf('read').isEmpty) return;
        a.onStep = null;
        await rename(a, 'Lost');
      };
      place().calls.clear();
      await sync(a);
      expect(await nameOn(a), 'Won');
      final kept = (await SyncStore.readFiles(
        a.phone.db,
      )).values.singleWhere((file) => file.holdsLost).name;
      expect([
        for (final part in StateFile.decode(
          kept,
          place().files[kept]!,
        ).parts.values)
          part.value,
      ], contains('{"name":"Lost"}'));
    });

    for (final fault in [
      Fault.halfFileSaidWhole,
      Fault.nothingSaidWhole,
      Fault.halfFile,
      Fault.lostAnswer,
      Fault.full,
      Fault.offline,
      Fault.refused,
    ]) {
      test('does not count after ${fault.name}, and is done again', () async {
        await make(a, 'finish');
        var isFirst = true;
        place().faultOf = (kind) {
          if (kind != 'write' || !isFirst) return null;
          isFirst = false;
          return fault;
        };
        final isTold = !fault.name.endsWith('SaidWhole');
        await expectLater(
          sync(a),
          throwsA(
            isA<PlaceError>().having(
              (it) => it.problem == PlaceProblem.strange,
              'found out by reading it back',
              !isTold,
            ),
          ),
        );
        expect((await a.values)[SyncValue.verified], isNull);
        await sync(a);
        await sync(b);
        await expectSame();
        // Half files are removed once there is a whole one.
        for (final MapEntry(:key, :value) in place().files.entries) {
          expect(() => StateFile.decode(key, value), returnsNormally);
        }
      });
    }

    for (final isNoted in [false, true]) {
      final when = isNoted ? 'and one was noted since' : 'and one came since';
      test('counts only for what was in the file, $when', () async {
        await make(a, 'plan');
        a.onStep = ({required isInTransaction}) async {
          if (callsOf('write').length != 1 || isInTransaction) return;
          a.onStep = null;
          await rename(a, 'Later');
          if (!isNoted) return;
          // As a second engine would, in the background.
          await a.phone.db.transaction((txn) async {
            await (await PhoneBook.open(txn)).note(now: a.now);
          });
        };
        await sync(a);
        await sync(b);
        expect(await nameOn(b), 'Later');
      });
    }

    test('is done again if the file is gone, cut or emptied', () async {
      await make(a, 'finish');
      await sync(a);
      for (final damage in <void Function(String name)>[
        (name) => place().files.remove(name),
        (name) => place().files[name] = Uint8List.sublistView(
          place().files[name]!,
          0,
          20,
        ),
        (name) => place().files[name] = Uint8List(0),
        (_) => place().files.clear(),
      ]) {
        for (final saysSizes in [true, false]) {
          place().saysSizes = saysSizes;
          final last = (await a.values)[SyncValue.verified]!;
          damage(last);
          await sync(a);
          final now = (await a.values)[SyncValue.verified]!;
          expect(now, isNot(last));
          final state = StateFile.decode(now, place().files[now]!);
          expect(state.parts, await SyncStore.readBook(a.phone.db));
          await sync(a);
          expect((await a.values)[SyncValue.verified], now, reason: 'at rest');
        }
      }
    });

    test('passes on what only a lost phone had sent', () async {
      await make(a, 'finish');
      await sync(a);
      final own = await writerOf(b);
      await sync(b);
      final whole = filesOf(await writerOf(a)).single;
      final before = filesOf(own).length;
      // The file of A is gone, and A too. A third phone only has B.
      place().files.remove(whole);
      await sync(b);
      expect(filesOf(own), hasLength(before + 1));
      final c = await world.phone('c');
      await sync(c);
      await expectSame([b, c]);
    });
  });

  group('one id for one phone', () {
    test(
      'a copy without the id takes a new one, the first keeps its',
      () async {
        await make(a, 'finish');
        await sync(a);
        final writer = await writerOf(a);
        final copy = await a.copy('copy', withIdentity: false);
        await make(copy, 'plan');
        await sync(copy);
        expect(await writerOf(copy), isNot(writer));
        expect(copy.identity.writer, await writerOf(copy));
        await sync(a);
        expect(await writerOf(a), writer);
        await expectSame([a, copy]);
      },
    );

    test('a copy with the id is found by its files', () async {
      await make(a, 'finish');
      await sync(a);
      final copy = await a.copy('copy', withIdentity: true);
      // Both change something under one id, one after the other.
      await make(a, 'plan');
      await make(copy, 'folder');
      await sync(a);
      await sync(copy);
      expect(await writerOf(copy), isNot(await writerOf(a)));
      await world.settle();
      await expectSame();
      expect(await count(b, 'WorkoutFolder'), 1);
      expect(await count(b, 'WorkoutTemplate'), 1);
    });

    test('two copies that write at the same moment lose nothing', () async {
      await make(a, 'finish');
      await sync(a);
      await sync(b);
      final copy = await a.copy('copy', withIdentity: true);
      await make(a, 'plan');
      await make(copy, 'folder');
      // Neither sees the file of the other in its list.
      place().faultOf = (kind) => kind == 'list' ? Fault.oldList : null;
      await sync(a);
      await sync(copy);
      expect(await writerOf(copy), await writerOf(a));
      place().faultOf = null;
      // Another phone reads both, not only the last one.
      await sync(b);
      expect(await count(b, 'WorkoutFolder'), 1);
      expect(await count(b, 'WorkoutTemplate'), 1);
      await world.settle();
      await expectSame();
      expect(await writerOf(copy), isNot(await writerOf(a)));
    });

    for (final isCopyLost in [false, true]) {
      final who = isCopyLost ? 'the first phone' : 'the copy';
      test(
        'what a new phone skips under a shared id comes from $who',
        () async {
          await make(a, 'finish');
          await sync(a);
          final copy = await a.copy('copy', withIdentity: true);
          await make(a, 'plan');
          await make(copy, 'folder');
          place().faultOf = (kind) => kind == 'list' ? Fault.oldList : null;
          await sync(a);
          await sync(copy);
          place().faultOf = null;
          // It reads only the last file of a phone that it never heard of.
          final c = await world.phone('c');
          await sync(c);
          expect(await count(c, 'WorkoutTemplate'), 0);
          // The other phone of the two is never used again.
          final left = isCopyLost ? a : copy;
          await world.settle(some: [left, c]);
          await expectSame([left, c]);
          expect(await count(c, 'WorkoutTemplate'), 1);
          expect(await count(c, 'WorkoutFolder'), 1);
        },
      );
    }

    test('a database that is set back sends all under a new id', () async {
      await make(a, 'finish');
      await sync(a);
      final early = a.phone.bytes;
      await make(a, 'finish', 2);
      await sync(a);
      final writer = await writerOf(a);
      await a.phone.putBack(early);
      a.restart();
      await make(a, 'plan');
      await sync(a);
      expect(await writerOf(a), isNot(writer));
      await sync(b);
      await sync(a);
      await expectSame();
      expect(await count(a, 'Workout'), 3);
      expect(await count(b, 'WorkoutTemplate'), 1);
    });

    test('an old copy of a deleted plan does not bring it back', () async {
      await make(a, 'plan', 2);
      await sync(a);
      await sync(b);
      final early = a.phone.bytes;
      final id = (await a.phone.db.query('WorkoutTemplate')).first['id'];
      await a.phone.run(() => PlanDao().delete(id! as String));
      await sync(a);
      await a.phone.putBack(early);
      a.restart();
      await world.settle();
      await expectSame();
      expect(await count(a, 'WorkoutTemplate'), 1);
    });
  });

  group('files of others', () {
    test('that are damaged stop nothing and are read only once', () async {
      await make(a, 'finish');
      await sync(a);
      final early = filesOf(await writerOf(a)).single;
      await make(a, 'plan');
      await sync(a);
      final last = filesOf(await writerOf(a)).last;
      final whole = place().files[last]!;
      place().files[last] = Uint8List.sublistView(whole, 0, 100);
      place().files['notes.txt'] = Uint8List.fromList([1]);
      final report = await sync(b);
      expect(report.damaged, 1);
      expect(report.outcome, SyncOutcome.done);
      // The one before it is taken instead.
      expect(await count(b, 'Workout'), 1);
      expect(callsOf('read $early'), hasLength(2));
      place().calls.clear();
      await sync(b);
      expect(callsOf('read $last'), isEmpty);
      // It was only half there yet.
      place().files[last] = whole;
      expect((await sync(b)).damaged, 0);
      expect(await count(b, 'WorkoutTemplate'), 1);
    });

    test('that arrive cut are read again the next time', () async {
      await make(a, 'finish');
      await sync(a);
      await sync(b);
      await make(a, 'finish');
      await sync(a);
      place().faultOf = (kind) => kind == 'read' ? Fault.cutAnswer : null;
      final report = await sync(b);
      expect((report.outcome, report.damaged), (SyncOutcome.done, 0));
      expect(await count(b, 'Workout'), 1);
      place().faultOf = null;
      await sync(b);
      expect(await count(b, 'Workout'), 2);
    });

    test('of a newer app wait for an update and are then read', () async {
      await sync(b);
      final name = put({
        'folder/f': Part(
          '${'1'.padLeft(9, '0')}-0000-${'c' * 16}',
          '{"name":"F"}',
        ),
      }, needs: StateFile.format + 1);
      final report = await sync(b);
      expect((report.outcome, report.needsUpdate), (SyncOutcome.done, true));
      expect(callsOf('read $name'), hasLength(1));
      await sync(b);
      expect(callsOf('read $name'), hasLength(1));
      // Only the version of the app counts here, the format is the same still.
      b.app = '2.0.0';
      b.restart();
      await sync(b);
      expect(callsOf('read $name'), hasLength(2));
    });

    test('of somebody else are not joined, and it is said', () async {
      await sync(b);
      put({
        'folder/f': Part(
          '${'1'.padLeft(9, '0')}-0000-${'c' * 16}',
          '{"name":"F"}',
        ),
      }, book: 'otherotherother1');
      final before = await b.content;
      final report = await sync(b);
      expect((report.outcome, report.hasOtherBook), (SyncOutcome.done, true));
      expectSameContent(await b.content, before);
      expect(callsOf('read state.other'), isEmpty);
    });

    test('with fields and kinds that this app does not know', () async {
      await make(a, 'plan');
      await sync(a);
      final id = (await a.phone.db.query('WorkoutTemplate')).single['id'];
      final later = '${'zz'.padLeft(9, '0')}-0000-${'c' * 16}';
      const about = '{"colour":"red","name":"New"}';
      final other = {
        ...await SyncStore.readBook(a.phone.db),
        'plan/$id/name': Part(later.replaceFirst('0000000', '9999999'), about),
        'plan/$id/tags': Part(later, '["x"]'),
        'playlist/1': Part(later, '{"song":1}'),
      };
      put(other);
      await sync(b);
      expect(await nameOn(b), 'New');
      // This app changes the name, and the colour stays.
      world.time = DateTime.utc(2400);
      await rename(b, 'Mine');
      await sync(b);
      final book = await SyncStore.readBook(b.phone.db);
      expect(jsonDecode(book['plan/$id/name']!.value!), {
        'colour': 'red',
        'name': 'Mine',
      });
      final last = (await b.values)[SyncValue.verified]!;
      final sent = StateFile.decode(last, place().files[last]!).parts;
      expect(sent['plan/$id/tags']!.value, '["x"]');
      expect(sent['playlist/1']!.value, '{"song":1}');
    });

    test('with a part that only a later version can read', () async {
      await sync(b);
      final stamp = '${'1'.padLeft(9, '0')}-0000-${'c' * 16}';
      final whole = {
        'folder/f': Part(stamp, '{"name":"F"}'),
        'folder/g': Part(stamp, '{"name":"G"}'),
      };
      final early = put({'folder/g': whole['folder/g']!});
      final name = put({
        ...whole,
        // No version writes this today.
        'folder/g': Part(stamp, '["G"]'),
      });
      var report = await sync(b);
      expect((report.outcome, report.damaged), (SyncOutcome.done, 1));
      // The rest is taken, and an earlier file has the part.
      expect(await count(b, 'WorkoutFolder'), 2);
      expect(callsOf('read $early'), hasLength(1));
      report = await sync(b);
      expect((report.damaged, callsOf('read $name').length), (1, 1));
      final file = (await SyncStore.readFiles(b.phone.db))[name]!;
      expect(file.state, FileState.partly);

      // The update can, here by a file that is right now.
      b.app = '2.0.0';
      b.restart();
      place().files.remove(early);
      report = await sync(b);
      expect(callsOf('read $name'), hasLength(2));
      expect(report.damaged, 1);
    });

    test('that list twice, or without a size', () async {
      place()
        ..listsTwice = true
        ..saysSizes = false;
      await make(a, 'finish');
      await sync(a);
      await sync(b);
      await expectSame();
      expect(place().files, hasLength(2));
    });

    test('of three phones whose lists are old', () async {
      final c = await world.phone('c');
      for (final phone in [a, b, c]) {
        await make(phone, 'finish');
        place().faultOf = (kind) => kind == 'list' ? Fault.oldList : null;
        await sync(phone);
      }
      place().faultOf = null;
      await world.settle();
      await expectSame();
      expect(await count(a, 'Workout'), 3);
    });
  });

  group('which version counts', () {
    test('is the later one, also if a clock is years behind', () async {
      await make(a, 'plan');
      await sync(a);
      await sync(b);
      await rename(a, 'First');
      await sync(a);
      await sync(b);
      // B saw the first name. Its clock says it is long before that.
      b.skew = const Duration(days: -3000);
      await rename(b, 'Second');
      await sync(b);
      await sync(a);
      expect(await nameOn(a), 'Second');
      await expectSame();
    });

    test('is the one changed later, not the one sent later', () async {
      await make(a, 'plan');
      await sync(a);
      await sync(b);
      await rename(a, 'Monday');
      await syncOffline(a);
      await rename(b, 'Wednesday');
      await sync(b);
      await sync(a);
      await sync(b);
      expect(await nameOn(a), 'Wednesday');
      await expectSame();
    });

    test('is one clock ahead for a while, but nobody is stuck', () async {
      a.skew = const Duration(days: 3000);
      await make(a, 'plan');
      await sync(a);
      a.skew = Duration.zero;
      await sync(b);
      await rename(b, 'Now');
      await sync(b);
      await sync(a);
      expect(await nameOn(a), 'Now');
      await rename(a, 'After');
      await sync(a);
      await sync(b);
      expect(await nameOn(b), 'After');
    });

    test('is the same one with equal stamps', () async {
      await sync(a);
      await sync(b);
      final stamp = '${'1'.padLeft(9, '0')}-0000-${'c' * 16}';
      put({'folder/f': Part(stamp, '{"name":"One"}')});
      await sync(a);
      put({'folder/f': Part(stamp, '{"name":"Two"}')}, writer: 'd' * 16);
      await sync(b);
      await world.settle();
      await expectSame();
      expect((await a.phone.db.query('WorkoutFolder')).single['name'], 'Two');
    });

    test('and the one that lost stays in a file that is noted', () async {
      await make(a, 'plan');
      await sync(a);
      await sync(b);
      await rename(a, 'Lost');
      await syncOffline(a);
      await rename(b, 'Won');
      await sync(b);
      await sync(a);
      expect(await nameOn(a), 'Won');
      final kept = [
        for (final file in (await SyncStore.readFiles(a.phone.db)).values)
          if (file.holdsLost) file.name,
      ].single;
      expect(
        StateFile.decode(
          kept,
          place().files[kept]!,
        ).parts.values.map((part) => part.value),
        contains('{"name":"Lost"}'),
      );
      // B had what it wrote replaced by nobody.
      await sync(b);
      expect(
        (await SyncStore.readFiles(
          b.phone.db,
        )).values.where((file) => file.holdsLost),
        isEmpty,
      );
    });
  });

  group('while the app is used', () {
    test('nothing happens during a workout', () async {
      await make(b, 'finish');
      await sync(b);
      a.isRunning = true;
      expect((await sync(a)).outcome, SyncOutcome.workout);
      expect(
        place().calls.where((call) => call.contains(a.identity.writer!)),
        isEmpty,
      );
      expect(await count(a, 'Workout'), 0);
      a.isRunning = false;
      expect((await sync(a)).outcome, SyncOutcome.done);
    });

    test('a workout that starts at any step stops the run', () async {
      await make(b, 'finish', 2);
      await make(b, 'plan');
      await sync(b);
      await make(a, 'folder');
      final early = a.phone.bytes;
      final files = {...place().files};
      final identity = a.identity.writer;
      var steps = 0;
      a.onStep = ({required isInTransaction}) async => steps++;
      await sync(a);
      expect(steps, greaterThan(10));
      final all = steps;
      for (var at = 0; at < all; at++) {
        await a.phone.putBack(early);
        place().files
          ..clear()
          ..addAll(files);
        a
          ..identity.writer = identity
          ..isRunning = false
          ..restart();
        var step = 0;
        Map<String, List<String>>? before;
        a.onStep = ({required isInTransaction}) async {
          if (isInTransaction || step++ < at || a.isRunning) return;
          await a.phone.run(
            () => a.phone.db.insert('Workout', {
              'id': 'running',
              'name': 'x',
              'status': 1,
            }),
          );
          a.isRunning = true;
          before = await a.phone.content(withRunning: true);
        };
        final report = await sync(a);
        a.onStep = null;
        if (before == null) continue;
        expect(report.outcome, SyncOutcome.workout, reason: 'step $at');
        expectSameContent(
          await a.phone.content(withRunning: true),
          before!,
          reason: 'step $at',
        );
      }
    });

    test('what came waits while the tables may not change', () async {
      await make(b, 'plan');
      await sync(b);
      a.mayShow = false;
      expect((await sync(a)).outcome, SyncOutcome.waitsToShow);
      expect(await count(a, 'WorkoutTemplate'), 0);
      // And also what is changed meanwhile is sent.
      await make(a, 'folder');
      await sync(a);
      await sync(b);
      expect(await count(b, 'WorkoutFolder'), 1);
      a.mayShow = true;
      final report = await sync(a);
      expect((report.outcome, report.isChanged), (SyncOutcome.done, true));
      await expectSame();
    });

    test('what came is taken back if a page opens in the middle', () async {
      await make(b, 'plan');
      await sync(b);
      await sync(a);
      await rename(b, 'New');
      await sync(b);
      final before = await a.content;
      a.onStep = ({required isInTransaction}) async {
        // The last transaction is the one that shows.
        if (isInTransaction) a.mayShow = callsOf('read').isEmpty;
      };
      place().calls.clear();
      expect((await sync(a)).outcome, SyncOutcome.waitsToShow);
      expectSameContent(await a.content, before);
      a
        ..onStep = null
        ..mayShow = true;
      await sync(a);
      expect(await nameOn(a), 'New');
    });

    test('a change at any step is neither lost nor written over', () async {
      await make(a, 'plan');
      await sync(a);
      await sync(b);
      await rename(b, 'Elsewhere');
      await sync(b);
      await make(a, 'folder');
      final early = a.phone.bytes;
      final other = b.phone.bytes;
      final files = {...place().files};
      var steps = 0;
      a.onStep = ({required isInTransaction}) async => steps++;
      await sync(a);
      final all = steps;
      for (var at = 0; at < all; at++) {
        await a.phone.putBack(early);
        await b.phone.putBack(other);
        place().files
          ..clear()
          ..addAll(files);
        a.restart();
        b.restart();
        var step = 0;
        var isDone = false;
        a.onStep = ({required isInTransaction}) async {
          if (isInTransaction || step++ < at || isDone) return;
          isDone = true;
          await rename(a, 'Meanwhile');
        };
        await sync(a);
        a.onStep = null;
        if (isDone) {
          expect(await nameOn(a), 'Meanwhile', reason: 'step $at');
        }
        await world.settle(some: [a, b]);
        await expectSame([a, b]);
        if (isDone) expect(await nameOn(b), 'Meanwhile', reason: 'step $at');
      }
    });
  });

  group('the brake', () {
    setUp(() async {
      await make(a, 'finish', mostWorkoutsGone + 1);
      await sync(a);
      await sync(b);
      await sync(a);
    });

    Future<void> empty(SyncedPhone phone) async {
      for (final table in ['WorkoutSet', 'WorkoutExercise', 'Workout']) {
        await phone.phone.db.delete(table);
      }
    }

    test('asks on the phone, and sends the rest', () async {
      await empty(a);
      await make(a, 'folder');
      final report = await sync(a);
      expect(report.outcome, SyncOutcome.asks);
      expect(report.question!.side, BrakeSide.here);
      await sync(b);
      expect(await count(b, 'Workout'), 11);
      expect(await count(b, 'WorkoutFolder'), 1);
      await a.sync(asked: report.question, answer: BrakeAnswer.keep);
      expect(await count(a, 'Workout'), 11);
      await expectSame();
    });

    test('asks on every phone that would delete a lot', () async {
      await empty(a);
      await a.syncAnswering();
      final report = await sync(b);
      expect(report.question!.side, BrakeSide.elsewhere);
      expect(await count(b, 'Workout'), 11);
      final kept = await b.sync(
        asked: report.question,
        answer: BrakeAnswer.keep,
      );
      expect(kept.outcome, SyncOutcome.done);
      await sync(a);
      expect(await count(a, 'Workout'), 11);
      await expectSame();
    });

    // What a mistake in an upgrade or a repair would look like.
    for (final (name, isEmptied, sql) in [
      (
        'all exercises and sets',
        true,
        ['DELETE FROM WorkoutSet', 'DELETE FROM WorkoutExercise'],
      ),
      ('all sets', true, ['DELETE FROM WorkoutSet']),
      (
        'all that was done',
        true,
        [
          'UPDATE WorkoutSet SET actualReps = NULL, actualWeight = NULL, '
              'isCompleted = 0',
        ],
      ),
      ('all kilograms', true, ['UPDATE WorkoutSet SET actualWeight = 0']),
      (
        'one set of each workout',
        false,
        [
          'DELETE FROM WorkoutSet WHERE id IN '
              '(SELECT min(s.id) FROM WorkoutSet s JOIN WorkoutExercise e '
              'ON e.id = s.workoutExerciseId GROUP BY e.workoutId '
              'HAVING count(*) > 1)',
        ],
      ),
    ]) {
      Future<void> damage(SyncedPhone phone) async {
        for (final one in sql) {
          await phone.phone.db.rawUpdate(one);
        }
      }

      test(
        'sees workouts that lost $name: ${isEmptied ? 'asks' : 'goes on'}',
        () async {
          await damage(a);
          final report = await sync(a);
          if (!isEmptied) {
            expect(report.question, isNull);
            expect((await sync(b)).question, isNull);
            return expectSame([a, b]);
          }
          expect(report.question!.side, BrakeSide.here);
          expect(report.question!.workouts, greaterThan(mostWorkoutsGone));
          await make(a, 'folder');
          expect((await sync(a)).question!.isSameAs(report.question!), isTrue);
          expect((await sync(b)).question, isNull);
          expect(
            await count(b, 'WorkoutFolder'),
            1,
            reason: 'the rest goes on',
          );
        },
      );
      if (!isEmptied) continue;

      test('brings back $name here', () async {
        final before = await a.content;
        await damage(a);
        final question = (await sync(a)).question;
        final report = await a.sync(asked: question, answer: BrakeAnswer.keep);
        expect(report.outcome, SyncOutcome.done);
        expectSameContent(await a.content, before);
        expect((await sync(b)).isChanged, isFalse);
        expect((await sync(a)).isChanged, isFalse);
      });

      test(
        'deletes $name here, asks there, and brings it back there',
        () async {
          final before = await b.content;
          await damage(a);
          final damaged = await a.content;
          final question = (await sync(a)).question;
          await a.sync(asked: question, answer: BrakeAnswer.delete);
          expectSameContent(await a.content, damaged);

          final there = (await sync(b)).question!;
          expect(there.side, BrakeSide.elsewhere);
          expectSameContent(await b.content, before);
          await b.sync(asked: there, answer: BrakeAnswer.keep);
          expectSameContent(await b.content, before);
          expect((await sync(a)).question, isNull);
          expectSameContent(await a.content, before);
        },
      );

      test('deletes $name on both', () async {
        await damage(a);
        final damaged = await a.content;
        await a.sync(
          asked: (await sync(a)).question,
          answer: BrakeAnswer.delete,
        );
        await b.sync(
          asked: (await sync(b)).question,
          answer: BrakeAnswer.delete,
        );
        expectSameContent(await b.content, damaged);
        expect((await sync(b)).question, isNull);
      });
    }

    test('sees plans that lost all exercises', () async {
      await make(a, 'plan', 5);
      for (final (index, row) in (await a.phone.db.query(
        'WorkoutTemplate',
      )).indexed) {
        await a.phone.db.insert('WorkoutExercise', {
          'id': 'e$index',
          'workoutTemplateId': row['id'],
          'exerciseSlug': 'squat',
        });
      }
      await sync(a);
      await sync(b);
      final before = await b.content;
      await a.phone.db.delete(
        'WorkoutExercise',
        where: 'workoutTemplateId IS NOT NULL',
      );
      final question = (await sync(a)).question!;
      expect((question.plans, question.workouts), (5, 0));
      await a.sync(asked: question, answer: BrakeAnswer.keep);
      expectSameContent(await a.content, before);
    });

    test('never asks for ordinary corrections', () async {
      final entries = await a.phone.db.query(
        'WorkoutExercise',
        where: 'workoutId IS NOT NULL',
      );
      final one = entries.first;
      for (final phone in [a, b]) {
        await make(phone, 'correct', 30);
        expect((await sync(phone)).question, isNull);
      }
      expect((await sync(a)).question, isNull);
      await a.phone.db.delete(
        'WorkoutExercise',
        where: 'id = ?',
        whereArgs: [one['id']],
      );
      expect((await sync(a)).question, isNull);
      expect((await sync(b)).question, isNull);
      await sync(a);
      await expectSame([a, b]);
    });

    for (final isElsewhere in [false, true]) {
      final where = isElsewhere ? 'elsewhere' : 'here';
      test('brings back what was lost $where without a network', () async {
        await empty(a);
        final question = (await sync(a)).question;
        if (isElsewhere) {
          await a.sync(asked: question, answer: BrakeAnswer.delete);
        }
        final phone = isElsewhere ? b : a;
        final asked = isElsewhere ? (await sync(b)).question : question;
        place().faultOf = (_) => Fault.offline;
        await expectLater(
          phone.sync(asked: asked, answer: BrakeAnswer.keep),
          throwsA(isA<PlaceError>()),
        );
        expect(await count(phone, 'Workout'), 11);
        place().faultOf = null;
        expect((await sync(phone)).question, isNull);
        await sync(isElsewhere ? a : b);
        await expectSame();
        expect(await count(a, 'Workout'), 11);
      });
    }

    test('brings back an exercise saved without its lost sets', () async {
      final before = await a.content;
      await a.phone.db.delete('WorkoutSet');
      final question = (await sync(a)).question;
      a.mayShow = false;
      await a.sync(asked: question, answer: BrakeAnswer.keep);
      // The person opens one of them meanwhile. The app removes it then.
      final entry = (await a.phone.db.query(
        'WorkoutExercise',
        where: 'workoutId IS NOT NULL',
      )).first;
      await a.phone.run(
        () => WorkoutExerciseDao().changeSets(
          entry['workoutId']! as String,
          entry['id']! as String,
          (sets) => sets,
        ),
      );
      await sync(a);
      a.mayShow = true;
      await sync(a);
      expectSameContent(await a.content, before);
      await sync(b);
      await expectSame();
    });

    test('asks until it is answered, also if some came back', () async {
      final db = a.phone.db;
      final workouts = await db.query('Workout');
      final entries = await db.query('WorkoutExercise');
      final sets = await db.query('WorkoutSet');
      await db.delete('WorkoutSet');
      await db.delete('WorkoutExercise');
      await db.delete('Workout');
      expect((await sync(a)).question!.workouts, 11);

      // What is left is not much any more, but nobody has answered yet.
      final back = {for (final row in workouts.take(5)) row['id']};
      final backEntries = {
        for (final row in entries)
          if (back.contains(row['workoutId'])) row['id'],
      };
      for (final (table, column, ids, rows) in [
        ('Workout', 'id', back, workouts),
        ('WorkoutExercise', 'id', backEntries, entries),
        ('WorkoutSet', 'workoutExerciseId', backEntries, sets),
      ]) {
        for (final row in rows) {
          if (ids.contains(row[column])) await db.insert(table, row);
        }
      }
      expect((await sync(a)).question!.workouts, 6);
      a.restart();
      expect((await sync(a)).question!.workouts, 6);
      await sync(b);
      expect(await count(b, 'Workout'), 11);
    });

    group('counts small steps together', () {
      Future<void> deleteOne(SyncedPhone phone) async {
        final id = (await phone.phone.db.query('Workout')).first['id']!;
        await phone.phone.run(() => WorkoutDao().deleteWithUndo(id as String));
      }

      test('here', () async {
        await make(a, 'finish', 9);
        await sync(a);
        for (var i = 0; i < 10; i++) {
          await deleteOne(a);
          expect((await sync(a)).question, isNull, reason: '$i');
        }
        await deleteOne(a);
        final question = (await sync(a)).question!;
        expect((question.workouts, question.earlier), (1, 10));
        // Waiting is no answer.
        world.time = world.time.add(const Duration(days: 3));
        a.restart();
        expect((await sync(a)).question!.isSameAs(question), isTrue);
        await a.sync(asked: question, answer: BrakeAnswer.delete);
        // An answer counts for all before it.
        await deleteOne(a);
        expect((await sync(a)).question, isNull);
      });

      test('elsewhere', () async {
        await sync(b);
        for (var i = 0; i < 10; i++) {
          await deleteOne(a);
          await a.syncAnswering();
          expect((await sync(b)).question, isNull, reason: '$i');
        }
        await deleteOne(a);
        await a.syncAnswering();
        final question = (await sync(b)).question!;
        expect(question.side, BrakeSide.elsewhere);
        expect((question.workouts, question.earlier), (1, 10));
        await b.sync(asked: question, answer: BrakeAnswer.keep);
        expect(await count(b, 'Workout'), 1);
      });

      test('of sets of the same workouts', () async {
        // Each step takes less than half of what was left before it.
        for (final row in await a.phone.db.query('Workout')) {
          await a.phone.db.insert('WorkoutExercise', {
            'id': 'e${row['id']}',
            'workoutId': row['id'],
            'exerciseSlug': 'squat',
          });
          for (var i = 0; i < 60; i++) {
            await a.phone.db.insert('WorkoutSet', {
              'id': 's$i${row['id']}',
              'workoutExerciseId': 'e${row['id']}',
              'setIndex': i,
              'isCompleted': 1,
            });
          }
        }
        await sync(a);
        Future<SyncReport> cut(int at) async {
          await a.phone.db.delete('WorkoutSet', where: 'setIndex >= $at');
          return sync(a);
        }

        expect((await cut(40)).question, isNull);
        expect((await cut(25)).question!.workouts, 11);
      });

      test('for a day, whatever the clock does', () async {
        await make(a, 'finish', 14);
        await sync(a);
        a.skew = const Duration(days: 4000);
        for (var i = 0; i < 6; i++) {
          await deleteOne(a);
        }
        expect((await sync(a)).question, isNull);
        a.skew = Duration.zero;
        for (var i = 0; i < 5; i++) {
          await deleteOne(a);
        }
        final question = (await sync(a)).question!;
        expect((question.workouts, question.earlier), (5, 6));
        await a.sync(asked: question, answer: BrakeAnswer.delete);

        for (var i = 0; i < 6; i++) {
          await deleteOne(a);
        }
        expect((await sync(a)).question, isNull);
        world.time = world.time.add(const Duration(hours: 25));
        for (var i = 0; i < 6; i++) {
          await deleteOne(a);
        }
        expect((await sync(a)).question, isNull);
      });

      test('but not what came back', () async {
        for (var i = 0; i < 9; i++) {
          await a.edit('plan');
        }
        await sync(a);
        for (var i = 0; i < 12; i++) {
          final id = (await a.phone.db.query('Workout')).first['id']!;
          final undo = await a.phone.run(
            () => WorkoutDao().deleteWithUndo(id as String),
          );
          expect((await sync(a)).question, isNull);
          await a.phone.run(undo);
          expect((await sync(a)).question, isNull);
        }
      });
    });

    test('names what is gone once it was agreed to', () async {
      await empty(a);
      await a.syncAnswering();
      final question = (await sync(b)).question;
      final report = await b.sync(asked: question, answer: BrakeAnswer.delete);
      expect(await count(b, 'Workout'), 0);
      expect(report.gone.where((key) => key.endsWith('/life')), hasLength(11));
    });
  });

  test('the app hears of a change, also if the run fails after it', () async {
    await make(a, 'finish', 11);
    await sync(a);
    var heard = 0;
    a.onShown = () async => heard++;
    await a.phone.db.delete('WorkoutSet');
    final question = (await sync(a)).question;
    expect(heard, 0);
    place().faultOf = (_) => Fault.offline;
    await expectLater(
      a.sync(asked: question, answer: BrakeAnswer.keep),
      throwsA(isA<PlaceError>()),
    );
    expect(heard, 1);
    place().faultOf = null;
    expect((await sync(a)).isChanged, isFalse);
    expect(heard, 1);
  });

  test('a page that cannot read what was shown stops nothing', () async {
    await make(a, 'plan');
    await sync(a);
    b.onShown = () async => throw StateError('not read');
    final report = await sync(b);
    expect((report.outcome, report.isChanged), (SyncOutcome.done, true));
    await expectSame();
  });

  test('what cannot be shown leaves the tables and still saves', () async {
    await make(b, 'finish');
    await sync(b);
    await a.phone.db.execute(
      'CREATE TRIGGER stops BEFORE INSERT ON Workout '
      "BEGIN SELECT RAISE(ABORT, 'no'); END",
    );
    await make(a, 'folder');
    final before = await a.content;
    final report = await sync(a);
    expect(report.outcome, SyncOutcome.notShown);
    expectSameContent(await a.content, before);
    await sync(b);
    expect(await count(b, 'WorkoutFolder'), 1);
    await a.phone.db.execute('DROP TRIGGER stops');
    expect((await sync(a)).outcome, SyncOutcome.done);
    await expectSame();
  });

  test('a plan deleted on one phone and changed later comes back', () async {
    await make(a, 'plan');
    await sync(a);
    await sync(b);
    final id = (await a.phone.db.query('WorkoutTemplate')).single['id'];
    await a.phone.run(() => PlanDao().delete(id! as String));
    await sync(a);
    await rename(b, 'Still used');
    await sync(b);
    await sync(a);
    expect(await nameOn(a), 'Still used');
    await expectSame();
  });

  test('an app without a sync changes the data, and it is found', () async {
    await make(a, 'finish', 2);
    await make(a, 'plan');
    await sync(a);
    await sync(b);
    // The same database, used for a while by an app that knows no sync: only
    // the DAOs, and a new start in between.
    final book = await SyncStore.readBook(a.phone.db);
    await make(a, 'finish');
    final gone = (await a.phone.db.query('Workout')).first['id']! as String;
    await a.phone.run(() => WorkoutDao().deleteWithUndo(gone));
    await a.phone.putBack(a.phone.bytes);
    await rename(a, 'Old app');
    expect(await SyncStore.readBook(a.phone.db), book);
    a.restart();
    await sync(a);
    await sync(b);
    await expectSame();
    expect(await nameOn(b), 'Old app');
    expect(await count(b, 'Workout'), 2);
  });

  test('times stay as they are written, in any zone and season', () async {
    // The night of the change to summer time has no half past two, the one back
    // has it twice, and some have a zone.
    const times = [
      '2026-03-29T02:30:00.000',
      '2026-10-25T02:30:00.000',
      '2026-01-01T10:00:00.000Z',
      '2026-01-01T10:00:00.000+05:30',
    ];
    for (final (index, time) in times.indexed) {
      await a.phone.db.insert('Workout', {
        'id': 'w$index',
        'name': 'x',
        'status': 2,
        'startedAt': time,
        'completedAt': time,
      });
      await a.phone.db.insert('WeightEntry', {
        'id': '$index',
        'userDataId': 'user-a',
        'timestamp': time,
        'value': 80.0,
      });
    }
    await sync(a);
    // The clock of the other phone runs in another zone, at the same moment.
    b.skew = Duration.zero;
    world.time = world.time.toLocal();
    await sync(b);
    for (final (table, column) in [
      ('Workout', 'startedAt'),
      ('Workout', 'completedAt'),
      ('WeightEntry', 'timestamp'),
    ]) {
      expect([
        for (final row in await b.phone.db.query(table, orderBy: 'id'))
          row[column],
      ], times);
    }
    await expectSame();
  });

  test('one old slug of two exercises on two phones ends the same', () async {
    // An app without random slugs made both, after the phones were joined.
    await sync(a);
    await sync(b);
    for (final (phone, name) in [(a, 'Sled'), (b, 'Sled pull')]) {
      world.time = world.time.add(const Duration(minutes: 1));
      await phone.phone.db.insert('Exercise', {
        'slug': 'custom-sled',
        'name': name,
        'primaryMuscleGroup': 'Chest',
        'isCustom': 1,
      });
      await make(phone, 'finish', 1);
      await sync(phone);
    }
    await world.settle();
    await expectSame();
    expect(
      (await a.phone.db.query(
        'Exercise',
        where: "slug = 'custom-sled'",
      )).single['name'],
      'Sled pull',
    );
    expect(await count(a, 'Workout'), 2);
  });

  test('before it is set up there is no table', () async {
    final c = await world.phone('c', isSetUp: false);
    expect(await SyncStore.exists(c.phone.db), isFalse);
    expect(
      (await c.phone.everything).keys.toSet().intersection(
        SyncStore.tables.toSet(),
      ),
      isEmpty,
    );
    expect(place().calls, isEmpty);
    expect(
      syncedTables.toSet().intersection(SyncStore.tables.toSet()),
      isEmpty,
    );
  });
}
