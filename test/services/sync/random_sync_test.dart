import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show mapEquals;
import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/services/merge/merge_rows.dart';
import 'package:zenith/services/sync/brake.dart';
import 'package:zenith/services/sync/envelope.dart';
import 'package:zenith/services/sync/file_name.dart';
import 'package:zenith/services/sync/part.dart';
import 'package:zenith/services/sync/part_key.dart';
import 'package:zenith/services/sync/phone_book.dart';
import 'package:zenith/services/sync/phone_parts.dart';
import 'package:zenith/services/sync/stamp.dart';
import 'package:zenith/services/sync/sync_engine.dart';
import 'package:zenith/services/sync/sync_setup.dart';
import 'package:zenith/services/sync/sync_store.dart';
import 'package:zenith/services/sync/thinning.dart';

import '../merge/merge_fixtures.dart';
import '../merge/random_data.dart';
import 'faulty_place.dart';
import 'random_edits.dart';
import 'sync_phones.dart';
import 'sync_world.dart';

/// How many runs, and which is the first. By hand:
/// flutter test --dart-define=SEEDS=2000 --dart-define=SEED=0 `<this file>`
const _seeds = int.fromEnvironment('SEEDS', defaultValue: 60);
const _first = int.fromEnvironment('SEED');

/// Lets every story begin with two phones that both have data, not only some.
const _allJoin = bool.fromEnvironment('JOIN');

final _counts = <String, int>{};
void _count(String what, [int more = 1]) =>
    _counts[what] = (_counts[what] ?? 0) + more;

/// One random story of two to six phones.
class _Story {
  _Story(PhoneLab lab, this.seed) : world = SyncWorld(lab, seed);

  final int seed;
  final SyncWorld world;
  final log = <String>[];

  /// The phones that may have something in their book that is not shown.
  final waiting = <SyncedPhone, bool>{};

  /// Copies of the database from earlier.
  final _backups = <SyncedPhone, Uint8List>{};

  /// In some stories a mistake empties most workouts of a phone, and the person
  /// says each time that nothing of it was meant.
  late final bool _hasMistakes = _chance(.12);

  /// Workouts that are in no phone and no whole file any more.
  final _destroyed = <String>{};

  BrakeAnswer get _answer =>
      _hasMistakes ? BrakeAnswer.keep : BrakeAnswer.delete;

  bool _chance(double share) => world.random.nextDouble() < share;
  T _one<T>(List<T> from) => from[world.random.nextInt(from.length)];

  /// Every third story has a password. The others go on as before.
  bool get _isLocked => seed % 3 == 0;

  Future<void> tell() async {
    final random = world.random;
    if (_isLocked) await world.protect('correct horse');
    // In every other story nothing stays but the last file of each phone.
    if (seed.isOdd) {
      world.keeping = const Keeping(all: 0, daily: 0, last: 1);
    }
    if (_allJoin || seed % 4 == 1) {
      await _joinTwoPasts();
    } else {
      for (var i = 0; i < 2 + random.nextInt(4); i++) {
        final phone = await world.phone('p$i');
        if (i == 0) await setUpProfile(phone.phone);
      }
    }
    if (_hasMistakes) {
      for (var i = 0; i < 16; i++) {
        await world.phones.first.edit('finish');
      }
      await world.settle();
    }
    world.place
      ..saysSizes = _chance(.85)
      ..listsTwice = _chance(.15);
    await _joinWaiting();
    world.place.faultOf = _fault;
    for (var i = 0; i < 30 + random.nextInt(70); i++) {
      world.time = world.time.add(
        Duration(milliseconds: _one([1, 10, 1000, 100000])),
      );
      await _step(_one(world.phones), random.nextDouble());
    }
    await _end();
  }

  bool _hasJoined = false;

  /// Phones that are not set up yet.
  final _toJoin = <SyncedPhone>[];

  /// Two histories that share some of their past, as after a restored backup,
  /// with all that earlier versions left behind.
  Future<void> _joinTwoPasts() async {
    final pair = RandomPair(seed);
    final a = await _phoneWithPast('p0', pair.phone, pair.phonePictures);
    world.phones.add(a);
    await a.begin();
    await a.sync();
    for (final row in await a.phone.db.query('Workout', where: 'status = 2')) {
      await a.edits.noteFinished(a.phone, row['id']! as String);
    }
    _toJoin.add(await _phoneWithPast('p1', pair.backup, pair.pictures));
  }

