import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/app/app_shell.dart';
import 'package:zenith/domain/appearance.dart';
import 'package:zenith/domain/auto_backup.dart';
import 'package:zenith/features/profile/auto_backup_page.dart';

import '../../helpers/redesign_checks.dart';
import 'auto_backup_harness.dart';
import 'profile_harness.dart';

const _trial = 'This is a trial. Save a backup yourself now and then.';

void main() {
  testWidgets('off it says what it does and that it is a trial', (
    tester,
  ) async {
    await pumpAutoBackup(tester);
    expect(find.text('Set up'), findsOneWidget);
    expect(find.text(_trial), findsOneWidget);
    expect(find.text('More'), findsNothing);
  });

  testWidgets('turned off it can forget where it was', (tester) async {
    final backup = await pumpAutoBackup(tester, having: on);
    await press(tester, 'Turn off');
    expect(find.text('Automatic backup is off'), findsOneWidget);
    expect(find.textContaining('It was on before.'), findsOneWidget);
    await press(tester, 'Forget where it was');
    expect(backup.calls, ['turnOff', 'forget']);
    expect(find.textContaining('It was on before.'), findsNothing);
    await passNote(tester);
  });

  testWidgets('on it shows how it is', (tester) async {
    final backup = await pumpAutoBackup(tester, having: on);
    expect(find.text('Saved today at 18:00'), findsNWidgets(2));
    expect(find.text('Saved yesterday at 07:05'), findsOneWidget);
    expect(find.text('cloud.example'), findsOneWidget);
    expect(find.textContaining('has a password'), findsOneWidget);
    await press(tester, 'Save now');
    expect(backup.calls, ['saveNow']);

    backup.change(() => backup.isBusy = true);
    await tester.pump();
    expect(find.text('Saving'), findsOneWidget);
    backup.change(() {
      backup
        ..isBusy = false
        ..hasUnsaved = true
        ..hasPassword = false
        ..isOpen = true
        ..hasOtherData = true
        ..needsUpdate = true
        ..damaged = 2;
    });
    await tester.pump();
    expect(find.text('Not all saved yet'), findsOneWidget);
    expect(find.textContaining('has a newer version'), findsOneWidget);
    expect(find.textContaining("can't be read"), findsOneWidget);
    expect(
      find.textContaining('Whoever can open the folder can read it. The way'),
      findsOneWidget,
    );
    expect(find.textContaining('also other data'), findsOneWidget);
  });

  testWidgets('every problem says what it means', (tester) async {
    final backup = await pumpAutoBackup(tester, having: on);
    for (final issue in AutoBackupIssue.values) {
      backup.change(() => backup.issue = issue);
      await tester.pump();
      expect(
        find.textContaining(RegExp(r'^(Enter|Set) it (up )?again$')),
        issue.needsPerson ? findsOneWidget : findsNothing,
      );
      expect(
        find.text('Save now'),
        issue.needsPerson ? findsNothing : findsOneWidget,
      );
      expect(find.text('Saved today at 18:00.'), findsOneWidget);
    }
  });

  testWidgets('a folder that is another one is chosen again', (tester) async {
    final backup = await pumpAutoBackup(tester, having: on);
    backup.change(() {
      backup
        ..place = BackupPlace.folder
        ..placeName = 'Backups'
        ..isOnlyHere = true
        ..issue = AutoBackupIssue.gone;
    });
    await tester.pump();
    expect(find.text('This is not the folder from before'), findsOneWidget);
    expect(find.text('Folder'), findsOneWidget);
    expect(find.text('Backups'), findsOneWidget);
    expect(find.textContaining('on this phone only'), findsOneWidget);
    expect(find.text('Save now'), findsNothing);
    expect(find.textContaining('server'), findsNothing);
    backup.answered = ServerReached([found(isKnown: true)]);
    await press(tester, 'Choose it again');
    expect(find.text('Your own server'), findsNothing, reason: 'one place');
    await press(tester, 'iCloud Drive or another folder');
    expect(backup.calls, ['choose folder', 'keep']);
    expect(backup.issue, isNull);
    await passNote(tester);
  });

  testWidgets('a cloud without access asks to sign in again', (tester) async {
    final backup = await pumpAutoBackup(tester, having: on);
    backup.change(() {
      backup
        ..place = BackupPlace.googleDrive
        ..placeName = 'sam@a.example'
        ..issue = AutoBackupIssue.refused;
    });
    await tester.pump();
    expect(find.text('Zenith has no access to Google Drive'), findsOneWidget);
    expect(find.text('sam@a.example'), findsOneWidget);
    expect(find.textContaining('server'), findsNothing);
    backup.answered = ServerReached([found(isKnown: true)]);
    await press(tester, 'Sign in again');
    expect(find.textContaining('iCloud'), findsNothing, reason: 'one place');
    await press(tester, 'Google Drive');
    expect(backup.calls, ['choose googleDrive', 'keep']);
    expect(backup.issue, isNull);
    await passNote(tester);
  });

  testWidgets('much that was deleted is asked about', (tester) async {
    final backup = await pumpAutoBackup(
      tester,
      having: (backup) {
        on(backup);
        backup.question = const MuchDeleted(isHere: true, workouts: 12);
      },
    );
    expect(find.text('12 workouts were deleted'), findsOneWidget);
    await press(tester, 'Delete them');
    expect(backup.calls, ['answer true']);
    backup.change(
      () => backup.question = const MuchDeleted(isHere: false, workouts: 12),
    );
    await tester.pump();
    await press(tester, 'Keep them');
    expect(backup.calls.last, 'answer false');
    expect(find.text('Keep them'), findsNothing);
  });

  testWidgets('going back asks, and again if something would be lost', (
    tester,
  ) async {
    final backup = await pumpAutoBackup(tester, having: on);
    await press(tester, 'Go back to before joining');
    await press(tester, 'Cancel');
    expect(backup.calls, isEmpty);

    backup.wentBack = GoBackEnd.notSaved;
    await press(tester, 'Go back to before joining');
    await press(tester, 'Go back');
    expect(find.text('Not everything is saved'), findsOneWidget);
    expect(backup.state, AutoBackupState.on);
    await press(tester, 'Go back anyway');
    expect(backup.calls, ['goBack false', 'goBack true']);
    expect(find.text('This phone is as it was before'), findsOneWidget);
    expect(find.text('Set up'), findsOneWidget);
    await passNote(tester);

    for (final (end, text) in [
      (GoBackEnd.running, 'Finish your workout first'),
      (GoBackEnd.noCopy, 'There is no copy any more'),
      (GoBackEnd.failed, "Couldn't go back"),
    ]) {
      backup
        ..wentBack = end
        ..change(() => on(backup));
      await tester.pump();
      await press(tester, 'Go back to before joining');
      await press(tester, 'Go back');
      expect(find.text(text), findsOneWidget);
      await passNote(tester);
    }
  });

  testWidgets('after a backup was restored it can be turned off', (
    tester,
  ) async {
    final backup = await pumpAutoBackup(
      tester,
      having: (backup) {
        on(backup);
        backup.state = AutoBackupState.replaced;
      },
    );
    expect(find.textContaining('The data on cloud.example'), findsOneWidget);
    await press(tester, 'Turn off');
    expect(backup.calls, ['turnOff']);
    await passNote(tester);
  });

  testWidgets('Profile leads here, and data may appear only on top', (
    tester,
  ) async {
    final stores = sampleStores();
    await pumpZ(tester, const AppShell(), stores: stores, size: tallSize);
    await tester.pumpAndSettle();
    final backup = stores.sampleAutoBackup;
    expect(backup.isQuiet, isTrue);
    await tap(tester, 'Profile and settings');
    expect(backup.isQuiet, isFalse);
    expect(backup.moments, contains('look'));
    await scrollAndTap(tester, 'Automatic backup');
    expect(find.byType(AutoBackupPage), findsOneWidget);
    expect(backup.isQuiet, isTrue);
    await press(tester, 'Set up');
    expect(backup.isQuiet, isFalse);
  });

  group('everything fits and is read out:', () {
    final states = <String, void Function(dynamic)>{
      'off': (_) {},
      'on': (backup) => on(backup),
      'question': (backup) {
        on(backup);
        backup
          ..question = const MuchDeleted(isHere: true, workouts: 12, plans: 3)
          ..issue = AutoBackupIssue.strange
          ..damaged = 1
          ..needsUpdate = true;
      },
      'replaced': (backup) {
        on(backup);
        backup.state = AutoBackupState.replaced;
      },
    };
    for (final MapEntry(key: name, value: having) in states.entries) {
      testWidgets(name, (tester) async {
        for (final appearance in [Appearance.light, Appearance.dark]) {
          for (final (size, textScale) in [
            (const Size(320, 640), 1.0),
            (const Size(320, 640), 2.0),
            (const Size(360, 780), 2.0),
          ]) {
            final stores = sampleStores();
            await stores.phone!.chooseAppearance(appearance);
            await pumpAutoBackup(
              tester,
              stores: stores,
              having: having,
              size: size,
              textScale: textScale,
              calm: true,
            );
            expect(tester.takeException(), isNull);
            expect(tester.hasRunningAnimations, isFalse);
            await tester.drag(
              find.byType(Scrollable).first,
              const Offset(0, -2000),
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
            await expectAccessibleTargets(tester);
            final semantics = tester.ensureSemantics();
            await expectLater(tester, meetsGuideline(textContrastGuideline));
            semantics.dispose();
          }
        }
      });
    }

    testWidgets('the sheets', (tester) async {
      for (final textScale in [1.0, 2.0]) {
        final backup = await pumpAutoBackup(
          tester,
          having: (backup) => backup.places = BackupPlace.values,
          size: const Size(320, 640),
          textScale: textScale,
          calm: true,
        );
        backup
          ..answered = const ServerReached([])
          ..state = AutoBackupState.off;
        Future<void> check() async {
          expect(tester.takeException(), isNull);
          expect(tester.hasRunningAnimations, isFalse);
          await expectAccessibleTargets(tester);
        }

        await press(tester, 'Set up');
        await check();
        await press(tester, 'iCloud Drive or another folder');
        await check();
        await press(tester, 'Cancel');
        backup.places = [BackupPlace.server];
        await press(tester, 'Set up');
        await check();
        await type(tester, ['cloud.example', 'sam', 'pass']);
        await press(tester, 'Connect');
        await check();
        await press(tester, 'Choose a password');
        await check();
        await type(tester, ['correct horse', 'correct horse']);
        await press(tester, 'Go on');
        await check();
        await press(tester, 'Cancel');
        backup
          ..answered = ServerReached([found(needsPassword: true), found()])
          ..preview = samplePreview;
        await connect(tester);
        await check();
        await press(tester, 'Data 1');
        await check();
        await type(tester, ['correct horse']);
        await press(tester, 'Open');
        await check();
        await press(tester, 'Cancel');
      }
    });
  });
}
