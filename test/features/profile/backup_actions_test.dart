import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/stores.dart';
import 'package:zenith/features/profile/backup_actions.dart';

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

Future<void> _restore(WidgetTester tester) async {
  await tap(tester, RegExp('^Restore a backup'));
  await tap(tester, 'Choose file');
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

      expect(backup.restores, 1);
      _expectNote(_restoring, result);
      await passNote(tester);
    });
  }

  testWidgets('asks before restoring', (tester) async {
    final backup = await _pump(tester);

    await tap(tester, RegExp('^Restore a backup'));

    expect(find.text('This replaces everything in the app.'), findsOneWidget);
    expect(backup.restores, 0);
    await tap(tester, 'Cancel');
    expect(find.text('This replaces everything in the app.'), findsNothing);
    await tap(tester, RegExp('^Restore a backup'));
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(backup.restores, 0);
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
    expect(find.text('Choose file'), findsNothing);
    backup.pending!.complete(BackupResult.cancelled);
    await tester.pumpAndSettle();
    expect(backupRunning(backup), isFalse);
  });

  testWidgets('still says so when the page was left meanwhile', (tester) async {
    final backup = TestBackupStore()..pending = Completer<BackupResult>();
    late BuildContext under;
    await pumpZ(
      tester,
      Builder(
        builder: (context) {
          under = context;
          return const SizedBox.shrink();
        },
      ),
      stores: storesWith(backup: backup),
    );
    final navigator = Navigator.of(under);
    unawaited(restoreBackup(backup, navigator));

    backup.pending!.complete(BackupResult.done);
    await tester.pumpAndSettle();

    expect(find.text('Backup restored'), findsOneWidget);
    await passNote(tester);
  });

  testWidgets('the question has accessible targets and fits', (tester) async {
    await pumpProfile(tester);
    await tap(tester, RegExp('^Restore a backup'));
    await expectAccessibleTargets(tester);

    await tester.pumpWidget(const SizedBox.shrink());
    await pumpProfile(tester, null, smallSize, 2, true);
    await scrollAndTap(tester, 'Restore a backup');

    expect(find.text('Choose file'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
