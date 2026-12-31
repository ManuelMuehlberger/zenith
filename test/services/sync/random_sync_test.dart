import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/services/sync/brake.dart';
import 'package:zenith/services/sync/envelope.dart';
import 'package:zenith/services/sync/file_name.dart';
import 'package:zenith/services/sync/phone_book.dart';
import 'package:zenith/services/sync/sync_store.dart';
import 'package:zenith/services/sync/thinning.dart';

import 'faulty_place.dart';
import 'random_edits.dart';
import 'sync_phones.dart';
import 'sync_world.dart';

/// How many runs, and which is the first. By hand:
/// flutter test --dart-define=SEEDS=2000 --dart-define=SEED=0 `<this file>`
const _seeds = int.fromEnvironment('SEEDS', defaultValue: 60);
const _first = int.fromEnvironment('SEED');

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
    for (var i = 0; i < 2 + random.nextInt(4); i++) {
      final phone = await world.phone('p$i');
      if (i == 0) await setUpProfile(phone.phone);
    }
    if (_hasMistakes) {
      for (var i = 0; i < 16; i++) {
        await world.phones.first.edit('finish');
      }
      await world.settle();
    }
    world.place
      ..faultOf = _fault
      ..saysSizes = _chance(.85)
      ..listsTwice = _chance(.15);
    for (var i = 0; i < 30 + random.nextInt(70); i++) {
      world.time = world.time.add(
        Duration(milliseconds: _one([1, 10, 1000, 100000])),
      );
      await _step(_one(world.phones), random.nextDouble());
    }
    await _end();
  }

  Fault? _fault(String kind) {
    if (!_chance(.15)) return null;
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
    }
  }

  Future<void> _changePassword(SyncedPhone phone) async {
    if (!phone.hasKey) return;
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
    waiting[phone] = true;
    phone.restart();
    await phone.lookIfRunning();
    await _lookWhatIsGone();
  }

  Future<void> _addPhone(SyncedPhone phone) async {
    if (world.phones.length >= 6) return;
    final name = 'n${world.phones.length}';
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
      final head = utf8.decode(bytes.take(200).toList(), allowMalformed: true);
      expect(head, contains('"lock":{'), reason: 'seed $seed: an open file');
    }
  }

  /// Every picture that is shown is there, whoever took it, and none is gone.
  Future<void> _checkPictures() async {
    for (final phone in world.phones) {
      final here = phone.picturesNow;
      for (final name in await phone.shownPictures) {
        expect(here[name], world.pictures[name], reason: 'seed $seed: $name');
        _count('pictures shown');
      }
      for (final MapEntry(:key, :value) in here.entries) {
        expect(value, world.pictures[key], reason: 'seed $seed: $key');
      }
    }
  }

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
          {text, ...?diary.corrected[entry]},
          contains(now[entry]),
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
