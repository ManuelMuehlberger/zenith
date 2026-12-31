import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'dart:ui' show FrameTiming;

import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

import '../services/database_helper.dart';
import '../services/secret_store.dart';
import '../services/sync/book_lock.dart';
import '../services/sync/crypt.dart';
import '../services/sync/new_id.dart';
import '../services/sync/recovery_key.dart';
import '../services/sync/sync_engine.dart';
import '../services/sync/sync_secrets.dart';
import '../services/sync/sync_setup.dart';
import '../services/sync/sync_store.dart';
import '../services/sync/sync_worker.dart';
import '../services/sync/worker_engine.dart';
import '../theme/zenith_theme.dart';
import '../theme/zenith_tokens.dart';
import 'folder_place.dart';

/// Measures the sync with one and with ten years of made up training, two
/// phones and a folder as the place:
///
///     flutter run --release -t lib/dev/sync_speed.dart
///
/// It neither opens the data of the app nor calls anything outside the phone,
/// and it shows and prints what it finds.
// policy: allow-public-api an entry point of its own.
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const SyncSpeedApp(years: [1, 10]));
}

/// How long something took, and how smooth the app was meanwhile.
// policy: allow-public-api what the measuring finds.
typedef Speed = ({String what, Duration time, Duration still, String found});

/// Two phones with [years] of training in files of their own below [folder].
// policy: allow-public-api tried in a test, as it runs on a phone only by hand.
class SyncSpeed {
  SyncSpeed(this.folder, {required this.years, this.hardness});

  final Directory folder;
  final int years;

  /// As hard as in the app, unless a test has no time for that.
  final Hardness? hardness;

  static const _perWeek = 3;
  static const _exercises = 6;
  static const _sets = 4;
  static const _book = 'measuredmeasured';

  Future<void> run(void Function(Speed speed) onDone) async {
    if (folder.existsSync()) await folder.delete(recursive: true);
    final place = Directory('${folder.path}/place');
    await place.create(recursive: true);
    final first = await _Phone.make('${folder.path}/first.db', place);
    final second = await _Phone.make('${folder.path}/second.db', place);
    Future<T> measure<T>(
      String what,
      Future<T> Function() act,
      String Function(T result) found,
    ) async {
      final longest = _Stillness()..start();
      final watch = Stopwatch()..start();
      final result = await act();
      watch.stop();
      onDone((
        what: '$years years, $what',
        time: watch.elapsed,
        still: longest.stop(),
        found: found(result),
      ));
      return result;
    }

    String outcome(SyncReport report) => report.outcome.name;
    try {
      final sets = await first.train(years * 52 * _perWeek);
      final crypt = Crypt();
      final key = crypt.random(Crypt.keyBytes);
      final lock = await measure(
        'the password',
        () => BookLock.make(
          crypt,
          book: _book,
          key: key,
          password: 'measured',
          recovery: RecoveryKey.random(crypt),
          now: DateTime.now(),
          hardness: hardness ?? const Hardness(),
        ),
        (_) => 'one try',
      );
      await first.secrets.keepBookKey(_book, key);
      await second.secrets.keepBookKey(_book, key);
      await SyncEngine.begin(first.around, book: _book, lock: lock);

      await measure('first run', first.engine.run, (report) {
        final size = place.listSync().whereType<File>().first.lengthSync();
        return '${outcome(report)}, $sets sets, ${size >> 10} KB';
      });
      await measure('nothing new', first.engine.run, outcome);
      await first.train(1);
      await measure('one workout more', first.engine.run, outcome);
      await measure('a second phone joins', () async {
        final offer = await second.worker.run(_offer(place.path, lock));
        return second.worker.run(_join(place.path, offer));
      }, (result) => result.outcome.name);
      await measure('its first run', second.engine.run, outcome);
      await second.train(1);
      await second.engine.run();
      await measure('one workout comes', first.engine.run, outcome);
      await measure('a set during a run', () => _write(first), (waited) {
        return 'waited ${waited.inMilliseconds} ms';
      });
      await first.engine.run();
      final isSame = await first.count() == await second.count();
      onDone((
        what: '$years years, both the same',
        time: Duration.zero,
        still: Duration.zero,
        found: isSame ? 'yes' : 'NO',
      ));
    } finally {
      await first.db.close();
      await second.db.close();
      await folder.delete(recursive: true);
    }
  }

