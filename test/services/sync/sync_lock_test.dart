import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:logging/logging.dart';
import 'package:zenith/services/sync/book_lock.dart';
import 'package:zenith/services/sync/file_name.dart';
import 'package:zenith/services/sync/part.dart';
import 'package:zenith/services/sync/phone_book.dart';
import 'package:zenith/services/sync/state_file.dart';
import 'package:zenith/services/sync/sync_engine.dart';
import 'package:zenith/services/sync/sync_store.dart';
import 'package:zenith/services/sync/unlock.dart';

import 'faulty_place.dart';
import 'random_edits.dart';
import 'sync_phones.dart';
import 'sync_world.dart';

/// Phones that lock their files with a password.
void main() {
  final lab = PhoneLab();
  late SyncWorld world;
  late SyncedPhone a;
  late SyncedPhone b;
  const password = 'correct horse';

  Future<void> start({required bool isLocked}) async {
    world = SyncWorld(lab, 1);
    if (isLocked) await world.protect(password);
    a = await world.phone('a');
    b = await world.phone('b');
    await setUpProfile(a.phone);
  }

  setUp(() async {
    await lab.setUp();
    await start(isLocked: true);
  });
  tearDown(lab.tearDown);

  FaultyPlace place() => world.place;

  Future<SyncReport> sync(SyncedPhone phone) async {
    world.time = world.time.add(const Duration(minutes: 1));
    return phone.sync();
  }

  Future<BookLock> lockOf(SyncedPhone phone) async =>
      PhoneBook.lockIn(await phone.values)!;

  Future<void> setPassword(SyncedPhone phone, String password) async {
    world.time = world.time.add(const Duration(minutes: 1));
    await phone.engine.setLock(
      await (await lockOf(phone)).withPassword(
        world.crypt,
        book: SyncWorld.book,
        key: world.key,
        password: password,
        hardness: SyncWorld.hardness,
      ),
    );
  }

  Future<bool> opens(String name, String password) async {
    final lock = StateFile.readLock(name, place().files[name]!);
    final key = await lock.openWithPassword(
      world.crypt,
      SyncWorld.book,
      password,
    );
    return key != null;
  }

  String lastOf(String writer) => ([
    for (final name in place().files.keys)
      if (StateName.parse(name)!.writer == writer) name,
  ]..sort()).last;

  /// Words that must not leave the phone, or not be on it.
  const marked = 'Marked7';
  Future<void> mark(SyncedPhone phone) async {
    await phone.edit('folder');
    await phone.edit('plan');
    await phone.edit('finish');
    await phone.edit('exercise');
    final db = phone.phone.db;
    await db.update('WorkoutTemplate', {
      'name': '$marked plan',
      'notes': '$marked note',
      'coverImage': '$marked.jpg',
    });
    await db.update('Workout', {'name': '$marked day', 'notes': marked});
    await db.update('WorkoutFolder', {'name': marked});
    await db.update('UserData', {'name': marked});
    await db.update('Exercise', {'name': marked}, where: 'isCustom = 1');
    world.phoneName = '$marked phone';
  }

  /// All that reaches the place, as it is and unpacked where it can be.
  Iterable<String> sent() sync* {
    for (final MapEntry(key: name, value: bytes) in place().files.entries) {
      yield name;
      yield latin1.decode(bytes);
      final body = bytes.sublist(bytes.indexOf(10) + 66);
      for (final from in [0, 24]) {
        try {
          yield latin1.decode(gzip.decode(body.sublist(from)));
        } on FormatException {
          // Not packed, or locked.
        }
      }
    }
    yield* place().calls;
  }

  test('nothing that a person wrote can be read in the place', () async {
    final lines = <String>[];
    Logger.root.level = Level.ALL;
    final listening = Logger.root.onRecord.listen(
      (line) => lines.add('${line.message} ${line.error}'),
    );
    addTearDown(listening.cancel);
    for (final isLocked in [false, true]) {
      await start(isLocked: isLocked);
      await mark(a);
      await sync(a);
      await sync(b);
      await sync(a);
      expectSameContent(await b.content, await a.content);
      expect('${await b.content}', contains('$marked note'));
      // Without a password it is found, so the search can find it.
      expect(sent().any((text) => text.contains(marked)), !isLocked);
    }
    for (final secret in [password, base64Encode(world.key), marked]) {
      expect(lines.join('\n'), isNot(contains(secret)));
    }
  });

  test('the key and the password are not in the database', () async {
    await mark(a);
    await sync(a);
    await setPassword(a, 'battery staple');
    await sync(a);
    final file = latin1.decode(a.phone.bytes);
    // What is searched for can be found.
    expect(file, contains(SyncWorld.book));
    final hex = [
      for (final byte in world.key) byte.toRadixString(16).padLeft(2, '0'),
    ].join();
    for (final secret in [
      password,
      'battery staple',
      latin1.decode(world.key),
      base64Encode(world.key),
      hex,
      world.recovery.text,
      latin1.decode(world.recovery.key),
      base64Encode(world.recovery.key),
    ]) {
      expect(file.contains(secret), isFalse);
      expect(sent().any((text) => text.contains(secret)), isFalse);
    }
  });

  for (final isRecovery in [false, true]) {
    final what = isRecovery ? 'the recovery key' : 'the password';
    test('a new phone with one single file and $what has all', () async {
      await a.edit('finish');
      await a.edit('plan');
      await sync(a);
      await sync(b);
      await a.edit('folder');
      await sync(a);
      final one = lastOf((await a.values)[SyncValue.writer]!);
      place().files.removeWhere((name, _) => name != one);

      final found = await unlockBook(
        place(),
        book: SyncWorld.book,
        crypt: world.crypt,
        open: (lock) async => isRecovery
            ? lock.openWithRecovery(world.crypt, SyncWorld.book, world.recovery)
            : lock.openWithPassword(world.crypt, SyncWorld.book, password),
      );
      expect(found.key, world.key);
      final c = await world.phone('c', isSetUp: false);
      await SyncEngine.begin(c.around, book: SyncWorld.book, lock: found.lock);
      expect((await sync(c)).outcome, SyncOutcome.done);
      expectSameContent(await c.content, await a.content);
    });
  }

  test('a phone without the key says so, and sends and asks nothing', () async {
    await a.edit('finish');
    await sync(a);
    await b.edit('plan');
    b.hasKey = false;
    place().calls.clear();
    expect((await sync(b)).outcome, SyncOutcome.locked);
    expect(place().calls, isEmpty);
    // What was changed is noted with its time all the same.
    expect(await b.values, contains(SyncValue.unsent));
    b.hasKey = true;
    expect((await sync(b)).outcome, SyncOutcome.done);
    await sync(a);
    expectSameContent(await a.content, await b.content);
  });

  test('and one whose lock is damaged too', () async {
    await b.phone.db.update('SyncValue', {
      'value': '{"way":"none"}',
    }, where: "key = 'lock'");
    place().calls.clear();
    expect((await sync(b)).outcome, SyncOutcome.locked);
    expect(place().calls, isEmpty);
  });

  /// A file of a phone that nobody knows, open or locked.
  String slipIn(BookSeal? seal) {
    const writer = 'cccccccccccccccc';
    const stamp = '000000001-0000-$writer';
    final name = StateName.of(
      book: SyncWorld.book,
      stamp: stamp,
      random: world.newId(),
    ).text;
    place().files[name] = StateFile.encode(
      name,
      PhoneState(
        book: SyncWorld.book,
        writer: writer,
        phone: 'c',
        app: '1',
        saved: DateTime.utc(2026),
        parts: const {
          'folder/slipped/life': Part(stamp, 'true'),
          'folder/slipped': Part(stamp, '{"name":"Slipped in"}'),
        },
      ),
      seal: seal,
    );
    return name;
  }

  test(
    'an open file in a locked book is not taken, and none is sent',
    () async {
      await a.edit('finish');
      await sync(a);
      final name = slipIn(null);
      final report = await sync(b);
      expect((report.outcome, report.damaged), (SyncOutcome.done, 1));
      expect('${await b.content}', isNot(contains('Slipped in')));
      for (final MapEntry(:key, :value) in place().files.entries) {
        if (key == name) continue;
        expect(() => StateFile.readLock(key, value), returnsNormally);
      }
      // The same one is taken if it is locked, so it was not refused for more.
      place().files.remove(name);
      slipIn(world.seal);
      await sync(b);
      expect('${await b.content}', contains('Slipped in'));
    },
  );

  test('a locked file in an open book is not taken', () async {
    final seal = world.seal!;
    await start(isLocked: false);
    slipIn(seal);
    expect((await sync(b)).damaged, 1);
    expect('${await b.content}', isNot(contains('Slipped in')));
  });

  group('a new password', () {
    late String writer;
    setUp(() async {
      await a.edit('finish');
      await sync(a);
      await sync(b);
      await sync(a);
      writer = (await a.values)[SyncValue.writer]!;
    });

    test('is in the next file, and goes to the other phones', () async {
      final before = lastOf(writer);
      await setPassword(a, 'new');
      expect((await sync(a)).isChanged, isFalse);
      final name = lastOf(writer);
      expect(name, isNot(before));
      expect(await opens(name, 'new'), isTrue);
      expect(await opens(name, password), isFalse);
      expect(await opens(before, password), isTrue);

      // The other phone needs nothing to be typed.
      await sync(b);
      await b.edit('plan');
      await sync(b);
      final other = lastOf((await b.values)[SyncValue.writer]!);
      expect(await opens(other, 'new'), isTrue);
      expect((await lockOf(b)).toJson(), (await lockOf(a)).toJson());
      // Then all is quiet.
      await sync(a);
      place().calls.clear();
      await sync(a);
      await sync(b);
      expect(place().calls, ['list', 'list']);
    });

    for (final when in ['list', 'write']) {
      test('chosen during a run, after the $when, is not missed', () async {
        await a.edit('plan');
        place().calls.clear();
        a.onStep = ({required isInTransaction}) async {
          final last = place().calls.lastOrNull ?? '';
          if (isInTransaction || !last.startsWith(when)) return;
          a.onStep = null;
          await setPassword(a, 'new');
        };
        await sync(a);
        expect(a.onStep, isNull);
        await sync(a);
        expect(await opens(lastOf(writer), 'new'), isTrue);
      });
    }

    test('of two phones, the later counts, also with a wrong clock', () async {
      a.skew = const Duration(days: -400);
      await setPassword(b, 'first');
      await sync(b);
      await sync(a);
      // The clock of this phone is behind, but it has seen the first one.
      await setPassword(a, 'second');
      await sync(a);
      await sync(b);
      await b.edit('plan');
      await sync(b);
      final other = lastOf((await b.values)[SyncValue.writer]!);
      expect(await opens(other, 'second'), isTrue);

      // An old file that comes late takes nothing back.
      final old = await lockOf(b);
      final c = await world.phone('c');
      await c.edit('folder');
      await sync(c);
      await sync(b);
      expect((await lockOf(b)).toJson(), old.toJson());
    });
  });

  for (final isLocked in [true, false]) {
    final what = isLocked ? 'locked' : 'open';
    test('a phone that shuts its secrets waits, $what', () async {
      await start(isLocked: isLocked);
      await a.edit('finish');
      await sync(a);
      final writer = (await a.values)[SyncValue.writer];
      final files = {...place().files};
      await a.edit('plan');
      a.isShut = true;
      expect((await sync(a)).outcome, SyncOutcome.unfinished);
      // It is not taken for a copy of itself.
      expect((await a.values)[SyncValue.writer], writer);
      expect(place().files, files);
      a.isShut = false;
      expect((await sync(a)).outcome, SyncOutcome.done);
      expect((await a.values)[SyncValue.writer], writer);
    });
  }

  test('a phone that never gives out its secrets says so', () async {
    await a.edit('finish');
    await sync(a);
    a.isShut = true;
    Future<SyncOutcome> after(Duration time, {bool isByHand = false}) async {
      world.time = world.time.add(time);
      return (await a.sync(isByHand: isByHand)).outcome;
    }

    const hour = Duration(hours: 1);
    expect(await after(hour, isByHand: true), SyncOutcome.noSecrets);
    expect(await after(hour), SyncOutcome.unfinished);
    expect(await after(hour), SyncOutcome.unfinished);
    expect(await after(hour), SyncOutcome.unfinished, reason: 'not long yet');
    expect(await after(hour * 24), SyncOutcome.noSecrets);

    // Once they are there, all is counted anew.
    a.isShut = false;
    expect(await after(hour), SyncOutcome.done);
    a.isShut = true;
    expect(await after(hour), SyncOutcome.unfinished);
    expect(await after(hour * 48), SyncOutcome.unfinished, reason: 'only two');
    expect(await after(hour), SyncOutcome.noSecrets);
    // A clock that was ahead for a while does not hold it back for ever.
    a.isShut = false;
    await after(hour);
    a
      ..isShut = true
      ..skew = const Duration(days: 9000);
    expect(await after(hour), SyncOutcome.unfinished);
    a.skew = Duration.zero;
    expect(await after(hour), SyncOutcome.unfinished);
    expect(await after(hour * 25), SyncOutcome.noSecrets);
  });

  test('a copied phone without the key asks for the password', () async {
    await a.edit('finish');
    await sync(a);
    final copy = await a.copy('copy', withIdentity: false);
    expect((await sync(copy)).outcome, SyncOutcome.locked);
    copy.hasKey = true;
    expect((await sync(copy)).outcome, SyncOutcome.done);
  });
}
