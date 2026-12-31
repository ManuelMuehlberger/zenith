import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:logging/logging.dart';
import 'package:zenith/domain/auto_backup.dart';
import 'package:zenith/domain/plan.dart';
import 'package:zenith/domain/stores.dart';
import 'package:zenith/services/database_helper.dart';
import 'package:zenith/services/sync/cloud_app.dart';
import 'package:zenith/services/sync/cloud_sign_in.dart';
import 'package:zenith/services/sync/place.dart';
import 'package:zenith/services/sync/sync_store.dart';
import 'package:zenith/services/sync/sync_worker.dart';

import '../services/sync/cloud_server.dart';
import '../services/sync/dav_server.dart';
import '../services/sync/fake_sign_in.dart';
import '../services/sync/google_server.dart';
import '../services/sync/microsoft_server.dart';
import 'two_apps.dart';

void main() {
  final apps = TwoApps();
  setUp(apps.setUp);
  tearDown(apps.tearDown);

  void appTest(String name, Future<void> Function() body) =>
      test(name, () => apps.run(body));

  /// Nothing of the sync is on this phone.
  Future<void> expectNothing(AppPhone phone) async {
    expect(apps.backup.state, AutoBackupState.off);
    expect(phone.secrets.values, isEmpty);
    expect(await SyncStore.exists(await DatabaseHelper().database), isFalse);
  }

  appTest(
    'an address that cannot be used is said before it is called',
    () async {
      await apps.start(apps.one);
      final setUp = apps.backup.setUp();
      Future<ServerAnswer> connect(String address, {bool isNearFine = false}) =>
          setUp.connect(
            address: address,
            name: 'sam',
            password: 'pass',
            isNearFine: isNearFine,
          );
      expect(await connect('not an address'), isA<AddressUnreadable>());
      expect(
        await connect('https://sam:pass@a.example'),
        isA<AddressUnreadable>(),
      );
      expect(await connect('http://cloud.example'), isA<AddressNotSafe>());
      expect(
        await connect('http://cloud.example', isNearFine: true),
        isA<AddressNotSafe>(),
      );
      expect(await connect('http://nas.local'), isA<AddressIsOpen>());
      expect(
        await connect('http://nas.local', isNearFine: true),
        isA<ServerReached>(),
      );
      for (final (problem, issue) in [
        (PlaceProblem.offline, AutoBackupIssue.offline),
        (PlaceProblem.refused, AutoBackupIssue.refused),
        (PlaceProblem.unsupported, AutoBackupIssue.unsupported),
        (PlaceProblem.full, AutoBackupIssue.full),
        (PlaceProblem.gone, AutoBackupIssue.gone),
        (PlaceProblem.notSafe, AutoBackupIssue.notSafe),
        (PlaceProblem.strange, AutoBackupIssue.strange),
      ]) {
        apps.problem = problem;
        final answer = await connect('https://a.example') as ServerFailed;
        expect(answer.issue, issue);
      }
      await expectNothing(apps.one);
    },
  );

  appTest(
    'data with a password opens with it or with the recovery key',
    () async {
      await apps.start(apps.one);
      await apps.train('Push');
      final first = apps.backup.setUp();
      await apps.connect(first);
      final recovery = await first.protect('correct horse');
      expect(await first.begin(), JoinEnd.done);
      expect(apps.backup.hasPassword, isTrue);

      await apps.start(apps.two);
      final setUp = apps.backup.setUp();
      final data = (await apps.connect(setUp)).data.single;
      expect((data.needsPassword, data.isKnown, data.phones), (true, false, 1));
      expect(await setUp.unlock(data, 'correct hose'), UnlockEnd.wrong);
      expect((await setUp.preview(data)).end, JoinEnd.damaged);
      expect(await setUp.unlock(data, 'correct horse'), UnlockEnd.open);
      expect(await setUp.unlock(data, recovery), UnlockEnd.open);
      final (:preview, end: _) = await setUp.preview(data);
      expect(preview!.hasPassword, isTrue);
      await expectNothing(apps.two);

      apps.problem = PlaceProblem.offline;
      final late = apps.backup.setUp();
      apps.problem = null;
      final again = (await apps.connect(late)).data.single;
      for (final file in apps.server.listSync()) {
        (file as File).writeAsBytesSync([1, 2, 3]);
      }
      expect(await late.unlock(again, 'correct horse'), UnlockEnd.damaged);
      await expectNothing(apps.two);
    },
  );

  appTest('it goes on without asking for the password again', () async {
    await apps.start(apps.one);
    await apps.train('Push');
    await apps.stores.backup.save();
    await apps.begin(password: 'correct horse');
    await apps.stores.backup.restore();
    // The key is still there after a backup, but not after turning it off.
    var setUp = apps.backup.setUp();
    var data = (await setUp.connectAgain() as ServerReached).data.single;
    expect(data.needsPassword, isFalse);
    await setUp.preview(data);
    expect(await setUp.join(), JoinEnd.done);

    await apps.backup.turnOff();
    setUp = apps.backup.setUp();
    data = (await apps.connect(setUp)).data.single;
    expect((data.needsPassword, data.isKnown), (true, true));
    expect(await setUp.unlock(data, 'correct horse'), UnlockEnd.open);
    expect(await setUp.goOn(data), JoinEnd.done);
    expect(apps.backup.issue, isNull);
  });

  appTest('what cannot be done says why, and changes nothing', () async {
    await apps.start(apps.one);
    await apps.train('Push');
    await apps.begin();

    // The first page of the app is still open.
    await apps.start(apps.two);
    final setUp = apps.backup.setUp();
    final data = (await apps.connect(setUp)).data.single;
    await setUp.preview(data);
    await apps.train('Pull', slug: 'barbell-row');
    expect(await setUp.join(), JoinEnd.changed);
    expect(setUp.changed!.contents.onlyInBackup, 1);
    await expectNothing(apps.two);

    await apps.stores.session.start(apps.stores.plans.plans.single);
    expect(await setUp.join(), JoinEnd.running);
    await expectNothing(apps.two);
    await apps.stores.session.discard();
    expect(await setUp.join(), JoinEnd.done);
    expect(apps.workouts, ['Pull', 'Push']);
  });

  appTest('nothing is set up during a workout', () async {
    await apps.start(apps.one);
    await apps.train('Push');
    final setUp = apps.backup.setUp();
    await apps.connect(setUp);
    await apps.stores.session.start(apps.stores.plans.plans.single);
    expect(await setUp.begin(), JoinEnd.running);
    await expectNothing(apps.one);
    expect(apps.files, isEmpty);
  });

  appTest(
    'a server that fails in the last step leaves the phone as it was',
    () async {
      await apps.start(apps.one);
      await apps.train('Push');
      await apps.begin();
      await apps.start(apps.two);
      await apps.train('Pull', slug: 'barbell-row');
      final setUp = apps.backup.setUp();
      final data = (await apps.connect(setUp)).data.single;
      await setUp.preview(data);
      apps.server.renameSync('${apps.server.path}2');
      expect(await setUp.join(), JoinEnd.server);
      expect(setUp.issue, AutoBackupIssue.gone);
      expect((await setUp.preview(data)).end, JoinEnd.server);
      await expectNothing(apps.two);
      expect(apps.workouts, ['Pull']);
    },
  );

  appTest('a join that empties a lot asks first', () async {
    await apps.start(apps.one);
    await apps.train('Push');
    for (var i = 0; i < 11; i++) {
      await apps.workOut(apps.stores.plans.plans.single.id);
    }
    await apps.stores.backup.save();
    await (await DatabaseHelper().database).delete('WorkoutSet');
    await apps.begin();

    await apps.start(apps.two);
    await apps.stores.backup.restore();
    final setUp = apps.backup.setUp();
    final data = (await apps.connect(setUp)).data.single;
    await setUp.preview(data);
    expect(await setUp.join(), JoinEnd.asks);
    expect(setUp.question!.workouts, 12);
    await expectNothing(apps.two);
    expect(await setUp.join(deletes: false), JoinEnd.done);
    final sets = await (await DatabaseHelper().database).query('WorkoutSet');
    expect(sets.where((row) => row['actualWeight'] != null), hasLength(12));
  });

  group('in a picked folder', () {
    Future<ServerAnswer?> choose(AutoBackupSetup setUp) =>
        setUp.choose(BackupPlace.folder);

    Future<void> beginInFolder() async {
      final setUp = apps.backup.setUp();
      expect((await choose(setUp) as ServerReached).data, isEmpty);
      expect(await setUp.begin(), JoinEnd.done);
    }

    appTest('two phones have the same', () async {
      await apps.start(apps.one);
      expect(apps.backup.setUp().places, [
        BackupPlace.folder,
        BackupPlace.server,
      ]);
      await apps.train('Push');
      await beginInFolder();
      expect(apps.backup.place, BackupPlace.folder);
      expect(apps.backup.placeName, 'Backups');
      expect(apps.backup.isOnlyHere, isFalse);

      await apps.start(apps.two);
      await apps.train('Pull', slug: 'barbell-row');
      final setUp = apps.backup.setUp();
      apps.two.folders.isPicked = false;
      expect(await choose(setUp), isNull);
      apps.two.folders.isPicked = true;
      final data = (await choose(setUp) as ServerReached).data.single;
      await setUp.preview(data);
      expect(await setUp.join(), JoinEnd.done);
      expect(apps.workouts, ['Pull', 'Push']);

      await apps.start(apps.one);
      await apps.backup.saveNow();
      expect(apps.workouts, ['Pull', 'Push']);
    });

    appTest('a phone without a network finds no empty folder', () async {
      await apps.start(apps.one);
      apps.one.folders.problem = PlaceProblem.offline;
      final answer = await choose(apps.backup.setUp()) as ServerFailed;
      expect(answer.issue, AutoBackupIssue.offline);
      await expectNothing(apps.one);
      expect(apps.files, isEmpty);
    });

    appTest('another account stops it, and nothing is sent there', () async {
      await apps.start(apps.one);
      await apps.train('Push');
      await beginInFolder();
      final files = apps.files;

      // The same folder name in an account with nothing in it.
      final other = Directory('${apps.sandbox.path}/other')..createSync();
      apps.one.folders.cloud = other;
      await apps.workOut(apps.stores.plans.plans.single.id);
      await apps.backup.saveNow();
      expect(apps.backup.issue, AutoBackupIssue.gone);
      expect(other.listSync(), isEmpty);
      expect(apps.workouts, ['Push', 'Push']);

      // Back in the account from before it goes on, with what was done since.
      apps.one.folders.cloud = apps.server;
      await apps.backup.saveNow();
      expect(apps.backup.issue, isNull);
      expect(apps.backup.hasUnsaved, isFalse);
      expect(apps.files, containsAll(files));
      expect(apps.files, hasLength(files.length + 1));
    });

    appTest('files that have not arrived are not sent again', () async {
      await apps.start(apps.one);
      await apps.train('Push');
      await beginInFolder();
      final files = apps.files;
      apps.one.folders.hidden.addAll(files);
      await apps.backup.saveNow();
      expect(apps.backup.issue, AutoBackupIssue.gone);
      expect(apps.files, files);
      apps.one.folders
        ..hidden.clear()
        ..notDownloaded.addAll(files);
      await apps.backup.saveNow();
      expect(apps.backup.issue, isNull);
      expect(apps.files, files);
    });

    appTest('a full or signed out cloud loses nothing', () async {
      await apps.start(apps.one);
      await apps.train('Push');
      await beginInFolder();
      final files = apps.files;
      for (final (problem, issue) in [
        (PlaceProblem.full, AutoBackupIssue.full),
        (PlaceProblem.offline, AutoBackupIssue.offline),
        (PlaceProblem.refused, AutoBackupIssue.refused),
      ]) {
        apps.one.folders.writeProblem = problem;
        await apps.workOut(apps.stores.plans.plans.single.id);
        await apps.backup.saveNow();
        expect(apps.backup.issue, issue);
        expect(apps.backup.hasUnsaved, isTrue);
        expect(apps.files, files);
      }
      apps.one.folders.writeProblem = null;
      await apps.backup.saveNow();
      expect(apps.backup.issue, isNull);
      expect(apps.backup.hasUnsaved, isFalse);
    });

    appTest('a new bookmark is kept', () async {
      await apps.start(apps.one);
      await beginInFolder();
      apps.one.folders.isStale = true;
      await apps.backup.saveNow();
      expect(apps.one.secrets.values['login'], contains('bookmark 2'));
      await apps.start(apps.one);
      await apps.backup.saveNow();
      expect(apps.backup.issue, isNull);
    });

    appTest('it can move from a server to a folder', () async {
      await apps.start(apps.one);
      await apps.train('Push');
      await apps.begin();
      apps.one.folders.cloud = Directory('${apps.sandbox.path}/cloud')
        ..createSync();
      final setUp = apps.backup.setUp();
      expect(setUp.before, isNotNull);
      expect((await choose(setUp) as ServerReached).data, isEmpty);
      expect(await setUp.keep(), JoinEnd.done);
      expect(apps.backup.place, BackupPlace.folder);
      expect(apps.backup.setUp().before, isNull);
      expect(apps.one.folders.cloud.listSync(), hasLength(2));
    });
  });

  group('in Google Drive', () {
    late GoogleServer server;
    late FakePage page;
    late FakeGoogle phone;

    /// The first phone is an iPhone, the second one an Android phone.
    setUp(() async {
      server = GoogleServer();
      await server.start();
      addTearDown(server.stop);
      page = FakePage(server);
      phone = FakeGoogle(server);
      final clouds = CloudApps(google: server.app);
      apps.one.clouds = CloudSignIn(apps: clouds, page: page);
      apps.two.clouds = CloudSignIn(apps: clouds, google: phone);
    });

    Future<ServerAnswer?> choose(AutoBackupSetup setUp) =>
        setUp.choose(BackupPlace.googleDrive);

    Future<void> beginInDrive() async {
      final setUp = apps.backup.setUp();
      expect((await choose(setUp) as ServerReached).data, isEmpty);
      expect(await setUp.begin(), JoinEnd.done);
    }

    List<String> files() => [for (final file in server.files) file.name];

    appTest('an iPhone and an Android phone have the same', () async {
      await apps.start(apps.one);
      expect(apps.backup.setUp().places, [
        BackupPlace.folder,
        BackupPlace.googleDrive,
        BackupPlace.server,
      ]);
      await apps.train('Push');
      page.isClosed = true;
      expect(await choose(apps.backup.setUp()), isNull);
      await expectNothing(apps.one);
      expect(server.items, isEmpty);
      page.isClosed = false;
      await beginInDrive();
      expect(apps.backup.place, BackupPlace.googleDrive);
      expect(apps.backup.placeName, 'sam@a.example');
      expect((apps.backup.isOpen, apps.backup.isOnlyHere), (false, false));

      await apps.start(apps.two);
      await apps.train('Pull', slug: 'barbell-row');
      final setUp = apps.backup.setUp();
      final data = (await choose(setUp) as ServerReached).data.single;
      await setUp.preview(data);
      expect(await setUp.join(), JoinEnd.done);
      expect(apps.workouts, ['Pull', 'Push']);
      // Nothing that opens the account is with the app there.
      expect('${apps.two.secrets.values}', isNot(contains('refresh-')));

      await apps.start(apps.one);
      await apps.backup.saveNow();
      expect(apps.workouts, ['Pull', 'Push']);
      expect(server.folders, hasLength(1));
    });

    for (final isIPhone in [true, false]) {
      AppPhone mine() => isIPhone ? apps.one : apps.two;
      final name = isIPhone ? 'an iPhone' : 'an Android phone';

      appTest('access that is taken away stops $name', () async {
        await apps.start(mine());
        await apps.train('Push');
        await beginInDrive();
        final before = files();
        server.revoke();
        await apps.workOut(apps.stores.plans.plans.single.id);
        await apps.backup.saveNow();
        expect(apps.backup.issue, AutoBackupIssue.refused);
        expect(apps.backup.hasUnsaved, isTrue);
        expect(files(), before);

        // Nothing is tried by itself after that.
        final asked = server.requests.length;
        await apps.start(mine());
        await apps.fire();
        expect(server.requests, hasLength(asked));
        expect(apps.backup.issue, AutoBackupIssue.refused);

        final setUp = apps.backup.setUp();
        final data = (await choose(setUp) as ServerReached).data.single;
        expect(data.isKnown, isTrue);
        expect(await setUp.keep(), JoinEnd.done);
        expect(apps.backup.issue, isNull);
        expect(apps.backup.hasUnsaved, isFalse);
        expect(files(), containsAll(before));
      });

      appTest('another account is never taken for the one from before by '
          '$name', () async {
        await apps.start(mine());
        await apps.train('Push');
        await beginInDrive();
        final before = {...server.items};

        server
          ..items = {}
          ..account = 'kim@b.example';
        await apps.workOut(apps.stores.plans.plans.single.id);
        await apps.backup.saveNow();
        expect(apps.backup.issue, AutoBackupIssue.gone);
        expect(server.items, isEmpty);

        server
          ..items = {...before}
          ..account = 'sam@a.example';
        await apps.backup.saveNow();
        expect(apps.backup.issue, isNull);
        expect(files(), hasLength(before.length));
      });
    }

    appTest('a full account and a list that is behind lose nothing', () async {
      await apps.start(apps.one);
      await apps.train('Push');
      await beginInDrive();
      final before = files();
      server.isFull = true;
      await apps.workOut(apps.stores.plans.plans.single.id);
      await apps.backup.saveNow();
      expect(apps.backup.issue, AutoBackupIssue.full);
      expect(files(), before);
      server.isFull = false;
      await apps.backup.saveNow();
      expect(apps.backup.issue, isNull);

      server.unlisted.addAll(files());
      await apps.backup.saveNow();
      expect(files(), containsAll(before));
      server.unlisted.clear();
      await apps.backup.saveNow();
      expect(apps.backup.issue, isNull);
      expect(apps.workouts, ['Push', 'Push']);
    });

    appTest('a new refresh token is kept, and used by the next run', () async {
      server.isRotating = true;
      await apps.start(apps.one);
      await beginInDrive();
      for (var i = 0; i < 3; i++) {
        await apps.backup.saveNow();
        expect(apps.backup.issue, isNull);
        expect(apps.one.secrets.values['login'], contains(server.refresh));
      }
      await apps.start(apps.one);
      await apps.backup.saveNow();
      expect(apps.backup.issue, isNull);
    });

    appTest('it can move from a server to Google Drive', () async {
      await apps.start(apps.one);
      await apps.train('Push');
      await apps.begin();
      final setUp = apps.backup.setUp();
      expect((await choose(setUp) as ServerReached).data, isEmpty);
      expect(await setUp.keep(), JoinEnd.done);
      expect(apps.backup.place, BackupPlace.googleDrive);
      expect(files(), hasLength(1));
    });

    test('its tokens are only in the secrets of the phone', () async {
      final log = <String>[];
      Logger.root.level = Level.ALL;
      final heard = Logger.root.onRecord.listen((note) => log.add('$note'));
      addTearDown(heard.cancel);
      apps.isApart = true;
      await apps.start(apps.one);
      await apps.train('Push');
      await beginInDrive();
      await apps.backup.saveNow();
      await apps.stores.backup.save();
      server.revoke();
      await apps.backup.saveNow();
      expect(apps.backup.issue, AutoBackupIssue.refused);
      expect(apps.one.secrets.values['login'], contains('refresh-'));

      final path = (await DatabaseHelper().database).path;
      final written = [
        path,
        apps.picked!,
        for (final file in Directory(
          apps.one.documents.path,
        ).listSync(recursive: true))
          if (file is File) file.path,
      ].map((path) => String.fromCharCodes(File(path).readAsBytesSync()));
      final sent = server.files.map(
        (file) => String.fromCharCodes(file.content!),
      );
      for (final word in ['refresh-', 'access-', CloudServer.client]) {
        for (final text in [...log, ...written, ...sent]) {
          expect(text, isNot(contains(word)));
        }
      }
      for (final word in ['refresh-', 'access-']) {
        expect('${server.requests}', isNot(contains(word)));
      }
    });
  });

  group('in OneDrive', () {
    late MicrosoftServer server;
    setUp(() async {
      server = MicrosoftServer();
      await server.start();
      addTearDown(server.stop);
      final clouds = CloudApps(microsoft: server.app);
      for (final phone in [apps.one, apps.two]) {
        phone.clouds = CloudSignIn(apps: clouds, page: FakePage(server));
      }
    });

    Future<ServerAnswer?> choose(AutoBackupSetup setUp) =>
        setUp.choose(BackupPlace.oneDrive);

    Future<void> beginInOneDrive() async {
      final setUp = apps.backup.setUp();
      expect((await choose(setUp) as ServerReached).data, isEmpty);
      expect(await setUp.begin(), JoinEnd.done);
    }

    appTest('two phones have the same in OneDrive', () async {
      await apps.start(apps.one);
      expect(apps.backup.setUp().places, [
        BackupPlace.folder,
        BackupPlace.oneDrive,
        BackupPlace.server,
      ]);
      await apps.train('Push');
      await beginInOneDrive();
      expect(apps.backup.place, BackupPlace.oneDrive);
      expect(apps.backup.placeName, 'Sam');

      // The next one is not told who it is.
      server.owner = null;
      await apps.start(apps.two);
      await apps.train('Pull', slug: 'barbell-row');
      final setUp = apps.backup.setUp();
      final data = (await choose(setUp) as ServerReached).data.single;
      await setUp.preview(data);
      expect(await setUp.join(), JoinEnd.done);
      expect(apps.workouts, ['Pull', 'Push']);
      expect(apps.backup.placeName, isNull);
      expect(apps.two.secrets.values['login'], contains(server.refresh));
    });

    appTest('another account in OneDrive gets nothing by itself', () async {
      await apps.start(apps.one);
      await apps.train('Push');
      await beginInOneDrive();
      final before = {...server.files};
      server
        ..folder = 'F4B5!9'
        ..files = {};
      await apps.workOut(apps.stores.plans.plans.single.id);
      await apps.backup.saveNow();
      expect(apps.backup.issue, AutoBackupIssue.gone);
      expect(server.files, isEmpty);
      expect(apps.backup.hasUnsaved, isTrue);

      // Only a person moves it there.
      final setUp = apps.backup.setUp();
      expect((await choose(setUp) as ServerReached).data, isEmpty);
      server
        ..folder = 'F4B5!1'
        ..files = {...before};
      await apps.backup.saveNow();
      expect(apps.backup.issue, isNull);
      expect(server.files, hasLength(before.length + 1));
    });

    appTest('a full or closed OneDrive loses nothing', () async {
      await apps.start(apps.one);
      await apps.train('Push');
      await beginInOneDrive();
      server.isFull = true;
      await apps.workOut(apps.stores.plans.plans.single.id);
      await apps.backup.saveNow();
      expect(apps.backup.issue, AutoBackupIssue.full);
      server
        ..isFull = false
        ..revoke();
      await apps.backup.saveNow();
      expect(apps.backup.issue, AutoBackupIssue.refused);
      final setUp = apps.backup.setUp();
      final data = (await choose(setUp) as ServerReached).data.single;
      expect(data.isKnown, isTrue);
      expect(await setUp.keep(), JoinEnd.done);
      expect(apps.backup.issue, isNull);
      expect(apps.backup.hasUnsaved, isFalse);
    });
  });

  test('with a real server and an isolate, and no secret in the log', () async {
    final log = <String>[];
    Logger.root.level = Level.ALL;
    final heard = Logger.root.onRecord.listen((record) => log.add('$record'));
    addTearDown(heard.cancel);
    HttpOverrides.global = null;
    final server = await DavServer.start();
    addTearDown(server.stop);
    apps
      ..isFolder = false
      ..isApart = true;
    Future<ServerAnswer> connect(AutoBackupSetup setUp, {String? password}) =>
        setUp.connect(
          address: server.address,
          name: 'sam',
          password: password ?? 'pass wörd',
          isNearFine: true,
        );

    await apps.start(apps.one);
    await apps.train('Push');
    final started = SyncWorker.started;
    var setUp = apps.backup.setUp();
    final refused = await connect(setUp, password: 'secret-1') as ServerFailed;
    expect(refused.issue, AutoBackupIssue.refused);
    expect((await connect(setUp) as ServerReached).data, isEmpty);
    await setUp.protect('correct horse');
    expect(await setUp.begin(), JoinEnd.done);
    expect(apps.backup.isOpen, isTrue);
    expect(apps.backup.placeName, '127.0.0.1');
    expect(server.files, hasLength(1));

    await apps.start(apps.two);
    await apps.train('Pull', slug: 'barbell-row');
    setUp = apps.backup.setUp();
    final data = (await connect(setUp) as ServerReached).data.single;
    expect(await setUp.unlock(data, 'correct horse'), UnlockEnd.open);
    await setUp.preview(data);
    expect(await setUp.join(), JoinEnd.done);
    expect(apps.workouts, ['Pull', 'Push']);
    expect(SyncWorker.started, greaterThan(started));

    for (final word in ['pass wörd', 'secret-1', 'correct horse', 'c2Ft']) {
      expect(log.join('\n'), isNot(contains(word)));
      expect('${server.requests}', isNot(contains(word)));
    }
    expect(
      '${server.files.values.map(String.fromCharCodes)}',
      isNot(contains('Push')),
    );
  });

  test('logging a set does not wait for a server that hangs', () async {
    HttpOverrides.global = null;
    final server = await DavServer.start();
    addTearDown(server.stop);
    apps
      ..isFolder = false
      ..isApart = true;
    await apps.start(apps.one);
    await apps.train('Push');
    final setUp = apps.backup.setUp();
    await setUp.connect(
      address: server.address,
      name: 'sam',
      password: 'pass wörd',
      isNearFine: true,
    );
    await setUp.begin();
    await apps.stores.profile.saveBodyWeight(90);
    final asked = Completer<void>();
    server.instead = (_) {
      if (!asked.isCompleted) asked.complete();
      return Completer<bool>().future;
    };
    final run = apps.backup.saveNow();
    await asked.future;

    final watch = Stopwatch()..start();
    await apps.stores.session.start(apps.stores.plans.plans.single);
    await apps.stores.session.logSet(
      apps.stores.session.current!.exercises.first.id,
      const SetEntry.strength(reps: 8, kg: 60),
    );
    expect(watch.elapsed, lessThan(const Duration(seconds: 1)));
    await run;
    expect(watch.elapsed, lessThan(const Duration(seconds: 2)));
    expect(
      apps.stores.session.current!.exercises.first.sets.first.logged,
      isNotNull,
    );
  });
}
