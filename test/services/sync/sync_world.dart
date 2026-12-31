import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:zenith/data/exercise_pictures.dart';
import 'package:zenith/services/secret_store.dart';
import 'package:zenith/services/sync/book_lock.dart';
import 'package:zenith/services/sync/brake.dart';
import 'package:zenith/services/sync/crypt.dart';
import 'package:zenith/services/sync/place.dart';
import 'package:zenith/services/sync/recovery_key.dart';
import 'package:zenith/services/sync/state_file.dart';
import 'package:zenith/services/sync/sync_engine.dart';
import 'package:zenith/services/sync/sync_secrets.dart';
import 'package:zenith/services/sync/sync_setup.dart';
import 'package:zenith/services/sync/sync_store.dart';
import 'package:zenith/services/sync/sync_switch.dart';
import 'package:zenith/services/sync/thinning.dart';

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

  /// How long files stay in the place.
  Keeping keeping = const Keeping();

  /// Every picture that somebody ever took, by its name.
  final pictures = <String, List<int>>{};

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

  late final Directory documents = Directory(
    '${world.lab.folder.path}/'
    'files${_folders++}',
  )..createSync();
  static var _folders = 0;
  Directory get pictures => Directory('${documents.path}/exercise_pictures');

  /// The pictures of this phone by name.
  Map<String, List<int>> get picturesNow => {
    if (pictures.existsSync())
      for (final file in pictures.listSync().whereType<File>())
        file.uri.pathSegments.last: file.readAsBytesSync(),
  };

  /// Gives a plan, a workout or an own exercise a new picture, chosen by chance.
  Future<void> takePicture() async {
    final (table, id, column, where) = switch (world.random.nextInt(3)) {
      0 => ('Exercise', 'slug', 'image', 'isCustom = 1'),
      1 => ('WorkoutTemplate', 'id', 'coverImage', '1 = 1'),
      _ => ('Workout', 'id', 'coverImage', 'status = 2'),
    };
    final rows = await phone.db.query(table, where: where, orderBy: id);
    if (rows.isEmpty) return;
    final name = 'cover_${edits.id()}.jpg';
    final row = rows[world.random.nextInt(rows.length)];
    keep(name, [for (var i = 0; i < 40; i++) world.random.nextInt(256)]);
    await phone.db.update(
      table,
      {column: name},
      where: '$id = ?',
      whereArgs: [row[id]],
    );
  }

  void keep(String name, List<int> content) {
    world.pictures[name] = content;
    File('${pictures.path}/$name')
      ..createSync(recursive: true)
      ..writeAsBytesSync(content);
  }

  /// The names of all pictures that rows of this phone show.
  Future<Set<String>> get shownPictures async => {
    for (final (table, column, where) in const [
      ('Exercise', 'image', 'isCustom = 1'),
      ('WorkoutTemplate', 'coverImage', '1 = 1'),
      ('Workout', 'coverImage', 'status = 2'),
    ])
      for (final row in await phone.db.query(table, where: where))
        if (row[column] case final String name when name.isNotEmpty) name,
  };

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
    pictures: () async => ExercisePictures(documents: documents.path),
    onShown: () async => await onShown?.call(),
    onStep: ({required isInTransaction}) async =>
        onStep?.call(isInTransaction: isInTransaction),
  );
  late SyncEngine engine = _newEngine();
  SyncEngine _newEngine() =>
      SyncEngine(world.place, around, keeping: world.keeping);

  /// The app starts again, with what is in the database.
  void restart() => engine = _newEngine();

  /// The first phone of a place.
  Future<void> begin() =>
      SyncEngine.begin(around, book: SyncWorld.book, lock: world.seal?.lock);

  SyncSwitch get _switch => SyncSwitch(
    around,
    SyncSecrets(_Secrets(this)),
    goBackTo: (_) => throw UnimplementedError(),
  );

  Future<void> turnOff() => _switch.turnOff(engine);

  /// Forgets what the sync knows, after [turnOff].
  Future<void> forget() => _switch.forget();

  /// As the page does it: from where it was turned off, if that is known.
  Future<void> goOn() async {
    hasKey = true;
    await setup.goOn(SyncWorld.book, seal: world.seal);
    restart();
  }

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
    picturesNow.forEach(other.keep);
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

/// The only secret of these phones is their id.
class _Secrets implements SecretStore {
  _Secrets(this._phone);
  final SyncedPhone _phone;
  @override
  Future<String?> read(String name) async => null;
  @override
  Future<void> write(String name, String? value) => throw UnimplementedError();
  @override
  Future<void> clear() async => _phone.identity.writer = null;
}

/// Whether an error is one that a run may end with.
bool isExpected(Object error) => error is PlaceError || error is Killed;
