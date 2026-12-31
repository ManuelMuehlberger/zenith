import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/dev/sample_auto_backup.dart';
import 'package:zenith/domain/auto_backup.dart';
import 'package:zenith/domain/backup_contents.dart';

import 'auto_backup_harness.dart';
import 'profile_harness.dart';

void main() {
  testWidgets('new data gets a password and a recovery key', (tester) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String;
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    final backup = await pumpAutoBackup(tester);
    await connect(tester);
    await press(tester, 'Choose a password');
    await type(tester, ['correct horse', 'correct horse']);
    await press(tester, 'Go on');
    await press(tester, 'Copy');
    expect(copied, startsWith('AAAA BBBB'));
    expect(find.text('Copied'), findsOneWidget);
    expect(backup.state, AutoBackupState.off);
    await press(tester, 'I wrote it down');
    expect(backup.calls.last, 'begin');
    expect(find.text('Saved today at 18:00'), findsWidgets);
    expect(find.text('Automatic backup is on'), findsOneWidget);
    await passNote(tester);
  });

  testWidgets('new data can do without a password', (tester) async {
    final backup = await pumpAutoBackup(tester);
    await connect(tester);
    await press(tester, 'Without a password');
    expect(backup.calls.skip(1), ['begin']);
    expect(find.textContaining('has no password'), findsOneWidget);
    await passNote(tester);
  });

  testWidgets('any sheet can be left, and then nothing has happened', (
    tester,
  ) async {
    final backup = await pumpAutoBackup(tester);
    await press(tester, 'Set up');
    await press(tester, 'Cancel');
    await connect(tester);
    await press(tester, 'Cancel');
    await connect(tester);
    await press(tester, 'Choose a password');
    await press(tester, 'Cancel');
    await connect(tester);
    await press(tester, 'Choose a password');
    await type(tester, ['correct horse', 'correct horse']);
    await press(tester, 'Go on');
    await press(tester, 'Cancel');
    backup
      ..answered = ServerReached([found()])
      ..preview = samplePreview;
    await connect(tester);
    await press(tester, 'Cancel');
    expect(backup.state, AutoBackupState.off);
    expect(backup.calls, isNot(contains('begin')));
    expect(backup.calls, isNot(contains(startsWith('join'))));
    expect(find.text('Set up'), findsOneWidget);
  });

  testWidgets('joining says first what it does', (tester) async {
    final backup = await pumpAutoBackup(tester);
    backup
      ..answered = ServerReached([found()])
      ..preview = samplePreview;
    await connect(tester);
    expect(find.text('From iPhone'), findsOneWidget);
    expect(find.text('214 workouts come to this phone'), findsOneWidget);
    expect(
      find.text(
        'From this phone 12 workouts, 1 workout to start and 5 body weights go '
        'to the server.',
      ),
      findsOneWidget,
    );
    expect(
      find.text(
        'Not the same on both: 2 workouts, the workout to start Legs and your '
        'settings. The server counts there.',
      ),
      findsOneWidget,
    );
    expect(
      find.text('What this phone has now is kept, so you can go back.'),
      findsOneWidget,
    );
    expect(backup.state, AutoBackupState.off);

    // Something was logged meanwhile.
    backup.ends.add(JoinEnd.changed);
    await press(tester, 'Put together');
    expect(
      find.text('Something changed on this phone meanwhile'),
      findsOneWidget,
    );
    await press(tester, 'Put together');
    expect(backup.calls.skip(1), [
      'preview theirs',
      'join false null',
      'join false null',
    ]);
    expect(backup.state, AutoBackupState.on);
    await passNote(tester);
  });

  testWidgets('a join that deletes a lot asks first', (tester) async {
    final backup = await pumpAutoBackup(tester);
    backup
      ..answered = ServerReached([found()])
      ..joinQuestion = const MuchDeleted(isHere: false, workouts: 12)
      ..ends.add(JoinEnd.asks);
    await connect(tester);
    await press(tester, 'Put together');
    expect(find.text('12 workouts were deleted'), findsOneWidget);
    await press(tester, 'Keep them');
    expect(backup.calls.last, 'join false false');
    expect(backup.state, AutoBackupState.on);
    await passNote(tester);
  });

  testWidgets('an empty phone only gets', (tester) async {
    final backup = await pumpAutoBackup(tester);
    backup
      ..answered = ServerReached([found()])
      ..preview = const JoinPreview(
        contents: BackupContents(onlyOnPhone: 1, isPhoneEmpty: true),
        hasPassword: true,
      );
    await connect(tester);
    expect(find.text('1 workout comes to this phone'), findsOneWidget);
    expect(find.textContaining('is kept'), findsNothing);
    await press(tester, 'Get it');
    expect(backup.state, AutoBackupState.on);
    await passNote(tester);
  });

  testWidgets('with several data the person chooses', (tester) async {
    final backup = await pumpAutoBackup(tester);
    backup.answered = ServerReached([found(), found(id: 'other')]);
    await connect(tester);
    expect(
      find.text('2 phones, last saved yesterday at 07:05'),
      findsNWidgets(2),
    );
    await press(tester, 'Data 2');
    expect(backup.calls.last, 'preview other');
    await press(tester, 'Cancel');

    // What this phone saved before needs no choice, and just goes on.
    backup.answered = ServerReached([found(), found(id: 'own', isKnown: true)]);
    await connect(tester);
    expect(backup.calls.last, 'goOn own');
    await passNote(tester);
  });

  testWidgets('what went wrong is said', (tester) async {
    final backup = await pumpAutoBackup(tester);
    backup
      ..answered = ServerReached([found()])
      ..setUpIssue = AutoBackupIssue.full;
    for (final (end, title) in [
      (JoinEnd.noCopy, "This phone can't copy its data"),
      (JoinEnd.running, 'Finish your workout first'),
      (JoinEnd.server, 'The server is full'),
      (JoinEnd.tooNew, 'Update Zenith first'),
      (JoinEnd.damaged, "The data on the server can't be read"),
      (JoinEnd.failed, "That didn't work"),
    ]) {
      backup.ends.add(end);
      await connect(tester);
      await press(tester, 'Put together');
      expect(find.text(title), findsOneWidget);
      await press(tester, 'Done');
    }
    backup.previewEnd = JoinEnd.damaged;
    await connect(tester);
    expect(find.text("The data on the server can't be read"), findsOneWidget);
    await press(tester, 'Done');
    expect(backup.state, AutoBackupState.off);
  });

  group('with more than one place', () {
    Future<SampleAutoBackup> pump(WidgetTester tester) => pumpAutoBackup(
      tester,
      having: (backup) =>
          backup.places = [BackupPlace.folder, BackupPlace.server],
    );

    testWidgets('the first question is where to save', (tester) async {
      final backup = await pump(tester);
      await press(tester, 'Set up');
      expect(find.text('Where to save?'), findsOneWidget);
      expect(find.text('Address'), findsNothing);
      await press(tester, 'Your own server');
      await type(tester, ['cloud.example', 'sam', 'pass']);
      await press(tester, 'Connect');
      expect(find.text('Protect your data?'), findsOneWidget);
      await press(tester, 'Cancel');

      await press(tester, 'Set up');
      await press(tester, 'iCloud Drive or another folder');
      expect(find.text('Nothing is saved there yet'), findsOneWidget);
      await press(tester, 'Cancel');
      expect(backup.calls.last, 'choose folder');
      await press(tester, 'Set up');
      await press(tester, 'iCloud Drive or another folder');
      await press(tester, 'Start here');
      await press(tester, 'Without a password');
      expect(backup.calls.last, 'begin');
      expect(find.text('Folder'), findsOneWidget);
      expect(find.text('Backups'), findsOneWidget);
      await passNote(tester);
    });

    testWidgets('it asks until a place can be used', (tester) async {
      final backup = await pump(tester);
      backup.isPicked = false;
      await press(tester, 'Set up');
      await press(tester, 'iCloud Drive or another folder');
      expect(find.text('Where to save?'), findsOneWidget);
      backup
        ..isPicked = true
        ..answered = const ServerFailed(AutoBackupIssue.offline);
      await press(tester, 'iCloud Drive or another folder');
      expect(find.text('No connection to the folder.'), findsOneWidget);
      backup
        ..answered = ServerReached([found()])
        ..preview = samplePreview;
      await press(tester, 'iCloud Drive or another folder');
      expect(find.textContaining('go to the folder.'), findsOneWidget);
      await press(tester, 'Put together');
      expect(backup.place, BackupPlace.folder);
      await passNote(tester);
    });
  });

  group('while it is on', () {
    testWidgets('only the password of the data can be missing', (tester) async {
      final backup = await pumpAutoBackup(
        tester,
        having: (backup) {
          on(backup);
          backup.issue = AutoBackupIssue.locked;
        },
      );
      backup.answered = ServerReached([
        found(needsPassword: true, isKnown: true),
      ]);
      await press(tester, 'Enter it again');
      await type(tester, ['correct horse']);
      await press(tester, 'Open');
      expect(backup.calls, ['connectAgain', 'unlock theirs', 'keep']);
      await passNote(tester);
    });

    testWidgets('the login can be entered again', (tester) async {
      final backup = await pumpAutoBackup(
        tester,
        having: (backup) {
          on(backup);
          backup.issue = AutoBackupIssue.refused;
        },
      );
      backup.answered = ServerReached([
        found(needsPassword: true, isKnown: true),
      ]);
      await press(tester, 'Enter it again');
      expect(find.text('sam'), findsOneWidget, reason: 'from last time');
      await type(tester, ['cloud.example', 'sam', 'new']);
      await press(tester, 'Connect');
      await type(tester, ['correct horse']);
      await press(tester, 'Open');
      expect(backup.calls.last, 'keep');
      expect(backup.issue, isNull);
      await passNote(tester);
    });

    testWidgets('it can move to an empty server but not into other data', (
      tester,
    ) async {
      final backup = await pumpAutoBackup(tester, having: on);
      backup.answered = ServerReached([found()]);
      await press(tester, 'Server');
      await type(tester, ['b.example', 'sam', 'pass']);
      await press(tester, 'Connect');
      expect(find.text('There is other data on the server'), findsOneWidget);
      await press(tester, 'Done');

      backup.answered = const ServerReached([]);
      await press(tester, 'Server');
      await type(tester, ['b.example', 'sam', 'pass']);
      await press(tester, 'Connect');
      expect(find.text('Nothing is saved there yet'), findsOneWidget);
      await press(tester, 'Cancel');
      expect(backup.calls.last, startsWith('connect'));
      await press(tester, 'Server');
      await type(tester, ['b.example', 'sam', 'pass']);
      await press(tester, 'Connect');
      await press(tester, 'Save there');
      expect(backup.calls.last, 'keep');
      await passNote(tester);
    });
  });

  group('after a backup was restored', () {
    testWidgets('both are put together without typing', (tester) async {
      final backup = await pumpAutoBackup(
        tester,
        having: (backup) {
          on(backup);
          backup.state = AutoBackupState.replaced;
        },
      );
      backup
        ..answered = ServerReached([found()])
        ..preview = samplePreview;
      await press(tester, 'Put both together');
      await press(tester, 'Put together');
      expect(backup.calls, [
        'connectAgain',
        'preview theirs',
        'join false null',
      ]);
      await passNote(tester);
    });

    testWidgets('the backup counts everywhere only after a warning', (
      tester,
    ) async {
      final backup = await pumpAutoBackup(
        tester,
        having: (backup) {
          on(backup);
          backup.state = AutoBackupState.replaced;
        },
      );
      backup
        ..answered = ServerReached([found()])
        ..preview = samplePreview;
      await press(tester, 'Use the backup everywhere');
      expect(
        find.text('214 workouts are only on the server. They are deleted.'),
        findsOneWidget,
      );
      await press(tester, 'Use it everywhere');
      expect(backup.calls.last, 'join true null');
      await passNote(tester);
    });

    testWidgets('a login that is refused can be typed again', (tester) async {
      final backup = await pumpAutoBackup(
        tester,
        having: (backup) {
          on(backup);
          backup.state = AutoBackupState.replaced;
        },
      );
      backup.answered = const ServerFailed(AutoBackupIssue.refused);
      await press(tester, 'Put both together');
      expect(find.text('Your server'), findsOneWidget);
      expect(find.text('Wrong name or password.'), findsOneWidget);
    });
  });
}
