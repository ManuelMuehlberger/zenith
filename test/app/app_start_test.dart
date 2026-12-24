import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/app/app_shell.dart';
import 'package:zenith/app/app_start.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/domain/plan.dart';
import 'package:zenith/domain/stores.dart';
import 'package:zenith/features/plan/plan_page.dart';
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

  void succeed([AppStores? stores]) {
    final number = attempts.length - 1;
    attempts.last.complete((
      stores: stores ?? SampleStores(),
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

  late int restores;
  late Completer<BackupResult> restoring;

  Future<BackupResult> restore() {
    restores++;
    restoring = Completer();
    return restoring.future;
  }

  Future<void> start(WidgetTester tester) async {
    opener = _Opener();
    saves = 0;
    restores = 0;
    await tester.pumpWidget(
      AppStart(open: opener.open, saveBackup: save, restoreBackup: restore),
    );
  }

  /// A plan whose changes were not saved when the app ended.
  Future<SampleStores> withUnsaved() async {
    final stores = SampleStores();
    final plan = stores.plans.plans.first;
    await stores.plans.keepUnsaved(
      WorkoutPlan(
        id: plan.id,
        name: 'Heavy day',
        style: plan.style,
        color: plan.color,
        exercises: plan.exercises,
      ),
    );
    return stores;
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

  testWidgets('opens the data without a window, and the pages with one', (
    tester,
  ) async {
    tester.view.physicalSize = Size.zero;
    addTearDown(tester.view.reset);
    await start(tester);
    opener.succeed(await withUnsaved());
    await tester.pumpAndSettle();
    expect(find.byType(AppShell), findsNothing);

    tester.view.reset();
    await tester.pumpAndSettle();
    expect(find.byType(AppShell), findsOneWidget);
    expect(find.text('Heavy day has unsaved changes'), findsOneWidget);
  });

  testWidgets('offers changes that were never saved and goes on with them', (
    tester,
  ) async {
    await start(tester);
    final stores = await withUnsaved();
    opener.succeed(stores);
    await tester.pumpAndSettle();

    expect(find.text('Heavy day has unsaved changes'), findsOneWidget);
    await tester.tap(find.text('Keep editing'));
    await tester.pumpAndSettle();

    expect(find.byType(PlanPage), findsOneWidget);
    expect(find.text('Save changes'), findsOneWidget);
    expect(stores.plans.unsaved?.name, 'Heavy day');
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
      expect(find.byType(Text), findsNWidgets(4));
    }
    expect(saves, 3);
    expect(opener.attempts, hasLength(1));
    await expectAccessibleTargets(tester);
  });

  testWidgets('a failed start restores a backup after asking', (tester) async {
    await start(tester);
    opener.fail();
    await tester.pumpAndSettle();

    Future<void> ask() async {
      await tester.tap(find.text('Restore a backup'));
      await tester.pumpAndSettle();
      expect(find.text('Restore a backup?'), findsOneWidget);
      expect(find.text('This replaces everything in the app.'), findsOneWidget);
    }

    await ask();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(restores, 0);

    for (final (result, note) in [
      (BackupResult.cancelled, null),
      (BackupResult.notABackup, 'This is not a Zenith backup'),
      (BackupResult.tooNew, 'This backup is from a newer version'),
      (BackupResult.failed, "Couldn't restore the backup"),
    ]) {
      await ask();
      await tester.tap(find.text('Choose file'));
      await tester.pumpAndSettle();
      // No start and no copy while the file is replaced.
      await tester.tap(find.text('Try again'));
      await tester.tap(find.text('Save a backup'));
      restoring.complete(result);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      if (note != null) expect(find.text(note), findsOneWidget);
      await tester.pumpAndSettle(const Duration(seconds: 4));
      expect(find.byType(Text), findsNWidgets(4));
    }
    expect((restores, saves, opener.attempts.length), (4, 0, 1));
    await expectAccessibleTargets(tester);

    await ask();
    await tester.tap(find.text('Choose file'));
    await tester.pumpAndSettle();
    restoring.complete(BackupResult.done);
    await tester.pump();
    expect(opener.attempts, hasLength(2));
    opener.succeed();
    await tester.pumpAndSettle();
    expect(find.byType(AppShell), findsOneWidget);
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
