import 'dart:math';
import 'dart:typed_data';

import 'package:zenith/services/secret_store.dart';
import 'package:zenith/services/sync/book_lock.dart';
import 'package:zenith/services/sync/brake.dart';
import 'package:zenith/services/sync/crypt.dart';
import 'package:zenith/services/sync/place.dart';
import 'package:zenith/services/sync/recovery_key.dart';
import 'package:zenith/services/sync/state_file.dart';
import 'package:zenith/services/sync/sync_engine.dart';
import 'package:zenith/services/sync/sync_setup.dart';
import 'package:zenith/services/sync/sync_store.dart';

import '../merge/merge_fixtures.dart';
import 'faulty_place.dart';
import 'random_edits.dart';
import 'sync_phones.dart';

/// The app is gone at this point.
class Killed implements Exception {}

class FakeIdentity implements SyncIdentity {
  String? writer;
  @override
  Future<String?> read() async => writer;
  @override
  Future<void> keep(String writer) async => this.writer = writer;
}

/// Several phones, one place, one clock that each phone can read wrongly.
class SyncWorld {
  SyncWorld(this.lab, int seed) : random = Random(seed) {
    place = FaultyPlace(Random(seed + 1));
  }

  final PhoneLab lab;
  final Random random;
  late final FaultyPlace place;
  final diary = Diary();
  var time = DateTime.utc(2026);
  var _count = 0;

  /// What the phones are called, before their own name.
  String phoneName = 'phone';
  static const book = 'bookbookbookbook';

  /// What all phones lock their files with, or null.
  BookSeal? seal;

  /// The key and the crypt behind [seal].
  late final Uint8List key;
  late final Crypt crypt;
  late final RecoveryKey recovery;

  /// As quick as the library allows.
  static const hardness = Hardness(memory: 8, rounds: 1);

  /// From now on phones are set up with a password.
  Future<void> protect(String password) async {
    crypt = Crypt();
    key = crypt.random(Crypt.keyBytes);
    recovery = RecoveryKey.random(crypt);
    final lock = await BookLock.make(
      crypt,
      book: book,
      key: key,
      password: password,
      recovery: recovery,
      now: time,
      hardness: hardness,
    );
    seal = BookSeal(crypt, key, lock);
  }

  PhoneState decode(String name, Uint8List bytes) =>
      StateFile.decode(name, bytes, seal: seal);

  String newId() => (_count++).toRadixString(36).padLeft(16, 'x');

  final phones = <SyncedPhone>[];

  Future<SyncedPhone> phone(
    String name, {
    Uint8List? bytes,
    bool isSetUp = true,
  }) async {
    final phone = SyncedPhone(this, await lab.phone(name, bytes: bytes));
    phones.add(phone);
    if (isSetUp && bytes == null) await phone.begin();
    return phone;
  }

  /// A phone that is not set up and has the rows of [data].
  Future<SyncedPhone> phoneWith(String name, Data data) async {
    final phone = await this.phone(name, isSetUp: false);
    await phone.phone.add(data.rows);
    return phone;
  }

  /// All phones sync until nothing is new.
  Future<void> settle({
    Iterable<SyncedPhone>? some,
    BrakeAnswer answer = BrakeAnswer.delete,
  }) async {
    for (var i = 0; i < 4; i++) {
      for (final phone in some ?? phones) {
        time = time.add(const Duration(seconds: 1));
        await phone.syncAnswering(answer);
      }
    }
  }
}

class SyncedPhone {
  SyncedPhone(this.world, this.phone);

  final SyncWorld world;
  final TestPhone phone;
  var identity = FakeIdentity();
  Duration skew = Duration.zero;
  bool mayShow = true;
  String app = '1.0.0';
  bool isRunning = false;

  /// Whether the key is on this phone, if there is a password.
  bool hasKey = true;

  /// Whether the phone gives out no secrets now.
  bool isShut = false;

  /// Called when the tables were changed.
  Future<void> Function()? onShown;

  /// Called at every step of a run.
  Future<void> Function({required bool isInTransaction})? onStep;

  DateTime get now => world.time.add(skew);
  late final edits = RandomEdits(world.random, world.diary, () => now);

  SyncSurroundings get around => SyncSurroundings(
    database: () async => phone.db,
    identity: _Identity(this),
    seal: (book, lock) async {
      if (isShut) throw const SecretsUnavailable();
      return hasKey ? world.seal?.withLock(lock) : null;
    },
    now: () => now,
    newId: world.newId,
    phone: '${world.phoneName} ${phone.name}',
    app: app,
    isWorkoutRunning: () => isRunning,
    mayShow: () => mayShow,
    onShown: () async => await onShown?.call(),
    onStep: ({required isInTransaction}) async =>
        onStep?.call(isInTransaction: isInTransaction),
  );
  late SyncEngine engine = SyncEngine(world.place, around);

  /// The app starts again, with what is in the database.
  void restart() => engine = SyncEngine(world.place, around);

  /// The first phone of a place.
  Future<void> begin() =>
      SyncEngine.begin(around, book: SyncWorld.book, lock: world.seal?.lock);

  SyncSetup get setup => SyncSetup(world.place, around);

  Future<JoinOffer> get offer => setup.offer(SyncWorld.book, seal: world.seal);

  /// Joins the place, with the same [answer] to every question.
  Future<JoinResult> join([BrakeAnswer? answer]) async {
    var result = await setup.join(await offer);
    for (var i = 0; i < 3 && answer != null; i++) {
      if (result.question == null) break;
      result = await setup.join(
        result.offer!,
        asked: result.question,
        answer: answer,
      );
    }
    return result;
  }

  Future<String> edit([String? kind]) async {
    final done = await edits.change(phone, kind);
    await lookIfRunning();
    return done;
  }

  Future<void> lookIfRunning() async {
    final rows = await phone.db.query('Workout', where: 'status = 1');
    isRunning = rows.isNotEmpty;
  }

  Future<SyncReport> sync({
    BrakeQuestion? asked,
    BrakeAnswer? answer,
    bool isByHand = false,
  }) => engine.run(asked: asked, answer: answer, isByHand: isByHand);

  /// Says yes to every question, as the deletions of a test are meant.
  Future<SyncReport> syncAnswering([
    BrakeAnswer answer = BrakeAnswer.delete,
  ]) async {
    var report = await sync();
    for (var i = 0; i < 3 && report.question != null; i++) {
      report = await sync(asked: report.question, answer: answer);
    }
    return report;
  }

  /// Another phone with a copy of this one, as a system backup makes it.
  Future<SyncedPhone> copy(String name, {required bool withIdentity}) async {
    final other = await world.phone(name, bytes: phone.bytes);
    if (withIdentity) other.identity.writer = identity.writer;
    other.hasKey = withIdentity && hasKey;
    other
      ..isRunning = isRunning
      ..skew = skew;
    return other;
  }

  Future<Map<SyncValue, String>> get values => SyncStore.readValues(phone.db);
  Future<Map<String, List<String>>> get content => phone.content();
}

class _Identity implements SyncIdentity {
  _Identity(this._phone);
  final SyncedPhone _phone;
  @override
  Future<String?> read() {
    if (_phone.isShut) throw const SecretsUnavailable();
    return _phone.identity.read();
  }

  @override
  Future<void> keep(String writer) => _phone.identity.keep(writer);
}

/// Whether an error is one that a run may end with.
bool isExpected(Object error) => error is PlaceError || error is Killed;