  /// How long a workout that begins in the middle of a run has to wait.
  static Future<Duration> _write(_Phone phone) async {
    await phone.db.update('UserData', {'name': 'Measured'});
    final run = phone.engine.run();
    await Future<void>.delayed(const Duration(milliseconds: 300));
    final watch = Stopwatch()..start();
    phone.worker.abandon();
    await phone.db.update('UserData', {'name': 'Measured again'});
    watch.stop();
    await run;
    return watch.elapsed;
  }
}

SyncWork<JoinOffer> _offer(String place, BookLock lock) =>
    (tools) async => SyncSetup(FolderPlace(place), tools.around).offer(
      SyncSpeed._book,
      seal: await tools.around.seal(SyncSpeed._book, lock),
    );

SyncWork<JoinResult> _join(String place, JoinOffer offer) =>
    (tools) => SyncSetup(FolderPlace(place), tools.around).join(offer);

PlaceMaker _placeIn(String path) =>
    (_) => FolderPlace(path);

/// The longest time in which the isolate of the app did nothing else.
class _Stillness {
  Timer? _timer;
  final _watch = Stopwatch();
  var _longest = Duration.zero;

  void start() {
    _watch.start();
    _timer = Timer.periodic(const Duration(milliseconds: 1), (_) => _look());
  }

  void _look() {
    if (_watch.elapsed > _longest) _longest = _watch.elapsed;
    _watch.reset();
  }

  Duration stop() {
    _look();
    _timer?.cancel();
    return _longest;
  }
}

class _Phone {
  _Phone._(this.db, Directory place) {
    worker = SyncWorker(
      () async => WorkerNeeds(
        database: () async => db,
        secrets: _kept,
        moment: () => (isWorkoutRunning: false, mayShow: true),
        now: DateTime.now,
        phone: 'Measured',
        app: '1',
      ),
    );
    engine = WorkerEngine(worker, _placeIn(place.path));
  }

  static Future<_Phone> make(String path, Directory place) async =>
      _Phone._(await DatabaseHelper.createAt(path), place);

  final Database db;
  final _kept = _KeptInMemory();
  late final secrets = SyncSecrets(_kept);
  late final SyncWorker worker;
  late final WorkerEngine engine;
  final _random = Random(1);
  var _workouts = 0;

  SyncSurroundings get around => SyncSurroundings(
    database: () async => db,
    identity: secrets,
    seal: (_, _) async => null,
    now: DateTime.now,
    newId: newSyncId,
    phone: 'Measured',
    app: '1',
    isWorkoutRunning: () => false,
    mayShow: () => true,
  );

  /// Adds [workouts], each with a body weight. Returns how many sets that are.
  Future<int> train(int workouts) async {
    final slugs = [
      for (final row in await db.query('Exercise', columns: ['slug']))
        row['slug'],
    ];
    if (_workouts == 0) {
      await db.insert('UserData', {
        'id': newSyncId(),
        'name': 'Measured',
        'createdAt': DateTime(2016).toIso8601String(),
      });
    }
    for (var i = 0; i < workouts; i++) {
      final batch = db.batch();
      final start = DateTime(2016).add(Duration(hours: 56 * _workouts++));
      final id = newSyncId();
      batch
        ..insert('Workout', {
          'id': id,
          'name': 'Push day',
          'status': 2,
          'startedAt': start.toIso8601String(),
          'completedAt': start.add(const Duration(hours: 1)).toIso8601String(),
        })
        ..insert('WeightEntry', {
          'id': newSyncId(),
          'userDataId': 'measured',
          'timestamp': start.toIso8601String(),
          'value': 80 + _random.nextInt(20) / 10,
        });
      for (var e = 0; e < SyncSpeed._exercises; e++) {
        _addExercise(batch, id, e, slugs[_random.nextInt(slugs.length)]);
      }
      await batch.commit(noResult: true);
    }
    return workouts * SyncSpeed._exercises * SyncSpeed._sets;
  }

