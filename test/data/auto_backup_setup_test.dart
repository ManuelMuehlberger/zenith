import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:logging/logging.dart';
import 'package:zenith/domain/auto_backup.dart';
import 'package:zenith/domain/plan.dart';
import 'package:zenith/domain/stores.dart';
import 'package:zenith/services/database_helper.dart';
import 'package:zenith/services/sync/place.dart';
import 'package:zenith/services/sync/sync_store.dart';
import 'package:zenith/services/sync/sync_worker.dart';

import '../services/sync/dav_server.dart';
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
    expect(apps.backup.server, '127.0.0.1');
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
