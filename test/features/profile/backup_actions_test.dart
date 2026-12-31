import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/backup_contents.dart';
import 'package:zenith/domain/stores.dart';
import 'package:zenith/features/profile/backup_actions.dart';
import 'package:zenith/ui/surfaces.dart';

import '../../helpers/redesign_checks.dart';
import 'profile_harness.dart';

const _refusals = {
  BackupResult.notABackup: 'This is not a Zenith backup',
  BackupResult.tooNew: 'This backup is from a newer version',
  BackupResult.running: 'Finish your workout first',
};

const _saving = {
  ..._refusals,
  BackupResult.done: 'Backup file saved',
  BackupResult.failed: "Couldn't save the backup",
  BackupResult.cancelled: null,
};

const _restoring = {
  ..._refusals,
  BackupResult.done: 'Backup restored',
  BackupResult.failed: "Couldn't restore the backup",
  BackupResult.cancelled: null,
};

Future<TestBackupStore> _pump(WidgetTester tester) async {
  final backup = TestBackupStore();
  await pumpProfile(tester, storesWith(backup: backup));
  return backup;
}

Future<void> _restore(WidgetTester tester) =>
    tap(tester, RegExp('^Restore a backup'));

Future<void> _passUndo(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 6));
  await tester.pump();
}

void _expectNote(Map<BackupResult, String?> texts, BackupResult result) {
  for (final MapEntry(:key, :value) in texts.entries) {
    if (value == null) continue;
    expect(find.text(value), key == result ? findsOneWidget : findsNothing);
  }
}