  Future<SyncedPhone> _phoneWithPast(
    String name,
    Data data,
    Map<String, List<int>> pictures,
  ) async {
    final phone = SyncedPhone(world, await world.lab.phone(name));
    await phone.phone.add(data.rows);
    final db = phone.phone.db;
    // Nobody can use the app without a profile.
    if ((await db.query('UserData')).isEmpty) await setUpProfile(phone.phone);
    // The app cannot change how long a workout without any time took, and has
    // no use for one that is neither running nor finished.
    await db.rawUpdate('UPDATE Workout SET status = 2');
    await db.rawUpdate(
      "UPDATE Workout SET completedAt = '2026-01-09T19:00:00.000' "
      'WHERE startedAt IS NULL AND completedAt IS NULL',
    );
    // The same switch twice says no more than once.
    await db.rawDelete(
      'DELETE FROM ExerciseSwitch WHERE id NOT IN (SELECT min(id) '
      'FROM ExerciseSwitch GROUP BY workoutId, switchedAt, fromSlug, toSlug)',
    );
    // One name is one picture, as the app gives each its own.
    for (final name in pictures.keys) {
      phone.keep(name, utf8.encode(name));
    }
    return phone;
  }

  Future<void> _joinWaiting() async {
    world.place.faultOf = _fault;
    for (final phone in [..._toJoin]) {
      await _join(phone);
    }
    _toJoin.clear();
    world.place.faultOf = null;
  }

  /// Tries until it is done. Whatever fails leaves the phone as it was.
  Future<void> _join(SyncedPhone phone) async {
    final name = phone.phone.name;
    final before = await phone.phone.everything;
    final content = await phone.content;
    final rows = await phone.phone.rows;
    for (var i = 0; ; i++) {
      if (i > 20) fail('seed $seed: $name cannot join');
      if (i > 4) world.place.faultOf = null;
      final killAt = i < 5 && _chance(.3) ? world.random.nextInt(8) : -1;
      var step = 0;
      phone.onStep = ({required isInTransaction}) async {
        if (step++ == killAt) throw Killed();
      };
      try {
        final result = await phone.join(_answer);
        expect(result.outcome.name, 'done', reason: 'seed $seed');
        break;
      } catch (error) {
        if (!isExpected(error) && error is! CannotJoin) rethrow;
        _count('join ended by $error');
        expect(
          mapEquals(
            {for (final e in before.entries) e.key: '${e.value}'},
            {
              for (final e in (await phone.phone.everything).entries)
                e.key: '${e.value}',
            },
          ),
          isTrue,
          reason: 'seed $seed: a join that failed changed something',
        );
        if (error is! CannotJoin) continue;
        // Somebody has to be there with whole data.
        for (final other in world.phones) {
          if (other == phone) continue;
          if (other.isRunning) await other.edit('finish');
          if (await _isOff(other)) await _turnOn(other);
        }
        await _syncAll(but: phone);
      } finally {
        phone.onStep = null;
      }
    }
    world.place.faultOf = _fault;
    if (!world.phones.contains(phone)) world.phones.add(phone);
    waiting[phone] = true;
    _hasJoined = true;
    _count('joined');
    log.add('$name joined');
    await _checkJoined(phone, rows, content);
  }

  /// Without faults. Returns whether all of them were done.
  Future<bool> _syncAll({SyncedPhone? but}) async {
    var isDone = true;
    final fault = world.place.faultOf;
    world.place.faultOf = null;
    for (final other in world.phones) {
      if (other == but) continue;
      other
        ..onStep = null
        ..mayShow = true
        ..hasKey = true;
      final report = await other.syncAnswering(_answer);
      waiting[other] = report.outcome.name != 'done';
      isDone &= !waiting[other]!;
    }
    world.place.faultOf = fault;
    return isDone;
  }

