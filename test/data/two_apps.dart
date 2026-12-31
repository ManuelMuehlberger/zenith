import 'dart:async';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:zenith/data/auto_backup.dart';
import 'package:zenith/data/real_stores.dart';
import 'package:zenith/dev/debug_data.dart';
import 'package:zenith/domain/auto_backup.dart';
import 'package:zenith/domain/plan.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/domain/session.dart';
import 'package:zenith/domain/stores.dart';
import 'package:zenith/services/database_helper.dart';
import 'package:zenith/services/export_import_service.dart';
import 'package:zenith/services/sync/book_lock.dart';
import 'package:zenith/services/sync/cloud_sign_in.dart';
import 'package:zenith/services/sync/place.dart';
import 'package:zenith/services/sync/sync_jobs.dart';
import 'package:zenith/services/sync/sync_secrets.dart';
import 'package:zenith/services/sync/worker_engine.dart';
import 'package:zenith/services/workout_session_service.dart';

import '../helpers/test_database.dart';
import '../services/sync/fake_folders.dart';
import '../services/sync/synced_app.dart' show FakeSecrets;
import '../services/sync/worker_harness.dart';
import 'fake_health.dart';
import 'store_fixtures.dart';

/// One phone with its files, secrets and settings, whether the app is open on it
/// or not.
class AppPhone {
  AppPhone(this.name, Directory sandbox, {FakeSecrets? secrets})
    : secrets = secrets ?? FakeSecrets(),
      folders = FakeFolders(Directory('${sandbox.path}/server')),
      documents = Directory('${sandbox.path}/$name')..createSync();

  final String name;
  final Directory documents;
  final FakeSecrets secrets;

  /// The folder of both phones, as this one sees it.
  final FakeFolders folders;

  /// How it signs in to a cloud. By itself no cloud is known, as in a build
  /// without ids.
  CloudSignIn clouds = const CloudSignIn();
}

/// The complete app on two phones, with its real stores and services, and a
/// folder that both save in. Only one of them is open at a time, as much of the
/// app is there only once.
class TwoApps {
  late Directory sandbox;
  late Directory server;
  late AppPhone one;
  late AppPhone two;

  /// What is open now.
  late RealStores stores;
  RealStores? _open;

  /// The clock of both.
  var time = DateTime(2026, 6);

  /// Why the server does not answer.
  PlaceProblem? problem;

  /// Whether a page is open that data may appear on.
  var isQuiet = true;

  /// Whether the work is done in an isolate, as in the app.
  var isApart = false;

  /// Otherwise the real server at the address.
  var isFolder = true;

  /// The last saved backup, which the picker returns.
  String? picked;

  /// What the app wants to do later, with how long it waits.
  final timers = <PlannedTimer>[];

  StoredAutoBackup get backup => stores.autoBackup! as StoredAutoBackup;

  List<String> get files =>
      [for (final file in server.listSync()) file.uri.pathSegments.last]
        ..sort();

  void setUp() {
    TestWidgetsFlutterBinding.ensureInitialized();
    sqfliteFfiInit();
    databaseFactory = quickDatabaseFactory;
    SharedPreferences.setMockInitialValues({});
    sandbox = Directory.systemTemp.createTempSync('zenith_apps');
    server = Directory('${sandbox.path}/server')..createSync();
    one = AppPhone('one', sandbox);
    two = AppPhone('two', sandbox);
    time = DateTime(2026, 6);
    problem = null;
    isApart = false;
    isFolder = true;
    isQuiet = true;
    picked = null;
    timers.clear();
  }

  Future<void> tearDown() async {
    await shut();
    sandbox.deleteSync(recursive: true);
  }

  /// Runs [body] so that the timers of the backup only fire when a test says so.
  Future<void> run(Future<void> Function() body) => runZoned(
    body,
    zoneSpecification: ZoneSpecification(
      createTimer: (self, parent, zone, wait, action) {
        if (!'${StackTrace.current}'.contains('StoredAutoBackup._soon')) {
          return parent.createTimer(zone, wait, action);
        }
        final timer = PlannedTimer(wait, action);
        timers.add(timer);
        return timer;
      },
    ),
  );

  /// The timers that are still to come.
  List<Duration> get planned => [
    for (final timer in timers)
      if (timer.isActive) timer.wait,
  ];

  /// Lets the time come of what waits, and waits until it is done.
  Future<void> fire() async {
    for (final timer in [...timers]) {
      if (timer.isActive) timer.fire();
    }
    await settled();
  }

