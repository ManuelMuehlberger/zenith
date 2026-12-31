import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/data/auto_backup.dart';
import 'package:zenith/domain/auto_backup.dart';
import 'package:zenith/domain/stores.dart';
import 'package:zenith/services/database_helper.dart';
import 'package:zenith/services/sync/place.dart';
import 'package:zenith/services/sync/sync_store.dart';
import 'package:zenith/services/sync/sync_worker.dart';

import '../services/sync/synced_app.dart' show FakeSecrets;
import 'two_apps.dart';

/// Nobody may ask for a secret.
class _NoSecrets extends FakeSecrets {
  @override
  Future<String?> read(String name) => throw StateError('read $name');
  @override
  Future<void> write(String name, String? value) =>
      throw StateError('write $name');
  @override
  Future<void> clear() => throw StateError('clear');
}

class _NoNetwork extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) =>
      throw StateError('network');
}

void main() {
  final apps = TwoApps();
  setUp(apps.setUp);
  tearDown(apps.tearDown);

  void appTest(String name, Future<void> Function() body) =>
      test(name, () => apps.run(body));

  test('before it is set up there is nothing of it', () async {
    final started = SyncWorker.started;
    HttpOverrides.global = _NoNetwork();
    addTearDown(() => HttpOverrides.global = null);
    final phone = AppPhone('none', apps.sandbox, secrets: _NoSecrets());
    await apps.run(() async {
      await apps.start(phone);
      final backup = apps.backup;
      var isQuietAsked = 0;
      backup.addQuietPlace(() => isQuietAsked++ > -1);

      await apps.train('Push');
      backup
        ..appHidden()
        ..appShown()
        ..becameQuiet();
      await backup.saveNow();
      await apps.stores.backup.save();
      await apps.stores.backup.restore();
      await apps.settled();

      expect(apps.timers, isEmpty);
      expect(isQuietAsked, 0);
      expect(backup.state, AutoBackupState.off);
      expect(await SyncStore.exists(await DatabaseHelper().database), isFalse);
      expect(
        phone.documents.listSync().map(
          (file) => file.uri.pathSegments.lastWhere((part) => part.isNotEmpty),
        ),
        isNot(contains(contains('sync'))),
      );
    });
    expect(SyncWorker.started, started);
    expect(apps.files, isEmpty);
  });

  appTest('two apps end the same, and then no further file is sent', () async {
    await apps.start(apps.one);
    await apps.train('Push');
    await apps.begin();
    expect(apps.backup.state, AutoBackupState.on);
    expect(apps.backup.hasUnsaved, isFalse);
    expect(apps.backup.savedAt, apps.time);
    expect(apps.files, hasLength(1));

    await apps.start(apps.two);
    await apps.train('Pull', slug: 'barbell-row');
    final preview = await apps.join();
    expect(preview.contents.onlyInBackup, 1);
    expect(preview.contents.onlyOnPhone, 1);
    expect(apps.workouts, ['Pull', 'Push']);
    expect(apps.plans, ['Pull', 'Push']);

    // Whatever either finds to do at a start is done after two rounds.
    for (var round = 0; round < 2; round++) {
      for (final phone in [apps.one, apps.two]) {
        await apps.start(phone);
        await apps.backup.saveNow();
        expect(apps.workouts, ['Pull', 'Push']);
      }
    }
    final files = apps.files;
    for (var round = 0; round < 3; round++) {
      for (final phone in [apps.one, apps.two]) {
        await apps.start(phone);
        await apps.fire();
        await apps.backup.saveNow();
        expect(apps.backup.hasUnsaved, isFalse);
        expect(apps.backup.phones, hasLength(2));
        expect(apps.files, files);
      }
    }
  });

  group('it runs', () {
    appTest('after a workout, after a change and after a start', () async {
      await apps.start(apps.one);
      await apps.train('Push');
      await apps.begin();
      expect(apps.planned, isEmpty);

      final plan = apps.stores.plans.plans.single.id;
      await apps.workOut(plan);
      expect(apps.planned, [StoredAutoBackup.afterWorkout]);
      await apps.fire();
      expect(apps.backup.hasUnsaved, isFalse);
      expect(apps.files, hasLength(2));
      apps.time = apps.time.add(const Duration(hours: 1));

      // Two changes shortly after each other are one file.
      await apps.stores.profile.saveBodyWeight(90);
      await apps.stores.plans.createFolder('Gym');
      expect(apps.planned, [StoredAutoBackup.afterChange]);
      await apps.fire();
      expect(apps.files, hasLength(3));

      // At most every five minutes.
      apps.time = apps.time.add(const Duration(minutes: 1));
      await apps.stores.plans.createFolder('Gym');
      expect(apps.planned, [const Duration(minutes: 4)]);
      await apps.stores.profile.saveBodyWeight(91);
      expect(apps.planned, [const Duration(minutes: 4)]);

      // A workout is worth more.
      await apps.workOut(plan);
      expect(apps.planned, [StoredAutoBackup.afterWorkout]);

      await apps.start(apps.one);
      expect(apps.planned, [StoredAutoBackup.afterStart]);
      await apps.fire();
      expect(apps.files, hasLength(4));
    });

    appTest('on the way back only after a while', () async {
      await apps.start(apps.one);
      await apps.train('Push');
      await apps.begin();
      apps.backup.appShown();
      expect(apps.planned, isEmpty);
      apps.time = apps.time.add(StoredAutoBackup.old);
      apps.backup.appShown();
      expect(apps.planned, hasLength(1));
      await apps.fire();
      expect(apps.files, hasLength(1));
      // The clock was set back.
      apps.time = apps.time.subtract(const Duration(days: 400));
      apps.backup.appShown();
      expect(apps.planned, isEmpty);
      await apps.stores.profile.saveBodyWeight(70);
      expect(apps.planned, [StoredAutoBackup.afterChange]);
    });

    appTest('when the app is left, also with what was just changed', () async {
      await apps.start(apps.one);
      await apps.train('Push');
      await apps.begin();
      await apps.stores.profile.saveBodyWeight(90);
      apps.backup.appHidden();
      await apps.settled();
      expect(apps.files, hasLength(2));
      expect(apps.planned, isEmpty);
    });

    appTest('not while a workout runs', () async {
      await apps.start(apps.one);
      await apps.train('Push');
      await apps.begin();
      await apps.stores.session.start(apps.stores.plans.plans.single);
      await apps.stores.profile.saveBodyWeight(90);
      expect(apps.planned, isEmpty);
      await apps.backup.saveNow();
      apps.backup.appHidden();
      await apps.settled();
      expect(apps.files, hasLength(1));
    });
  });

  appTest('without a network it notes what was changed when', () async {
    await apps.start(apps.one);
    await apps.train('Push');
    await apps.begin();
    apps.problem = PlaceProblem.offline;
    await apps.start(apps.one);
    await apps.stores.profile.saveBodyWeight(90);
    apps.backup.appHidden();
    await apps.settled();
    expect(apps.backup.issue, AutoBackupIssue.offline);
    expect(apps.backup.hasUnsaved, isTrue);
    expect(apps.files, hasLength(1));

    // It tries again by itself, also after a restart.
    expect(apps.planned, [StoredAutoBackup.between]);
    apps.problem = null;
    await apps.start(apps.one);
    expect(apps.backup.hasUnsaved, isTrue);
    await apps.fire();
    expect(apps.backup.issue, isNull);
    expect(apps.backup.hasUnsaved, isFalse);
    expect(apps.files, hasLength(2));
  });

  appTest('a refused password is not tried again before a person did '
      'something', () async {
    await apps.start(apps.one);
    await apps.train('Push');
    await apps.begin();
    apps.problem = PlaceProblem.refused;
    await apps.start(apps.one);
    await apps.fire();
    expect(apps.backup.issue, AutoBackupIssue.refused);

    // The server would answer again, but nobody asks it.
    apps.problem = null;
    await apps.start(apps.one);
    expect(apps.backup.issue, AutoBackupIssue.refused);
    await apps.stores.profile.saveBodyWeight(90);
    await apps.fire();
    expect(apps.files, hasLength(1));
    expect(apps.backup.hasUnsaved, isTrue, reason: 'it was noted');

    final setUp = apps.backup.setUp();
    expect(setUp.before, (address: 'https://cloud.example/dav', name: 'sam'));
    final data = await apps.connect(setUp, password: 'new');
    expect(data.data.single.isKnown, isTrue);
    expect(await setUp.keep(), JoinEnd.done);
    expect(apps.backup.issue, isNull);
    expect(apps.files, hasLength(2));
    expect(apps.one.secrets.values['login'], contains('"new"'));
  });

  appTest('a phone can move to an empty server', () async {
    await apps.start(apps.one);
    await apps.train('Push');
    await apps.begin();
    for (final file in apps.server.listSync()) {
      file.deleteSync();
    }
    final setUp = apps.backup.setUp();
    expect((await apps.connect(setUp)).data, isEmpty);
    expect(await setUp.keep(), JoinEnd.done);
    expect(apps.files, hasLength(1));

    await apps.start(apps.two);
    await apps.join();
    expect(apps.workouts, ['Push']);
  });

  appTest('turned off and on again it takes nothing back', () async {
    await apps.start(apps.one);
    await apps.train('Push');
    await apps.begin();
    await apps.backup.turnOff();
    expect(apps.backup.state, AutoBackupState.off);
    expect(apps.backup.remembers, isTrue);
    expect(apps.backup.placeName, isNull);
    expect(apps.one.secrets.values, isEmpty);
    expect(apps.planned, isEmpty);

    apps.time = apps.time.add(const Duration(days: 3));
    await apps.start(apps.one);
    expect(apps.backup.remembers, isTrue);
    await apps.stores.profile.saveBodyWeight(99);
    await apps.train('Pull', slug: 'barbell-row');
    apps.backup.appHidden();
    await apps.settled();
    expect(apps.files, hasLength(1), reason: 'nothing leaves the phone');
    final noted = await _stamps();

    apps.time = apps.time.add(const Duration(days: 30));
    final setUp = apps.backup.setUp();
    final data = (await apps.connect(setUp)).data.single;
    expect(data.isKnown, isTrue);
    expect(await setUp.goOn(data), JoinEnd.done);
    expect(apps.workouts, ['Pull', 'Push']);
    expect(await _stamps(), noted, reason: 'the time of the change counts');
    expect(apps.files, hasLength(2));

    await apps.backup.turnOff();
    await apps.backup.forget();
    expect(apps.backup.remembers, isFalse);
    expect(await SyncStore.exists(await DatabaseHelper().database), isFalse);
  });

  group('after a backup was restored it is off, and', () {
    Future<void> restore() async {
      await apps.start(apps.one);
      await apps.train('Push');
      await apps.stores.backup.save();
      await apps.begin();
      await apps.train('Pull', slug: 'barbell-row');
      await apps.backup.saveNow();
      expect(await apps.stores.backup.restore(), BackupResult.done);
      expect(apps.workouts, ['Push']);
      expect(apps.backup.state, AutoBackupState.replaced);
      expect(apps.planned, isEmpty);
    }

    appTest('both can be put together', () async {
      await restore();
      // Also after a new start, once somebody looks.
      await apps.start(apps.one);
      expect(apps.backup.state, AutoBackupState.off);
      await apps.backup.look();
      expect(apps.backup.state, AutoBackupState.replaced);
      expect(apps.backup.placeName, 'cloud.example');

      final setUp = apps.backup.setUp();
      final answer = await setUp.connectAgain() as ServerReached;
      final (:preview, end: _) = await setUp.preview(answer.data.single);
      expect(preview!.contents.onlyOnPhone, 1);
      expect(await setUp.join(), JoinEnd.done);
      expect(apps.workouts, ['Pull', 'Push']);
    });

    appTest('the backup can count everywhere', () async {
      await restore();
      final setUp = apps.backup.setUp();
      final answer = await setUp.connectAgain() as ServerReached;
      await setUp.preview(answer.data.single);
      expect(await setUp.join(phoneCounts: true), JoinEnd.done);
      expect(apps.workouts, ['Push']);

      await apps.start(apps.two);
      await apps.join();
      expect(apps.workouts, ['Push']);
    });

    appTest('it can stay off', () async {
      await restore();
      await apps.backup.turnOff();
      await apps.backup.look();
      expect(apps.backup.state, AutoBackupState.off);
      expect(apps.one.secrets.values, isEmpty);
    });
  });

  appTest(
    'a joined phone can go back, and what it did since is kept',
    () async {
      await apps.start(apps.one);
      await apps.train('Push');
      await apps.begin();
      await apps.start(apps.two);
      await apps.train('Pull', slug: 'barbell-row');
      await apps.join();
      expect(apps.backup.canGoBack, isTrue);
      await apps.train('Legs', slug: 'squat');

      apps.problem = PlaceProblem.offline;
      await apps.start(apps.two);
      expect(await apps.backup.goBack(), GoBackEnd.notSaved);
      expect(apps.workouts, ['Legs', 'Pull', 'Push']);

      apps.problem = null;
      await apps.start(apps.two);
      expect(await apps.backup.goBack(), GoBackEnd.done);
      expect(apps.workouts, ['Pull']);
      expect(apps.backup.state, AutoBackupState.off);
      expect(apps.backup.remembers, isFalse);

      await apps.start(apps.one);
      await apps.fire();
      expect(apps.workouts, ['Legs', 'Pull', 'Push']);
    },
  );

  appTest('an earlier day opens like a backup', () async {
    await apps.start(apps.one);
    await apps.train('Push');
    await apps.begin(password: 'correct horse');
    apps.time = apps.time.add(const Duration(days: 1));
    final gone = apps.stores.history.workouts.single;
    await apps.stores.history.delete(gone.id);
    await apps.backup.saveNow();

    final days = await apps.backup.days();
    expect(days, hasLength(2));
    expect(days.first.savedAt.isAfter(days.last.savedAt), isTrue);
    final (:result, :backup) = await apps.backup.openDay(days.last);
    expect(result, BackupResult.done);
    expect(backup!.contents.onlyInBackup, 1);
    expect(backup.contents.savedAt, days.last.savedAt);
    await backup.add();
    await backup.close();
    expect(apps.workouts, ['Push']);
    expect(apps.planned, isNotEmpty, reason: 'it is saved again');

    apps.problem = PlaceProblem.offline;
    await expectLater(apps.backup.days(), throwsA(isA<PlaceError>()));
    expect((await apps.backup.openDay(days.last)).result, BackupResult.failed);
  });

  appTest('what came is only shown when nothing is open', () async {
    await apps.start(apps.one);
    await apps.train('Push');
    await apps.begin();
    await apps.start(apps.two);
    await apps.join();
    await apps.train('Pull', slug: 'barbell-row');
    await apps.backup.saveNow();

    apps.isQuiet = false;
    await apps.start(apps.one);
    var isQuiet = false;
    bool ask() => isQuiet;
    apps.backup.addQuietPlace(ask);
    await apps.fire();
    expect(apps.workouts, ['Push']);
    apps.backup.becameQuiet();
    expect(apps.planned, hasLength(1));
    isQuiet = true;
    await apps.fire();
    expect(apps.workouts, ['Pull', 'Push']);
    expect(apps.planned, isEmpty, reason: 'nothing of it is new here');
    apps.backup
      ..becameQuiet()
      ..removeQuietPlace(ask);
    expect(apps.planned, isEmpty);
  });

  appTest('much that was deleted is asked about', () async {
    await apps.start(apps.one);
    await apps.train('Push');
    for (var i = 0; i < 11; i++) {
      await apps.workOut(apps.stores.plans.plans.single.id);
    }
    await apps.begin();
    for (final workout in [...apps.stores.history.workouts]) {
      await apps.stores.history.delete(workout.id);
    }
    await apps.backup.saveNow();
    final question = apps.backup.question!;
    expect((question.isHere, question.workouts), (true, 12));

    await apps.backup.answer(deletes: false);
    expect(apps.backup.question, isNull);
    expect(apps.workouts, hasLength(12));

    for (final workout in [...apps.stores.history.workouts]) {
      await apps.stores.history.delete(workout.id);
    }
    await apps.backup.saveNow();
    await apps.backup.answer(deletes: true);
    expect(apps.backup.question, isNull);
    expect(apps.workouts, isEmpty);
  });

  appTest('a phone that gives out no secrets says so', () async {
    await apps.start(apps.one);
    await apps.train('Push');
    await apps.begin();
    apps.one.secrets.isBroken = true;
    await apps.start(apps.one);
    expect(apps.backup.state, AutoBackupState.on);
    // It can work again after the phone was unlocked.
    await apps.fire();
    expect(apps.backup.issue, isNull);
    expect(apps.planned, [StoredAutoBackup.between]);
    apps.one.secrets.isBroken = false;
    await apps.train('Pull', slug: 'barbell-row');
    await apps.fire();
    expect(apps.backup.hasUnsaved, isFalse);

    apps.one.secrets.isBroken = true;
    await apps.start(apps.one);
    await apps.backup.saveNow();
    expect(apps.backup.issue, AutoBackupIssue.noSecrets);
  });

  appTest('a run that was ended in the middle goes on later', () async {
    await apps.start(apps.one);
    await apps.train('Push');
    await apps.begin();
    await apps.train('Pull', slug: 'barbell-row');
    apps.isQuiet = false;
    var isEnded = false;
    bool end() {
      if (!isEnded) unawaited(apps.backup.rest(() async {}));
      return isEnded = true;
    }

    final files = apps.files;
    apps.backup.addQuietPlace(end);
    await apps.backup.saveNow();
    expect(isEnded, isTrue);
    expect(apps.files, files);
    expect(apps.planned, [StoredAutoBackup.between]);
    await apps.fire();
    expect(apps.files, hasLength(files.length + 1));
    expect(apps.planned, isEmpty);
  });

  appTest('a workout that is going on is never touched', () async {
    await apps.start(apps.one);
    await apps.train('Push');
    await apps.begin();
    await apps.start(apps.two);
    await apps.train('Pull', slug: 'barbell-row');
    await apps.join();
    await apps.stores.session.start(apps.stores.plans.plans.first);
    expect(await apps.backup.goBack(mayLose: true), GoBackEnd.running);
    expect(apps.workouts, ['Pull', 'Push']);
    expect(apps.stores.session.current, isNotNull);
    expect(apps.backup.state, AutoBackupState.on);
  });

  appTest('deleting all data leaves nothing of it', () async {
    await apps.start(apps.one);
    await apps.train('Push');
    await apps.begin();
    await apps.start(apps.two);
    await apps.train('Pull', slug: 'barbell-row');
    await apps.join();
    await apps.stores.debug!.clearAll();
    expect(apps.backup.state, AutoBackupState.off);
    expect(apps.backup.remembers, isFalse);
    expect(apps.two.secrets.values, isEmpty);
    expect(await SyncStore.exists(await DatabaseHelper().database), isFalse);
    expect([
      for (final file in apps.two.documents.listSync()) file.path,
    ], isNot(contains(contains('before-sync'))));
    await apps.start(apps.two);
    await apps.backup.look();
    expect(apps.backup.state, AutoBackupState.off);
  });
}

/// When each part was changed.
Future<Map<Object?, Object?>> _stamps() async {
  final db = await DatabaseHelper().database;
  final rows = await db.query('SyncPart');
  return {for (final row in rows) row['key']: row['stamp']};
}