  Future<void> _checkJoined(
    SyncedPhone phone,
    Rows before,
    Map<String, List<String>> content,
  ) async {
    final db = phone.phone.db;
    final now = {
      for (final row in await db.query('Workout', where: 'status = 2'))
        row['id']! as String,
    };
    for (final row in before['Workout']!) {
      final id = row['id']! as String;
      if (row['status'] != 2) continue;
      final own = now.contains(id) ? id : otherId(id);
      expect(now, contains(own), reason: 'seed $seed: $id was not joined');
    }
    for (final id in now) {
      if (!world.diary.finished.containsKey(id)) {
        await phone.edits.noteFinished(phone.phone, id);
      } else if (_hasMistakes) {
        // The person said that this phone is to keep what it had.
        final sets = await RandomEdits.setsOf(phone.phone, id);
        sets.forEach(
          (entry, text) => (world.diary.corrected[entry] ??= {}).add(text),
        );
      }
    }
    final copy = (await phone.values)[SyncValue.safetyCopy];
    if (copy == null || !_chance(.3)) return;
    _count('safety copy opened');
    final file = File('${db.path}.$copy');
    final old = await world.lab.phone('copy', bytes: file.readAsBytesSync());
    expectSameContent(
      await old.content(),
      content,
      reason: 'seed $seed: safety copy',
    );
  }

  /// What the sync knew of each phone when it was turned off there. The others
  /// go on meanwhile, and so does the person on this one.
  final _off = <SyncedPhone, ({Map<String, String> shown, Book book})>{};

  Future<bool> _isOff(SyncedPhone phone) async =>
      await SyncStore.turnedOffBook(phone.phone.db) != null;

  Future<void> _turnOff(SyncedPhone phone) async {
    final db = phone.phone.db;
    final known = (
      shown: await SyncStore.readShown(db),
      book: await SyncStore.readBook(db),
    );
    await phone.turnOff();
    phone.restart();
    _off[phone] = known;
    _count('turned off');
    log.add('${phone.phone.name} is off');
    await _lookWhatIsGone();
  }

  /// A step of a phone that is off: it goes on, it only notes what was changed,
  /// or a person has the sync forget all it knew and joins like a new phone.
  Future<void> _useOff(SyncedPhone phone, double what) async {
    if (what < .5) {
      world.place.calls.clear();
      expect((await phone.sync()).outcome.name, 'off', reason: 'seed $seed');
      await SyncEngine.note(phone.around);
      expect(world.place.calls, isEmpty, reason: 'seed $seed');
      _count('noted while off');
      log.add('${phone.phone.name} notes');
    } else if (phone.isRunning) {
      await phone.edit('finish');
    } else if (what < .92) {
      await _turnOn(phone);
    } else {
      _off.remove(phone);
      phone.hasKey = true;
      await phone.forget();
      final hasProfile = (await phone.phone.db.query('UserData')).isNotEmpty;
      if (!hasProfile) await setUpProfile(phone.phone);
      _count('forgotten');
      await _join(phone);
    }
  }

  /// Goes on from where it was turned off, and looks whether all that the
  /// person did meanwhile is still there.
  Future<void> _turnOn(SyncedPhone phone) async {
    final known = _off.remove(phone);
    final name = phone.phone.name;
    final before = PhoneParts.of(await phone.phone.rows);
    final noted = await SyncStore.readBook(phone.phone.db);
    log.add('$name goes on');
    phone.mayShow = true;
    waiting[phone] = true;
    final faults = world.place.faultOf;
    for (var i = 0; ; i++) {
      if (i > 4) world.place.faultOf = null;
      final killAt = i < 5 && _chance(.3) ? world.random.nextInt(12) : -1;
      var step = 0;
      phone.onStep = ({required isInTransaction}) async {
        if (step++ == killAt) throw Killed();
      };
      try {
        if (await _isOff(phone)) await phone.goOn();
        final report = await phone.syncAnswering(_answer);
        if (report.outcome.name == 'done') break;
        expect(report.outcome.name, 'unfinished', reason: 'seed $seed');
      } catch (error) {
        if (!isExpected(error)) rethrow;
        phone.restart();
      } finally {
        phone.onStep = null;
      }
    }
    world.place.faultOf = faults;
    _count('went on');
    // After a mistake a person brings back what is gone.
    if (known == null || _hasMistakes) return;
    _expectStays(
      phone,
      known,
      noted: noted,
      before: before,
      after: PhoneParts.of(await phone.phone.rows),
      book: await SyncStore.readBook(phone.phone.db),
      own: (await _idsOf(phone)).difference({
        // A copied phone writes under the same id for a while.
        for (final other in world.phones)
          if (other != phone) ...await _idsOf(other),
      }),
    );
  }

