import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/services/sync/file_name.dart';
import 'package:zenith/services/sync/state_file.dart';
import 'package:zenith/services/sync/sync_engine.dart';
import 'package:zenith/services/sync/sync_store.dart';
import 'package:zenith/services/sync/thinning.dart';

import 'faulty_place.dart';
import 'random_edits.dart';
import 'sync_phones.dart';
import 'sync_world.dart';

/// What stays of the past.
void main() {
  group('the rule', () {
    const keeping = Keeping();

    /// Sends files for [days], thinning after each as the engine does.
    List<SyncFile> live(
      int days, {
      required int Function(int day) perDay,
      bool Function(int count)? holdsLost,
      void Function(List<SyncFile> kept, int today)? look,
    }) {
      final kept = <SyncFile>[];
      var count = 0;
      for (var day = 1; day <= days; day++) {
        for (var i = 0; i < perDay(day); i++) {
          final name = 'f${'${count++}'.padLeft(9, '0')}';
          kept.add(
            SyncFile(
              name,
              FileState.mine,
              size: 1,
              day: day,
              holdsLost: holdsLost?.call(count) ?? false,
            ),
          );
          final spare = keeping.spare(kept, today: day, verified: name);
          for (final file in spare.take(10)) {
            kept.remove(file);
          }
          expect(kept.last.name, name);
        }
        look?.call(kept, day);
      }
      return kept;
    }

    test('a week stays whole, a month by day, two years by month', () {
      final kept = live(
        1000,
        perDay: (day) => 1 + day % 3,
        look: (kept, today) {
          int of(int day) => kept.where((file) => file.day == day).length;
          for (var day = max(1, today - 6); day <= today; day++) {
            expect(of(day), 1 + day % 3, reason: 'day $day on $today');
          }
          for (var day = max(1, today - 29); day < today - 6; day++) {
            expect(of(day), greaterThan(0), reason: 'day $day on $today');
          }
        },
      );
      // 14 of a week, 23 of a month, and one or two for each month before.
      expect(kept.length, inInclusiveRange(55, 65));
      final months = {for (final file in kept) file.day ~/ Keeping.month};
      expect(months, containsAll([for (var m = 10; m <= 33; m++) m]));
      expect(kept.first.day, greaterThan(1000 - 24 * 30 - 31));
    });

    test('the last ten stay, however old they are', () {
      final files = [
        for (var i = 10; i < 40; i++)
          SyncFile('f$i', FileState.mine, size: 1, day: 1),
      ];
      final spare = keeping.spare(files, today: 5000, verified: 'f39');
      expect(
        [for (final file in spare) file.name],
        [for (var i = 10; i < 30; i++) 'f$i'],
      );
    });

    test('the newest whole one stays, wherever it is in the list', () {
      final files = [
        for (var i = 10; i < 40; i++)
          SyncFile('f$i', FileState.mine, size: 1, day: 1),
      ];
      const none = Keeping(all: 0, daily: 0, monthly: 0, last: 0);
      final spare = none.spare(files, today: 5000, verified: 'f12');
      expect(spare, hasLength(29));
      expect(spare.map((file) => file.name), isNot(contains('f12')));
    });

    test('one that holds a version that lost stays for two years', () {
      final kept = live(
        1000,
        perDay: (_) => 4,
        holdsLost: (count) => count % 50 == 1,
      );
      final lost = {
        for (final file in kept)
          if (file.holdsLost) file.day,
      };
      expect(lost.length, greaterThan(50));
      expect(lost.reduce(min), inInclusiveRange(280, 300));
    });
  });

  group('in a place', () {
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
    Iterable<String> filesOf(SyncedPhone phone) => place().files.keys.where(
      (name) => StateName.parse(name)?.writer == phone.identity.writer,
    );

    /// Something new, and a run.
    Future<SyncReport> use(SyncedPhone phone, Duration later) async {
      world.time = world.time.add(later);
      await phone.edit('weight');
      return phone.sync();
    }

    const hour = Duration(hours: 1);
    const day = Duration(days: 1);

    test('a phone that was away for a year is joined again', () async {
      await world.settle();
      await b.edit('finish');
      final own = await b.content;
      for (var i = 0; i < 60; i++) {
        await use(a, day);
      }
      await a.edit('deletePlan');
      final count = filesOf(a).length;
      expect(count, lessThan(45));
      world.time = world.time.add(const Duration(days: 365));
      expect((await b.sync()).outcome, SyncOutcome.done);
      await world.settle();
      final content = await a.content;
      expectSameContent(await b.content, content);
      expect(content['workouts'], containsAll(own['workouts']!));
      // And one that joins only now.
      final c = await world.phone('c', isSetUp: false);
      await c.join();
      expectSameContent(await c.content, content);
    });

    test('a clock of the year 2900 deletes nothing', () async {
      for (var i = 0; i < 25; i++) {
        await use(a, hour);
      }
      final before = filesOf(a).toSet();
      a.skew = const Duration(days: 365 * 874);
      expect(a.now.year, 2899);
      for (var i = 0; i < 5; i++) {
        await use(a, hour);
      }
      a.skew = Duration.zero;
      for (var i = 0; i < 5; i++) {
        await use(a, hour);
      }
      expect(place().files.keys, containsAll(before));
    });

    test('the files of other phones are never deleted', () async {
      await world.settle();
      world.keeping = const Keeping(all: 0, daily: 0, monthly: 0, last: 1);
      a.restart();
      for (var i = 0; i < 5; i++) {
        await use(b, day);
      }
      final files = filesOf(b).toSet();
      expect(files.length, greaterThan(4));
      for (var i = 0; i < 5; i++) {
        await use(a, day);
      }
      expect(filesOf(a), hasLength(1));
      expect(filesOf(b), files);
    });

    test('nor are those of this phone under an earlier id', () async {
      world.keeping = const Keeping(all: 0, daily: 0, monthly: 0, last: 1);
      a.restart();
      await use(a, day);
      final old = filesOf(a).toSet();
      a.identity.writer = 'z' * 16;
      for (var i = 0; i < 4; i++) {
        await use(a, day);
      }
      expect(a.identity.writer, isNot('z' * 16));
      expect(filesOf(a), hasLength(1));
      expect(place().files.keys, containsAll(old));
    });

    test('only after the newest file was read back in this run', () async {
      for (var i = 0; i < 12; i++) {
        await use(a, day);
      }
      world.keeping = const Keeping(all: 0, daily: 0, monthly: 0, last: 1);
      a.restart();
      place().calls.clear();
      // Nothing new, so nothing was sent.
      await a.sync();
      expect(place().calls, ['list']);
      // Said to be stored, and is not.
      place().faultOf = (kind) =>
          kind == 'write' ? Fault.halfFileSaidWhole : null;
      await expectLater(use(a, day), throwsException);
      place().faultOf = null;
      expect(place().calls.where((call) => call.startsWith('del')), isEmpty);
      // Not all at once.
      await use(a, day);
      final deleted = place().calls.where((call) => call.startsWith('del'));
      expect(deleted.length, inInclusiveRange(10, 11));
      final last = (await a.values)[SyncValue.verified]!;
      expect(place().files, contains(last));
      await use(a, day);
      expect(filesOf(a), hasLength(1));
      // Later than it, nothing was taken away.
      final calls = place().calls;
      final read = calls.lastIndexWhere((call) => call.startsWith('read'));
      final del = calls.lastIndexWhere((call) => call.startsWith('delete'));
      expect(read, lessThan(del));
    });

    test('a place that does not delete stops nothing', () async {
      world.keeping = const Keeping(all: 0, daily: 0, monthly: 0, last: 1);
      a.restart();
      place().faultOf = (kind) => kind == 'delete' ? Fault.refused : null;
      for (var i = 0; i < 4; i++) {
        expect((await use(a, day)).outcome, SyncOutcome.done);
      }
      expect(filesOf(a), hasLength(4));
      place().faultOf = null;
      await use(a, day);
      expect(filesOf(a), hasLength(1));
    });

    test('a version that lost can still be found after a year', () async {
      await a.edit('plan');
      await world.settle();
      await a.phone.db.update('WorkoutTemplate', {'name': 'Mine'});
      world.time = world.time.add(hour);
      await a.sync();
      // Phone b has not seen it and is later.
      world.time = world.time.add(hour);
      await b.phone.db.update('WorkoutTemplate', {'name': 'Theirs'});
      final lost = (await a.values)[SyncValue.verified]!;
      await b.sync();
      await a.sync();
      expect(
        (await a.phone.db.query('WorkoutTemplate')).single['name'],
        'Theirs',
      );
      for (var i = 0; i < 40; i++) {
        // Several a day, so that the others of that day can go.
        await use(a, const Duration(hours: 25));
        await use(a, hour);
        await use(a, hour);
      }
      expect(filesOf(a).length, lessThan(100));
      final state = StateFile.decode(lost, place().files[lost]!);
      expect(
        state.parts.values.map((part) => part.value),
        contains('{"name":"Mine"}'),
      );
    });

    test('what is long gone is forgotten, so the list stays short', () async {
      world.keeping = const Keeping(all: 0, daily: 0, monthly: 0, last: 1);
      a.restart();
      for (var i = 0; i < 70; i++) {
        await use(a, day);
      }
      final files = await SyncStore.readFiles(a.phone.db);
      expect(files.length, inInclusiveRange(60, 64));
      expect((await a.sync()).outcome, SyncOutcome.done);
      final writer = a.identity.writer;
      await use(a, day);
      expect(a.identity.writer, writer);
    });
  });
}
