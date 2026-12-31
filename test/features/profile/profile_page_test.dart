import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/domain/auto_backup.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/domain/stores.dart';
import 'package:zenith/features/achievements/achievements_page.dart';
import 'package:zenith/features/profile/auto_backup_page.dart';
import 'package:zenith/features/profile/debug_section.dart';
import 'package:zenith/features/profile/plates_page.dart';
import 'package:zenith/features/profile/profile_page.dart';
import 'package:zenith/ui/surfaces.dart';

import '../../helpers/redesign_checks.dart';
import 'profile_harness.dart';

void main() {
  testWidgets('shows every setting with its stored value', (tester) async {
    await pumpProfile(tester);

    for (final text in [
      'Alex',
      'Edit profile',
      '3 workouts',
      '2:00',
      'kg',
      'Save a backup',
      'Restore a backup',
      'Exercise list',
      appVersion,
      'Your data stays on this phone. No ads, no tracking.',
    ]) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
    expect(find.text('Automatic'), findsOneWidget);
    double top(String row) => tester.getTopLeft(find.text(row)).dy;
    expect(top('Appearance'), greaterThan(top('Weight unit')));
    expect(top('Appearance'), lessThan(top('Gym equipment')));
  });

  testWidgets('"Vibrate on touch" is on at first and can be switched off', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final stores = sampleStores();
    await pumpProfile(tester, stores);

    expect(stores.phone!.vibratesOnTouch, isTrue);
    await tester.tap(find.text('Vibrate on touch'));
    await tester.pumpAndSettle();

    expect(stores.phone!.vibratesOnTouch, isFalse);
    expect(find.bySemanticsLabel('Vibrate on touch'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('says when the last backup was saved', (tester) async {
    final stores = sampleStores();
    await pumpProfile(tester, stores);
    expect(find.text('Never saved'), findsOneWidget);

    await tester.tap(find.text('Save a backup'));
    await tester.pumpAndSettle();

    expect(find.text('Last one today'), findsOneWidget);
    expect(find.text('Never saved'), findsNothing);
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
  });

  testWidgets('says nothing about backups before the first workout', (
    tester,
  ) async {
    await pumpProfile(tester, sampleStores(SampleVariant.firstDay));

    expect(find.text('Never saved'), findsNothing);
    expect(find.textContaining('Last one'), findsNothing);
  });

  testWidgets('has the health app only where there is one', (tester) async {
    final health = TestHealthStore()..isAvailable = false;
    await pumpProfile(
      tester,
      storesWith(health: health),
      const Size(390, 1300),
    );
    expect(find.text('Apple Health'), findsNothing);

    health.change(() => health.isAvailable = true);
    await tester.pumpAndSettle();
    expect(find.text('Off'), findsOneWidget);
    expect(find.textContaining('Only your body weight'), findsNothing);

    health.change(() => health.isOn = true);
    await tester.pumpAndSettle();
    expect(find.text('On'), findsOneWidget);
    expect(
      find.text(
        'Your data stays on this phone. Only your body weight is shared with '
        'Apple Health. No ads, no tracking.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('says how the automatic backup is going, and where data is', (
    tester,
  ) async {
    final stores = sampleStores();
    final auto = stores.sampleAutoBackup;
    await pumpProfile(tester, stores);
    final row = find.widgetWithText(ZRow, 'Automatic backup');
    void expectRow(String text) => expect(
      find.descendant(of: row, matching: find.text(text)),
      findsOneWidget,
      reason: text,
    );

    // It is asked for when the page opens, and not before.
    expect(auto.moments.where((moment) => moment == 'look'), hasLength(1));
    expectRow('Off');
    expect(find.textContaining('stays on this phone'), findsOneWidget);

    auto.turnOn();
    await tester.pumpAndSettle();
    expectRow('Saved today at 18:00');
    expect(find.text('Off'), findsNothing);
    expect(
      find.text(
        'Your data is on your phones and on cloud.example. No ads, no '
        'tracking.',
      ),
      findsOneWidget,
    );

    auto.change(() {
      auto
        ..place = BackupPlace.folder
        ..placeName = 'Backups';
    });
    await tester.pumpAndSettle();
    expect(
      find.textContaining('on your phones and in the folder Backups. No ads'),
      findsOneWidget,
    );
    auto.change(() => auto.place = BackupPlace.server);

    for (final (text, change) in [
      ('Not all saved yet', () => auto.hasUnsaved = true),
      ('Wrong name or password', () => auto.issue = AutoBackupIssue.refused),
      (
        'Has a question',
        () => auto.question = const MuchDeleted(isHere: true, workouts: 12),
      ),
      (
        'Stopped, as a backup was restored',
        () => auto.state = AutoBackupState.replaced,
      ),
    ]) {
      auto.change(change);
      await tester.pumpAndSettle();
      expectRow(text);
    }

    await tester.tap(row);
    await tester.pumpAndSettle();
    expect(find.byType(AutoBackupPage), findsOneWidget);
  });

  testWidgets('has no debug section without a debug store', (tester) async {
    await pumpProfile(tester);

    expect(find.byType(DebugSection), findsNothing);
  });

  test('names the version of the app', () {
    expect(
      File('pubspec.yaml').readAsStringSync(),
      contains('\nversion: $appVersion.'),
    );
  });

  testWidgets('opens the achievements', (tester) async {
    await pumpProfile(tester);

    await tap(tester, RegExp('^Achievements'));

    expect(find.byType(AchievementsPage), findsOneWidget);
  });

  testWidgets('switches the vibration with a tap on the row', (tester) async {
    final stores = sampleStores();
    await pumpProfile(tester, stores);

    await tester.tap(find.text('Vibrate when rest ends'));
    await tester.pumpAndSettle();

    expect(stores.profile.profile!.vibrate, isFalse);
  });

  testWidgets('switches the sound on, which is off at first', (tester) async {
    final stores = sampleStores();
    await pumpProfile(tester, stores);
    expect(stores.profile.profile!.restSound, isFalse);

    await tester.tap(find.text('Sound when rest ends'));
    await tester.pumpAndSettle();

    expect(stores.profile.profile!.restSound, isTrue);
    expect(stores.profile.profile!.vibrate, isTrue);
  });

  testWidgets('hides the rest settings while the rest timer is off', (
    tester,
  ) async {
    final stores = sampleStores();
    await pumpProfile(tester, stores);

    await tester.tap(find.text('Rest timer'));
    await tester.pumpAndSettle();

    expect(stores.profile.profile!.restTimer, isFalse);
    expect(find.text('Rest between sets'), findsNothing);
    expect(find.text('Vibrate when rest ends'), findsNothing);
    expect(find.text('Sound when rest ends'), findsNothing);
    await tester.tap(find.text('Rest timer'));
    await tester.pumpAndSettle();
    expect(find.text('2:00'), findsOneWidget);
  });

  testWidgets('opens the plates', (tester) async {
    await pumpProfile(tester);

    await tap(tester, RegExp('^Gym equipment'));

    expect(find.byType(PlatesPage), findsOneWidget);
  });

  testWidgets('shows a new unit at once and tells the other pages', (
    tester,
  ) async {
    final stores = sampleStores();
    var told = 0;
    stores.profile.addListener(() => told++);
    await pumpProfile(tester, stores);

    await tap(tester, RegExp('^Weight unit'));
    await tap(tester, RegExp('^Pounds'));

    expect(stores.profile.profile!.unit, WeightUnit.lb);
    expect(told, 1);
    expect(find.text('lb'), findsOneWidget);
    await tap(tester, RegExp('Edit profile'));
    expect(find.text('172.8 lb'), findsOneWidget);
  });

  testWidgets('keeps a change when the page is left at once', (tester) async {
    final store = TestProfileStore()..gate = Completer<void>();
    await pumpProfile(tester, storesWith(profile: store));
    await tester.tap(find.text('Vibrate when rest ends'));
    await tester.pumpAndSettle();

    await tester.pumpWidget(const SizedBox.shrink());
    store.gate!.complete();
    await tester.pumpAndSettle();

    expect(store.profile!.vibrate, isFalse);
  });

  testWidgets('says when a change could not be written', (tester) async {
    final store = TestProfileStore()..fails = true;
    await pumpProfile(tester, storesWith(profile: store));

    await tester.tap(find.text('Vibrate when rest ends'));
    await tester.pumpAndSettle();

    expect(find.text("Couldn't save the change"), findsOneWidget);
    expect(
      tester.getSemantics(find.bySemanticsLabel('Vibrate when rest ends')),
      isSemantics(isToggled: true),
    );
    await passNote(tester);
  });

  testWidgets('has accessible targets', (tester) async {
    await pumpProfile(tester);

    await expectAccessibleTargets(tester);
  });

  testWidgets('fits large text and a very long name', (tester) async {
    final store = TestProfileStore()
      ..profile = const Profile(
        name: 'Maximiliane Theodora von Hohenberg-Lichtenstein the Third',
        unit: WeightUnit.lb,
      );
    await pumpProfile(tester, storesWith(profile: store), smallSize, 2);
    expect(tester.takeException(), isNull);

    await tester.scrollUntilVisible(
      find.textContaining('No ads'),
      300,
      scrollable: find.byType(Scrollable).first,
    );

    expect(tester.takeException(), isNull);
  });

  testWidgets('restoring opens the file picker right away', (tester) async {
    final backup = TestBackupStore()..result = BackupResult.cancelled;
    await pumpProfile(tester, storesWith(backup: backup));

    await tap(tester, RegExp('^Restore a backup'));

    expect(backup.opens, 1);
    expect(find.text('Choose file'), findsNothing);
  });

  testWidgets('stands still with reduced motion', (tester) async {
    await pumpZ(
      tester,
      const ProfilePage(),
      stores: sampleStores(),
      calm: true,
    );
    await tester.pump();

    expect(tester.hasRunningAnimations, isFalse);
  });
}