  static Future<Set<String>> _idsOf(SyncedPhone phone) async =>
      await SyncStore.exists(phone.phone.db)
      ? {...?(await phone.values)[SyncValue.writers]?.split(',')}
      : const {};

  /// Whatever is not as the person left it was changed by somebody else, and
  /// later than on this phone.
  void _expectStays(
    SyncedPhone phone,
    ({Map<String, String> shown, Book book}) known, {
    required Book noted,
    required PhoneParts before,
    required PhoneParts after,
    required Book book,
    required Set<String> own,
  }) {
    bool isTheirs(String key) {
      final part = book[key];
      final seen = known.book[key];
      // One that came but was not shown is news to the person.
      final last = seen?.value == known.shown[key] ? seen?.stamp ?? '' : '';
      final isOwn = part == null || own.contains(Stamp.writerOf(part.stamp));
      if (isOwn) return false;
      final wasNoted = noted[key]?.value == before.parts[key];
      return part.stamp.compareTo(last) > 0 &&
          (!wasNoted || part.stamp.compareTo(noted[key]!.stamp) > 0);
    }

    for (final key in {...known.shown.keys, ...before.parts.keys}) {
      if (kindOf(key) == 'order') continue;
      final here = before.parts[key];
      if (here == known.shown[key]) continue;
      final value = here ?? known.shown[key]!;
      final owner = kindOf(key) == 'entry'
          ? (jsonDecode(value) as Map)['in'] as String
          : rootOf(key);
      if (before.leftAlone.contains(owner)) continue;
      _count('changed while off');
      if (_withoutSetIds(after.parts[key]) == _withoutSetIds(here)) continue;
      final folder = key.endsWith('/place')
          ? (jsonDecode(value) as Map)['folderId'] as String?
          : null;
      expect(
        isTheirs(key) ||
            isTheirs(lifeOf(owner)) ||
            folder != null && isTheirs(partKey(['folder', folder])),
        isTrue,
        reason:
            'seed $seed: $key on ${phone.phone.name}, changed while off\n'
            '  was $here\n  is ${after.parts[key]}',
      );
      _count('changed later elsewhere');
    }
  }

  /// A set that is in two exercises gets another id in one of them.
  static String? _withoutSetIds(String? part) =>
      part?.replaceAll(RegExp(r'"id":"[^"]*"'), '');

  /// Whether the place lists all files, also those of a moment ago.
  bool _listsAll = false;

  Fault? _fault(String kind) {
    if (!_chance(.15)) return null;
    if (_listsAll && kind == 'list') return Fault.offline;
    final fault = _one(switch (kind) {
      'list' => [Fault.offline, Fault.oldList, Fault.oldList],
      'read' => [Fault.offline, Fault.cutAnswer],
      'write' => [
        Fault.offline,
        Fault.full,
        Fault.halfFile,
        Fault.halfFileSaidWhole,
        Fault.nothingSaidWhole,
        Fault.lostAnswer,
        Fault.lostAnswer,
      ],
      _ => [Fault.offline, Fault.lostAnswer],
    });
    _count('fault ${fault.name}');
    return fault;
  }

  Future<void> _step(SyncedPhone phone, double what) async {
    final name = phone.phone.name;
    if (what >= .62 && what < .90 && await _isOff(phone)) {
      return _useOff(phone, world.random.nextDouble());
    }
    if (_isLocked && _chance(.03)) await _changePassword(phone);
    if (_hasMistakes && _chance(.05)) {
      await _makeMistake(phone);
    } else if (what < .05) {
      log.add('$name takes a picture');
      await phone.takePicture();
    } else if (what < .62) {
      log.add('$name ${await phone.edit()}');
    } else if (what < .90) {
      await _sync(phone);
    } else if (what < .915) {
      phone.skew = Duration(
        seconds: _one([0, 0, -1000, 1000, -100000, 100000, 100000000]),
      );
      _count('clock changed');
    } else if (what < .93) {
      _backups[phone] = phone.phone.bytes;
    } else if (what < .945) {
      await _setBack(phone);
    } else if (what < .96) {
      await _addPhone(phone);
    } else if (what < .98) {
      _damage();
      await _lookWhatIsGone();
    } else if (!await _isOff(phone)) {
      await _turnOff(phone);
    }
  }