  void _addExercise(Batch batch, String workout, int place, Object? slug) {
    final id = newSyncId();
    batch.insert('WorkoutExercise', {
      'id': id,
      'workoutId': workout,
      'exerciseSlug': slug,
      'orderIndex': place,
    });
    for (var set = 0; set < SyncSpeed._sets; set++) {
      batch.insert('WorkoutSet', {
        'id': newSyncId(),
        'workoutExerciseId': id,
        'setIndex': set,
        'targetReps': 8,
        'targetWeight': 60.0,
        'actualReps': 5 + _random.nextInt(8),
        'actualWeight': 20 + _random.nextInt(200) / 2,
        'isCompleted': 1,
      });
    }
  }

  /// What both have to have the same number of.
  Future<String> count() async => [
    for (final table in [
      'Workout',
      'WorkoutSet',
      'WeightEntry',
      SyncStore.parts,
    ])
      (await db.rawQuery('SELECT count(*) AS n FROM $table')).first['n'],
  ].join(' ');
}

class _KeptInMemory implements SecretStore {
  final _values = <String, String>{};
  @override
  Future<String?> read(String name) async => _values[name];
  @override
  Future<void> write(String name, String? value) async =>
      value == null ? _values.remove(name) : _values[name] = value;
  @override
  Future<void> clear() async => _values.clear();
}

/// Shows something that moves while it measures, as a page does.
// policy: allow-public-api tested in sync_speed_test.dart.
class SyncSpeedApp extends StatefulWidget {
  const SyncSpeedApp({
    required this.years,
    this.folder,
    this.hardness,
    super.key,
  });

  final List<int> years;

  /// Where to put the files, if not in the cache of the app.
  final Directory? folder;
  final Hardness? hardness;

  @override
  State<SyncSpeedApp> createState() => _SyncSpeedAppState();
}

class _SyncSpeedAppState extends State<SyncSpeedApp>
    with SingleTickerProviderStateMixin {
  late final _moving = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 1),
  );
  final _lines = <String>[];
  final _slow = <Duration>[];

  @override
  void initState() {
    super.initState();
    unawaited(_moving.repeat());
    WidgetsBinding.instance.addTimingsCallback(_look);
    unawaited(_measure());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeTimingsCallback(_look);
    _moving.dispose();
    super.dispose();
  }

  void _look(List<FrameTiming> timings) => _slow.addAll([
    for (final timing in timings)
      if (timing.totalSpan > const Duration(milliseconds: 17)) timing.totalSpan,
  ]);

  Future<void> _measure() async {
    final folder =
        widget.folder ??
        Directory('${(await getTemporaryDirectory()).path}/sync_speed');
    try {
      for (final years in widget.years) {
        await SyncSpeed(
          folder,
          years: years,
          hardness: widget.hardness,
        ).run(_say);
      }
      _add('Done');
    } catch (error, stackTrace) {
      _add('Failed: $error');
      debugPrint('$stackTrace');
    }
    _moving.stop();
  }

  void _say(Speed speed) {
    final (:what, :time, :still, :found) = speed;
    _slow.sort();
    _add(
      '$what: ${time.inMilliseconds} ms, app still for at most '
      '${still.inMilliseconds} ms, ${_slow.length} slow frames'
      '${_slow.isEmpty ? '' : ' up to ${_slow.last.inMilliseconds} ms'}'
      ', $found',
    );
    _slow.clear();
  }

  void _add(String line) {
    // The entry point is for reading this.
    debugPrint('SYNC SPEED $line');
    if (mounted) setState(() => _lines.add(line));
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    theme: zenithTheme(),
    home: Builder(
      builder: (context) => Scaffold(
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              RotationTransition(
                turns: _moving,
                child: const Text(
                  'Zenith',
                  textAlign: TextAlign.center,
                  style: ZText.title,
                ),
              ),
              for (final line in _lines)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(line, style: ZText.small),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}
