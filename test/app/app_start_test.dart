import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/app/app_shell.dart';
import 'package:zenith/app/app_start.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/domain/stores.dart';
import 'package:zenith/ui/surfaces.dart';

import '../helpers/redesign_checks.dart';

/// Every attempt waits until the test answers it.
class _Opener {
  final attempts = <Completer<OpenedApp>>[];
  final disposed = <int>[];
  VoidCallback? readFailed;

  Future<OpenedApp> open(VoidCallback onReadFailed) {
    readFailed = onReadFailed;
    attempts.add(Completer());
    return attempts.last.future;
  }

  void succeed() {
    final number = attempts.length - 1;
    attempts.last.complete((
      stores: SampleStores(),
      dispose: () => disposed.add(number),
    ));
  }

  void fail() => attempts.last.completeError(StateError('unreadable'));
}

void main() {
  late _Opener opener;

  late int saves;
  late Completer<BackupResult> saving;

  Future<BackupResult> save() {
    saves++;
    saving = Completer();
    return saving.future;
  }

  Future<void> start(WidgetTester tester) async {
    opener = _Opener();
    saves = 0;
    await tester.pumpWidget(AppStart(open: opener.open, saveBackup: save));
  }

  testWidgets('shows only the page colour until the data is read', (
    tester,
  ) async {
    await start(tester);
    await tester.pump(const Duration(seconds: 5));

    expect(find.byType(Text), findsNothing);
    expect(find.byType(CircularProgressIndicator), findsNothing);

    opener.succeed();
    await tester.pumpAndSettle();

    expect(find.byType(AppShell), findsOneWidget);
    expect(
      tester.widget<MaterialApp>(find.byType(MaterialApp)).title,
      'Zenith',
    );
  });

  testWidgets('a failed start says so and starts over', (tester) async {
    await start(tester);
    opener.fail();
    await tester.pumpAndSettle();

    expect(find.byType(ZProblemCard), findsOneWidget);
    expect(find.text("Couldn't load your workouts"), findsOneWidget);
    expect(find.byType(AppShell), findsNothing);

    await tester.tap(find.text('Try again'));
    await tester.pump();
    expect(opener.attempts, hasLength(2));
    expect(find.byType(ZProblemCard), findsNothing);

    opener.succeed();
    await tester.pumpAndSettle();
    expect(find.byType(AppShell), findsOneWidget);
  });

  testWidgets('a failed start offers to save the file', (tester) async {
    await start(tester);
    opener.fail();
    await tester.pumpAndSettle();

    for (final (result, note) in [
      (BackupResult.done, 'Backup file saved'),
      (BackupResult.failed, "Couldn't save the backup"),
      (BackupResult.cancelled, null),
    ]) {
      await tester.tap(find.text('Save a backup'));
      // Neither a second run nor a new start while the file is copied.
      await tester.tap(find.text('Save a backup'));
      await tester.tap(find.text('Try again'));
      saving.complete(result);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      if (note != null) expect(find.text(note), findsOneWidget);
      await tester.pumpAndSettle(const Duration(seconds: 4));
      expect(find.byType(Text), findsNWidgets(3));
    }
    expect(saves, 3);
    expect(opener.attempts, hasLength(1));
    await expectAccessibleTargets(tester);
  });

  testWidgets('a read that fails later closes the app until it works', (
    tester,
  ) async {
    await start(tester);
    opener.succeed();
    await tester.pumpAndSettle();

    opener.readFailed!();
    await tester.pumpAndSettle();

    expect(find.byType(ZProblemCard), findsOneWidget);
    expect(find.byType(AppShell), findsNothing);
    expect(opener.disposed, [0]);
  });

  testWidgets('lets go of the stores, also of a start that ends late', (
    tester,
  ) async {
    await start(tester);
    opener.succeed();
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox());
    expect(opener.disposed, [0]);

    await start(tester);
    await tester.pumpWidget(const SizedBox());
    opener.succeed();
    await tester.pump();
    expect(opener.disposed, [0]);
  });
}