  Future<void> _changePassword(SyncedPhone phone) async {
    if (!phone.hasKey || await _isOff(phone)) return;
    final own = PhoneBook.lockIn(await phone.values)!;
    await phone.engine.setLock(
      await own.withPassword(
        world.crypt,
        book: SyncWorld.book,
        key: world.key,
        password: 'password ${log.length}',
        hardness: SyncWorld.hardness,
      ),
    );
    _count('password changed');
    log.add('${phone.phone.name} has a new password');
  }

  Future<void> _makeMistake(SyncedPhone phone) async {
    if (await _isOff(phone)) return;
    // What was never noted is lost with it, and nobody can know.
    await _sync(phone, isUsed: false);
    final isNoted = !(waiting[phone] ?? true);
    final db = phone.phone.db;
    final full = await db.rawQuery(
      'SELECT DISTINCT e.workoutId FROM WorkoutExercise e '
      'JOIN WorkoutSet s ON s.workoutExerciseId = e.id '
      'JOIN Workout w ON w.id = e.workoutId WHERE w.status = 2 '
      'AND s.isCompleted = 1',
    );
    if (!isNoted || full.length < 14 || phone.isRunning) return;
    for (final sql in _one([
      ['DELETE FROM WorkoutSet'],
      ['DELETE FROM WorkoutSet', 'DELETE FROM WorkoutExercise'],
      ['DELETE FROM WorkoutSet', 'DELETE FROM Workout'],
      ['UPDATE WorkoutSet SET actualReps = NULL, isCompleted = 0'],
    ])) {
      await db.rawUpdate(sql);
    }
    waiting[phone] = true;
    _count('mistake');
    log.add('${phone.phone.name} loses its workouts by a mistake');
  }

  Future<void> _sync(SyncedPhone phone, {bool isUsed = true}) async {
    final random = world.random;
    phone.mayShow = _chance(.85);
    final killAt = _chance(.2) ? random.nextInt(30) : -1;
    var step = 0;
    var wasUsed = false;
    final waited = waiting[phone] ?? false;
    waiting[phone] = true;
    phone.onStep = ({required isInTransaction}) async {
      if (step++ == killAt) throw Killed();
      // The person goes on using the app.
      if (isInTransaction || !isUsed || !_chance(.04)) return;
      wasUsed = true;
      _count('changed during a run');
      log.add('${phone.phone.name} meanwhile ${await phone.edit()}');
    };
    final before = await phone.content;
    final wereRead = await _read(phone);
    try {
      var report = await phone.syncAnswering(_answer);
      if (!phone.hasKey && _isLocked) {
        expect(report.outcome.name, isIn(['locked', 'workout']));
      }
      if (report.outcome.name == 'locked') {
        _count('password typed again');
        phone.hasKey = true;
        report = await phone.syncAnswering(_answer);
      }
      _count('run ${report.outcome.name}');
      log.add('${phone.phone.name} synced: ${report.outcome.name}');
      expect(report.outcome.name, isNot('notShown'), reason: 'seed $seed');
      // Nothing came, nothing waited to be shown and nobody changed something.
      final isAlone =
          !wasUsed && !waited && _same(wereRead, await _read(phone));
      waiting[phone] = report.outcome.name != 'done';
      if (isAlone) {
        _count('run with nothing new');
        expectSameContent(
          await phone.content,
          before,
          reason: 'seed $seed: changed with nothing new',
        );
      }
    } catch (error) {
      if (!isExpected(error)) rethrow;
      _count('run ended by ${error is Killed ? 'a kill' : 'the place'}');
      log.add('${phone.phone.name} stopped: $error');
      if (error is Killed) phone.restart();
    } finally {
      phone.onStep = null;
      await phone.lookIfRunning();
    }
  }