  /// Until nothing of the backup is going on.
  Future<void> settled() => backup.rest(() async {});

  /// Closes the app as if it were swiped away.
  Future<void> shut() async {
    if (_open == null) return;
    _open!.dispose();
    _open = null;
    // What is still going on may need the database.
    await Future<void>.delayed(Duration.zero);
    await WorkoutSessionService.instance.clearActiveSession();
    await DatabaseHelper().close();
  }

  /// Opens the app on [phone], where it is closed first if it is open.
  Future<void> start(AppPhone phone) async {
    await shut();
    time = time.add(const Duration(minutes: 1));
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (_) async => phone.documents.path,
        );
    final service = ExportImportService.withDependencies(
      databaseHelper: DatabaseHelper(),
      tempDirectoryProvider: () => sandbox,
      nowProvider: () => time,
      pickFile: ({required type}) async =>
          picked == null ? null : _Picked(picked!),
      shareFiles: (files, {subject}) async {
        Directory('${sandbox.path}/saved').createSync();
        picked = '${sandbox.path}/saved/${files.single.name}';
        File(files.single.path).copySync(picked!);
        return null;
      },
    );
    _open = stores = realStores(
      now: () => time,
      backupService: service,
      healthBridge: FakeHealth(),
      debug: (reload) => DebugData(reload: reload, now: () => time),
      autoBackup: (needs) => StoredAutoBackup(
        needs,
        now: () => time,
        secrets: phone.secrets,
        placeOf: _placeOf,
        isApart: isApart,
        folders: phone.folders,
        clouds: phone.clouds,
        hardness: const Hardness(memory: 8, rounds: 1),
      ),
    );
    backup.addQuietPlace(() => isQuiet);
    await stores.load();
  }

  PlaceMaker? _placeOf(SyncLogin login) {
    final real = SyncJobs.placeOf(login, apps: backup.clouds.apps);
    if (!isFolder || real == null || login.place != BackupPlace.server) {
      return real;
    }
    return switch (problem) {
      final problem? => brokenPlace(problem),
      null => folderPlace(server),
    };
  }

  Future<ServerReached> connect(
    AutoBackupSetup setUp, {
    String password = 'pass',
  }) async {
    final answer = await setUp.connect(
      address: 'https://cloud.example/dav',
      name: 'sam',
      password: password,
    );
    return answer as ServerReached;
  }

  /// Sets it up on the empty server.
  Future<void> begin({String? password}) async {
    final setUp = backup.setUp();
    expect((await connect(setUp)).data, isEmpty);
    if (password != null) await setUp.protect(password);
    expect(await setUp.begin(), JoinEnd.done);
  }

  /// Joins what is on the server.
  Future<JoinPreview> join() async {
    final setUp = backup.setUp();
    final data = (await connect(setUp)).data.single;
    final (:preview, :end) = await setUp.preview(data);
    expect(end, JoinEnd.done);
    expect(await setUp.join(), JoinEnd.done);
    return preview!;
  }

  /// Everything a person did in the first weeks.
  Future<void> train(String name, {String slug = 'bench-press'}) async {
    if (stores.profile.profile == null) {
      await stores.profile.save(const Profile(name: 'Alex'));
    }
    final plan = await savedPlan(stores, name, slugs: [slug]);
    await workOut(plan.id);
    await stores.profile.saveBodyWeight(80 + time.day / 10);
  }

  Future<void> workOut(String plan, {double kg = 60}) async {
    await stores.session.start(
      stores.plans.plans.firstWhere((other) => other.id == plan),
    );
    final exercise = stores.session.current!.exercises.first;
    time = time.add(const Duration(minutes: 40));
    await stores.session.logSet(
      exercise.id,
      SetEntry.strength(reps: 8, kg: kg),
    );
    await stores.session.finish(const FinishDetails(minutes: 40));
    time = time.add(const Duration(days: 1));
  }

  List<String> get workouts =>
      [for (final workout in stores.history.workouts) workout.name]..sort();

  List<String> get plans =>
      [for (final plan in stores.plans.plans) plan.name]..sort();
}

final class _Picked extends PlatformFile {
  _Picked(this.path);

  @override
  final String path;

  @override
  Never noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

/// A timer that a test fires.
class PlannedTimer implements Timer {
  PlannedTimer(this.wait, this._action);
  final Duration wait;
  final VoidCallback _action;
  var _isActive = true;

  void fire() {
    _isActive = false;
    _action();
  }

  @override
  void cancel() => _isActive = false;
  @override
  bool get isActive => _isActive;
  @override
  int get tick => 0;
}