void main() {
  for (final result in BackupResult.values) {
    testWidgets('saving says what came of it: ${result.name}', (tester) async {
      final backup = await _pump(tester);
      backup.result = result;

      await tap(tester, RegExp('^Save a backup'));

      expect(backup.saves, 1);
      _expectNote(_saving, result);
      await passNote(tester);
    });

    testWidgets('restoring says what came of it: ${result.name}', (
      tester,
    ) async {
      final backup = await _pump(tester);
      backup.result = result;

      await _restore(tester);

      expect(backup.opens, 1);
      if (result == BackupResult.done) {
        await tap(tester, 'Replace everything instead');
        await tap(tester, 'Replace everything');
        expect(backup.opened.replaces, 1);
        expect(backup.opened.closes, 1);
      }
      _expectNote(_restoring, result);
      expect(backupRunning(backup), isFalse);
      await passNote(tester);
    });
  }

  testWidgets('says what a backup brings before anything changes', (
    tester,
  ) async {
    final backup = await _pump(tester);

    await _restore(tester);

    expect(find.text('214 workouts come back'), findsOneWidget);
    expect(backup.opened.adds, 0);
    expect(backup.opened.closes, 0);
    await tap(tester, 'Cancel');
    expect(find.text('214 workouts come back'), findsNothing);
    expect(backup.opened.closes, 1);
    await _restore(tester);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect((backup.opened.adds, backup.opened.replaces), (0, 0));
    expect(backup.opened.closes, 2);
    expect(backupRunning(backup), isFalse);
  });

  testWidgets('adds it, and takes that back', (tester) async {
    final backup = await _pump(tester);
    await _restore(tester);
    await tap(tester, 'Add them');

    expect(backup.opened.adds, 1);
    expect(backup.opened.closes, 1);
    expect(find.text('214 workouts are back'), findsOneWidget);
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(backup.opened.undos, 1);
    expect(find.text("Couldn't undo"), findsNothing);
  });

  testWidgets('says when it could not be added or taken back', (tester) async {
    final backup = await _pump(tester);
    backup.opened.addThrows = true;
    await _restore(tester);
    await tap(tester, 'Add them');
    expect(find.text("Couldn't restore the backup"), findsOneWidget);
    expect(backup.opened.closes, 1);
    await passNote(tester);

    backup.opened
      ..addThrows = false
      ..undoThrows = true;
    await _restore(tester);
    await tap(tester, 'Add them');
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(find.text("Couldn't undo"), findsOneWidget);
    await passNote(tester);
  });

  testWidgets('asks again with new numbers if the data changed', (
    tester,
  ) async {
    final backup = await _pump(tester);
    backup.opened.changed = const BackupContents(onlyInBackup: 1, inBoth: 3);
    await _restore(tester);
    await tap(tester, 'Add them');

    expect(find.text('1 workout comes back'), findsOneWidget);
    await tap(tester, 'Add them');
    expect(backup.opened.adds, 2);
    expect(find.text('1 workout is back'), findsOneWidget);
    await _passUndo(tester);
  });

  testWidgets('asks once more before everything is replaced', (tester) async {
    final backup = await _pump(tester);
    await _restore(tester);
    await tap(tester, 'Replace everything instead');
    expect(find.textContaining('The 38 workouts on this phone'), findsOne);

    await tester.tap(find.text('Back'));
    await tester.pumpAndSettle();
    expect(find.text('214 workouts come back'), findsOneWidget);
    await tap(tester, 'Replace everything instead');
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('214 workouts come back'), findsOneWidget);
    expect(backup.opened.replaces, 0);
    await tap(tester, 'Cancel');
  });

  testWidgets('says that the automatic backup stops, if it is on', (
    tester,
  ) async {
    final stops = find.textContaining('The automatic backup stops');
    final auto = sampleStores().sampleAutoBackup;
    await pumpProfile(
      tester,
      storesWith(backup: TestBackupStore(), autoBackup: auto),
    );
    await _restore(tester);
    await tap(tester, 'Replace everything instead');
    expect(stops, findsNothing);
    await tester.tap(find.text('Back'));
    await tester.pumpAndSettle();
    await tap(tester, 'Cancel');

    auto.turnOn();
    await _restore(tester);
    await tap(tester, 'Replace everything instead');
    expect(stops, findsOneWidget);
    await tester.tap(find.text('Back'));
    await tester.pumpAndSettle();
    await tap(tester, 'Cancel');
  });

  testWidgets('a backup that something else opened goes the same way', (
    tester,
  ) async {
    final stores = storesWith(backup: TestBackupStore());
    await pumpProfile(tester, stores);
    final navigator = Navigator.of(tester.element(find.byType(ZPage)));
    final opened = TestOpenBackup();

    unawaited(
      askAboutBackup(
        stores,
        navigator,
        () async => (result: BackupResult.done, backup: opened),
      ),
    );
    await tester.pumpAndSettle();
    await tap(tester, 'Add them');
    expect(opened.adds, 1);
    expect(opened.closes, 1);
    await _passUndo(tester);

    await askAboutBackup(
      stores,
      navigator,
      () async => (result: BackupResult.failed, backup: null),
    );
    await tester.pumpAndSettle();
    expect(find.text("Couldn't restore the backup"), findsOneWidget);
    await passNote(tester);
  });

  testWidgets('replaces nothing while a workout runs', (tester) async {
    final backup = TestBackupStore();
    final stores = storesWith(backup: backup);
    await stores.session.startEmpty();
    await pumpProfile(tester, stores);
    await _restore(tester);
    await tap(tester, 'Replace everything instead');

    expect(find.text('Finish your workout first'), findsOneWidget);
    expect(find.text('Replace everything?'), findsNothing);
    expect(backup.opened.replaces, 0);
    await passNote(tester);
  });

  testWidgets('restores all of it on an empty phone', (tester) async {
    final backup = await _pump(tester);
    backup.opened.contents = const BackupContents(
      onlyInBackup: 271,
      isPhoneEmpty: true,
    );
    await _restore(tester);
    await tap(tester, 'Restore');

    expect((backup.opened.adds, backup.opened.replaces), (0, 1));
    expect(find.text('271 workouts are back'), findsOneWidget);
    await passNote(tester);
  });

  testWidgets('a command that throws has failed', (tester) async {
    final backup = await _pump(tester);
    backup.throws = true;

    await tap(tester, RegExp('^Save a backup'));

    expect(find.text("Couldn't save the backup"), findsOneWidget);
    expect(backupRunning(backup), isFalse);
    await passNote(tester);
  });

  testWidgets('does not start twice, also after coming back', (tester) async {
    final backup = TestBackupStore()..pending = Completer<BackupResult>();
    final stores = storesWith(backup: backup);
    await pumpProfile(tester, stores);
    await tap(tester, RegExp('^Save a backup'));

    await tap(tester, RegExp('^Save a backup'));
    await tester.pumpWidget(const SizedBox.shrink());
    await pumpProfile(tester, stores);
    await tap(tester, RegExp('^Save a backup'));
    await tap(tester, RegExp('^Restore a backup'));

    expect(backup.saves, 1);
    expect(backup.opens, 0);
    backup.pending!.complete(BackupResult.cancelled);
    await tester.pumpAndSettle();
    expect(backupRunning(backup), isFalse);
  });

  testWidgets('still says so when the page was left meanwhile', (tester) async {
    final backup = TestBackupStore()..pending = Completer<BackupResult>();
    late BuildContext under;
    final stores = storesWith(backup: backup);
    await pumpZ(
      tester,
      Builder(
        builder: (context) {
          under = context;
          return const SizedBox.shrink();
        },
      ),
      stores: stores,
    );
    final navigator = Navigator.of(under);
    unawaited(restoreBackup(stores, navigator));

    backup.pending!.complete(BackupResult.done);
    await tester.pumpAndSettle();
    await tap(tester, 'Add them');

    expect(find.text('214 workouts are back'), findsOneWidget);
    await _passUndo(tester);
  });

  testWidgets('a failed start asks before the file is picked', (tester) async {
    var chosen = 0;
    await pumpZ(
      tester,
      Builder(
        builder: (context) => TextButton(
          onPressed: () => showRestoreSheet(context, onChoose: () => chosen++),
          child: const Text('go'),
        ),
      ),
      size: smallSize,
      textScale: 2,
    );
    await tap(tester, 'go');
    expect(find.text('This replaces everything in the app.'), findsOneWidget);
    await expectAccessibleTargets(tester);
    await tap(tester, 'Cancel');
    expect(chosen, 0);
    await tap(tester, 'go');
    await tap(tester, 'Choose file');
    expect(chosen, 1);
    expect(tester.takeException(), isNull);
  });
}