  Future<Set<String>> _read(SyncedPhone phone) async => {
    for (final file in (await SyncStore.readFiles(phone.phone.db)).values)
      if (file.state == FileState.seen) file.name,
  };
  bool _same(Set<String> a, Set<String> b) =>
      a.length == b.length && a.containsAll(b);

  Future<void> _setBack(SyncedPhone phone) async {
    final backup = _backups[phone];
    if (backup == null) return;
    _count('database set back');
    log.add('${phone.phone.name} set back');
    await phone.phone.putBack(backup);
    _off.remove(phone);
    waiting[phone] = true;
    phone.restart();
    await phone.lookIfRunning();
    await _lookWhatIsGone();
  }

  Future<void> _addPhone(SyncedPhone phone) async {
    if (world.phones.length >= 6) return;
    final name = 'n${world.phones.length}';
    if (_chance(.2)) {
      final other = RandomPair(seed + world.phones.length).backup;
      // Its rows have the ids of the others by chance, with other content. In
      // the app only a copy has them. The later one counts if two phones join
      // that do not know of each other, so this one sees them all.
      if (!await _syncAll()) return;
      // An undo would bring back an id that something else has by now.
      for (final phone in world.phones) {
        phone.edits.forgetUndos();
      }
      log.add('$name comes with a past');
      _listsAll = true;
      await _join(await _phoneWithPast(name, other, const {}));
      _listsAll = false;
      return;
    }
    if (_chance(.4)) {
      await world.phone(name);
      _count('new phone');
      log.add('$name is new');
      return;
    }
    final withId = _chance(.5);
    waiting[await phone.copy(name, withIdentity: withId)] = true;
    _count(withId ? 'copied phone with id' : 'copied phone');
    log.add('$name is a copy of ${phone.phone.name}, id: $withId');
  }

  void _damage() {
    final files = world.place.files;
    if (files.isEmpty) return;
    final name = _one(files.keys.toList());
    // Without sizes nobody who has the picture reads it once more.
    if (!world.place.saysSizes && PictureName.parse(name) != null) return;
    final what = world.random.nextDouble();
    if (what < .3) {
      files.clear();
      _count('place emptied');
      log.add('place emptied');
    } else if (what < .6) {
      files.remove(name);
      _count('file gone');
      log.add('$name gone');
    } else {
      files[name] = Uint8List.sublistView(
        files[name]!,
        0,
        files[name]!.length ~/ 2,
      );
      _count('file damaged');
      log.add('$name damaged');
    }
  }

  /// What no phone and no whole file has any more is really gone, and nobody
  /// can bring it back.
  Future<void> _lookWhatIsGone() async {
    final there = <String>{};
    for (final phone in world.phones) {
      final rows = await phone.phone.db.query('Workout', columns: ['id']);
      there.addAll([for (final row in rows) row['id']! as String]);
      if (!await SyncStore.exists(phone.phone.db)) continue;
      final book = await SyncStore.readBook(phone.phone.db);
      there.addAll(_workoutsIn(book.keys));
    }
    for (final MapEntry(key: name, value: bytes) in world.place.files.entries) {
      if (StateName.parse(name) == null) continue;
      try {
        there.addAll(_workoutsIn(world.decode(name, bytes).parts.keys));
      } on BadFile {
        continue;
      }
    }
    final gone = world.diary.finished.keys.toSet()
      ..removeAll(there)
      ..removeAll(_destroyed);
    _destroyed.addAll(gone);
    _count('every copy destroyed', gone.length);
  }

  Iterable<String> _workoutsIn(Iterable<String> keys) => [
    for (final key in keys)
      if (key.startsWith('workout/')) key.split('/')[1],
  ];

  Future<void> _end() async {
    world.place.faultOf = null;
    for (final phone in world.phones) {
      phone.mayShow = true;
      if (phone.isRunning) await phone.edit('finish');
    }
    for (final phone in world.phones) {
      phone.hasKey = true;
      if (await _isOff(phone)) await _turnOn(phone);
    }
    await world.settle(answer: _answer);
    if (_isLocked) await _checkLocks();
    final contents = [for (final phone in world.phones) await phone.content];
    for (final content in contents.skip(1)) {
      expectSameContent(content, contents.first, reason: 'seed $seed');
    }
    await _checkDiary();
    await _checkPictures();
    await _checkRest(contents.first);
  }

