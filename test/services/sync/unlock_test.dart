import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/services/sync/book_lock.dart';
import 'package:zenith/services/sync/crypt.dart';
import 'package:zenith/services/sync/file_name.dart';
import 'package:zenith/services/sync/part.dart';
import 'package:zenith/services/sync/place.dart';
import 'package:zenith/services/sync/recovery_key.dart';
import 'package:zenith/services/sync/state_file.dart';
import 'package:zenith/services/sync/unlock.dart';

import 'faulty_place.dart';
import 'sync_world.dart';

void main() {
  late Crypt crypt;
  late Uint8List key;
  late RecoveryKey recovery;
  late BookLock lock;
  late FaultyPlace place;
  var opened = 0;
  const book = SyncWorld.book;
  const writers = ['aaaaaaaaaaaaaaaa', 'bbbbbbbbbbbbbbbb'];

  setUpAll(() async {
    crypt = await Crypt.load();
    key = crypt.random(Crypt.keyBytes);
    recovery = RecoveryKey.random(crypt);
    lock = await BookLock.make(
      crypt,
      book: book,
      key: key,
      password: 'right',
      recovery: recovery,
      now: DateTime.utc(2026),
      hardness: SyncWorld.hardness,
    );
  });
  setUp(() {
    place = FaultyPlace(Random(1));
    opened = 0;
  });

  Future<BookLock> relocked(String password) => lock.withPassword(
    crypt,
    book: book,
    key: key,
    password: password,
    hardness: SyncWorld.hardness,
  );

  /// Puts the file of a [writer] into the place.
  String put(int time, {int writer = 0, BookLock? by, String of = book}) {
    final stamp = '${'$time'.padLeft(9, '0')}-0000-${writers[writer]}';
    final name = StateName.of(
      book: of,
      stamp: stamp,
      random: '$time'.padLeft(16, 'x'),
    ).text;
    place.files[name] = StateFile.encode(
      name,
      PhoneState(
        book: of,
        writer: writers[writer],
        phone: 'phone',
        app: '1',
        saved: DateTime.utc(2026),
        parts: {'plan/a/life': Part(stamp, 'true')},
      ),
      seal: BookSeal(crypt, key, by ?? lock),
    );
    return name;
  }

  Future<({Uint8List? key, BookLock? lock, UnlockProblem? problem})> unlock(
    String password,
  ) => unlockBook(
    place,
    book: book,
    crypt: crypt,
    open: (lock) {
      opened++;
      return lock.openWithPassword(crypt, book, password);
    },
  );

  Future<void> expectOpens(String password) async {
    final found = await unlock(password);
    expect(found.key, key);
    expect(found.problem, isNull);
  }

  test('one single file is enough, with either secret', () async {
    put(5);
    await expectOpens('right');
    final found = await unlockBook(
      place,
      book: book,
      crypt: crypt,
      open: (lock) async => lock.openWithRecovery(crypt, book, recovery),
    );
    expect(found.key, key);
    expect(found.lock!.toJson(), lock.toJson());
  });

  test('a wrong password is not a damaged file', () async {
    expect((await unlock('right')).problem, UnlockProblem.nothing);
    put(3, of: 'otherotherothero');
    expect((await unlock('right')).problem, UnlockProblem.nothing);
    final name = put(5);
    expect((await unlock('wrong')).problem, UnlockProblem.wrong);
    place.files[name] = place.files[name]!.sublist(0, 600);
    expect((await unlock('right')).problem, UnlockProblem.damaged);
    // Another one is whole, and the password is known to be wrong again.
    put(4);
    expect((await unlock('wrong')).problem, UnlockProblem.wrong);
    await expectOpens('right');
  });

  test('any whole file is found behind damaged and lost ones', () async {
    final names = [for (var i = 1; i < 30; i++) put(i, writer: i % 2)];
    for (final name in names.skip(1)) {
      place.files[name] = place.files[name]!.sublist(0, 600);
    }
    await expectOpens('right');
    // Listed, but gone.
    place.faultOf = (kind) => kind == 'list' ? Fault.oldList : null;
    place.files.remove(names[7]);
    await expectOpens('right');
  });

  test('a file that was changed with care does not give its lock', () async {
    final name = put(9);
    final bytes = place.files[name]!..last ^= 1;
    final headEnd = bytes.indexOf(10);
    final sum = sha256.convert([
      ...utf8.encode(name),
      ...[10],
      ...bytes.sublist(0, headEnd + 1),
      ...bytes.sublist(headEnd + 66),
    ]);
    bytes.setAll(headEnd + 1, utf8.encode('$sum'));
    expect((await unlock('right')).problem, UnlockProblem.damaged);
    // The same lock in a whole file.
    put(8);
    await expectOpens('right');
  });

  test('after a new password both open while old files are there', () async {
    put(5, writer: 1);
    put(6);
    put(7, by: await relocked('new'));
    final found = await unlock('new');
    expect(found.key, key);
    expect(place.calls, hasLength(2));
    // The other phone has not heard of it yet.
    await expectOpens('right');
    expect((await unlock('none')).problem, UnlockProblem.wrong);
  });

  test('the same lock is tried once, and never very many', () async {
    for (var i = 0; i < 30; i++) {
      put(i, writer: i % 2);
    }
    expect((await unlock('wrong')).problem, UnlockProblem.wrong);
    expect(opened, 1);
    expect(place.calls.length, lessThan(10));

    place.files.clear();
    for (var i = 0; i < 30; i++) {
      put(i, by: await relocked('$i'));
    }
    opened = 0;
    expect((await unlock('wrong')).problem, UnlockProblem.wrong);
    expect(opened, lessThan(10));
    // A place full of rubbish ends too.
    for (var i = 100; i < 400; i++) {
      place.files[put(i)] = Uint8List(5);
    }
    place.calls.clear();
    await unlock('right');
    expect(place.calls.length, lessThan(110));
  });

  test('says that the app is too old, or the phone too full', () async {
    final name = put(5);
    final text = latin1.decode(place.files[name]!);
    final head = text.split('\n').first.replaceFirst('"needs":1', '"needs":2');
    final sum = sha256.convert([
      ...utf8.encode('$name\n$head\n'),
      ...[1, 2],
    ]);
    place.files[name] = Uint8List.fromList([
      ...utf8.encode('$head\n$sum\n'),
      ...[1, 2],
    ]);
    expect((await unlock('right')).problem, UnlockProblem.tooNew);
    put(6);
    final found = await unlockBook(
      place,
      book: book,
      crypt: crypt,
      open: (_) => throw const CryptFailed(),
    );
    expect(found.problem, UnlockProblem.memory);
  });

  test('no network is no answer', () async {
    put(5);
    for (final kind in ['list', 'read']) {
      place.faultOf = (called) => called == kind ? Fault.offline : null;
      await expectLater(unlock('right'), throwsA(isA<PlaceError>()));
    }
  });
}