  Future<void> _checkLocks() async {
    final locks = {
      for (final phone in world.phones) (await phone.values)[SyncValue.lock],
    };
    expect(locks, hasLength(1), reason: 'seed $seed: two passwords');
    for (final bytes in world.place.files.values) {
      // One that is cut off can end in the middle of its lock.
      if (bytes.length < 200) continue;
      final head = utf8.decode(bytes.take(200).toList(), allowMalformed: true);
      expect(head, contains('"lock":{'), reason: 'seed $seed: an open file');
    }
  }

  /// Every picture that is shown is there, whoever took it, and none is gone.
  Future<void> _checkPictures() async {
    for (final phone in world.phones) {
      final here = phone.picturesNow;
      for (final name in await phone.shownPictures) {
        expect(
          here[name],
          world.pictures[name],
          reason:
              'seed $seed: $name on ${phone.phone.name}, '
              'sizes: ${world.place.saysSizes}',
        );
        _count('pictures shown');
      }
      for (final MapEntry(:key, :value) in here.entries) {
        expect(value, world.pictures[key], reason: 'seed $seed: $key');
      }
    }
  }

  /// A phone that joins has another slug for an own exercise if the place has
  /// one of that name, or another one with that slug.
  String? _plain(String? sets) =>
      _hasJoined ? sets?.replaceAll(RegExp(r'custom-\S+'), 'own') : sets;

  Future<void> _checkDiary() async {
    final phone = world.phones.first.phone;
    final diary = world.diary;
    final ids = {for (final row in await phone.db.query('Workout')) row['id']};
    for (final MapEntry(key: id, value: sets) in diary.finished.entries) {
      if (diary.deleted.contains(id) || _destroyed.contains(id)) continue;
      expect(ids, contains(id), reason: 'seed $seed: workout lost');
      final now = await RandomEdits.setsOf(phone, id);
      for (final MapEntry(key: entry, value: text) in sets.entries) {
        if (diary.removedEntries.contains(entry)) continue;
        expect(
          {text, ...?diary.corrected[entry]}.map(_plain),
          contains(_plain(now[entry])),
          reason: 'seed $seed: sets of $id',
        );
      }
    }
    _count('finished workouts', diary.finished.length);
  }

  /// Once all is the same nothing is sent, read or written any more.
  Future<void> _checkRest(Map<String, List<String>> content) async {
    world.place.calls.clear();
    for (final phone in world.phones) {
      final before = await phone.phone.everything;
      final report = await phone.sync();
      expect(report.outcome.name, 'done', reason: 'seed $seed');
      expect(report.isChanged, isFalse, reason: 'seed $seed');
      expectSameContent(
        await phone.phone.everything,
        before,
        reason: 'seed $seed: changes at rest',
      );
    }
    expect(
      world.place.calls.where(
        (call) =>
            !call.startsWith('list') &&
            // Without sizes only reading shows whether a file is whole.
            (world.place.saysSizes || !call.startsWith('read')),
      ),
      isEmpty,
      reason: 'seed $seed: never at rest',
    );
    _count('files in the place', world.place.files.length);
    for (final phone in world.phones) {
      final files = await SyncStore.readFiles(phone.phone.db);
      _count(
        'files thinned or half',
        files.values.where((file) => file.state == FileState.deleted).length,
      );
    }
  }
}

void main() {
  final lab = PhoneLab();
  setUp(lab.setUp);
  tearDown(lab.tearDown);

  // Few in one test, as a build server can be slow.
  const inOne = 5;
  for (var from = _first; from < _first + _seeds; from += inOne) {
    test(
      'seeds $from to ${from + inOne - 1} end the same everywhere',
      () async {
        for (var seed = from; seed < from + inOne; seed++) {
          final story = _Story(lab, seed);
          try {
            await story.tell();
          } catch (_) {
            // ignore: avoid_print
            print(
              'Failed with SEED=$seed, after ${story.log.length} steps:\n  '
              '${story.log.reversed.take(40).toList().reversed.join('\n  ')}',
            );
            rethrow;
          }
        }
      },
    );
  }

  tearDownAll(() {
    // ignore: avoid_print
    print('$_seeds runs from seed $_first: $_counts');
  });
}
