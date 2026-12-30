import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/app/app_shell.dart';
import 'package:zenith/app/zenith_app.dart';
import 'package:zenith/domain/muscle.dart';
import 'package:zenith/domain/plan.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/domain/stores.dart';
import 'package:zenith/features/first_start/first_start_page.dart';
import 'package:zenith/ui/controls.dart';

import '../../helpers/redesign_checks.dart';
import 'first_start_harness.dart';

Future<void> _pump(
  WidgetTester tester,
  AppStores stores, {
  double textScale = 1,
  Size size = referenceSize,
  bool calm = false,
}) async {
  await pumpZ(
    tester,
    const FirstStartPage(),
    stores: stores,
    textScale: textScale,
    size: size,
    calm: calm,
  );
  await tester.pumpAndSettle();
}

bool _enabled(WidgetTester tester, String label) =>
    tester
        .widgetList<ZButton>(find.byType(ZButton))
        .firstWhere((button) => button.label == label)
        .onPressed !=
    null;

void main() {
  testWidgets('saves the profile, the weight and the workouts in order', (
    tester,
  ) async {
    final (:stores, :saved, :plans) = freshStores();
    await _pump(tester, stores);

    await toPlan(tester);
    await tap(tester, RegExp('^Full body'));
    await tap(tester, 'Continue');

    expect(saved.writes, ['profile', 'weight', 'plan']);
    final profile = saved.value!;
    expect(profile.name, 'Alex');
    expect(profile.figure, FigureShape.male);
    expect(profile.unit, WeightUnit.kg);
    expect(profile.weeklyGoal, 3);
    expect(saved.bodyWeight, 78.4);
    expect(plans.added, StarterPlan.fullBody);
  });

  testWidgets('skipping the weight and building an own workout', (
    tester,
  ) async {
    final (:stores, :saved, :plans) = freshStores();
    await _pump(tester, stores);

    await toPlan(tester, skip: true);
    await tap(tester, 'Continue');

    expect(saved.writes, ['profile']);
    expect(plans.added, isNull);
  });

  testWidgets('saves pounds as kilograms and the chosen goal', (tester) async {
    final (:stores, :saved, plans: _) = freshStores();
    await _pump(tester, stores);
    await tap(tester, 'Get started');
    await enterName(tester, 'Sam');
    await tap(tester, 'Continue');
    await tap(tester, 'Female figure');
    await tap(tester, 'Continue');
    await tap(tester, 'lb');
    await tap(tester, 'More');
    await tap(tester, 'Continue');
    await tap(tester, 'Continue');
    await tap(tester, '5 workouts a week');
    await tap(tester, 'Continue');
    await tap(tester, 'Continue');

    expect(saved.value!.unit, WeightUnit.lb);
    expect(saved.value!.weeklyGoal, 5);
    // 172.8 lb and one step of 0.1.
    expect(saved.bodyWeight, closeTo(172.9 * 0.45359237, 1e-9));
  });

  testWidgets('back, by button and by system, keeps every entry', (
    tester,
  ) async {
    final (:stores, saved: _, plans: _) = freshStores();
    await _pump(tester, stores);
    await toPlan(tester);
    await tap(tester, RegExp('^Upper, lower'));

    Future<void> systemBack() async {
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
    }

    await systemBack();
    expect(find.text('3'), findsOneWidget);
    await systemBack();
    expect(find.text('Your gym'), findsOneWidget);
    await tap(tester, 'Back');
    expect(find.text('78.4'), findsOneWidget);
    await systemBack();
    expect(_enabled(tester, 'Continue'), isTrue);
    await tap(tester, 'Back');
    expect(find.text(' Alex '), findsOneWidget);
    await systemBack();
    expect(find.text('Zenith'), findsOneWidget);

    await toPlan(tester);
    await tap(tester, 'Continue');
  });

  testWidgets('saves the gym, kg and lb each with their own', (tester) async {
    final (:stores, :saved, plans: _) = freshStores();
    await _pump(tester, stores);
    await tap(tester, 'Get started');
    await enterName(tester, 'Sam');
    await tap(tester, 'Continue');
    await tap(tester, 'Female figure');
    await tap(tester, 'Continue');
    await tap(tester, 'Continue');

    await tap(tester, 'Competition');
    await tap(tester, '15 kg');
    await tap(tester, '25 kg');
    await tap(tester, 'Higher heaviest dumbbell');
    await tap(tester, 'More rest');
    await tap(tester, 'Raise the highest level');
    await tap(tester, 'Back');
    await tap(tester, 'lb');
    await tap(tester, 'Continue');
    await tap(tester, '45 lb');
    await tap(tester, 'Lower heaviest dumbbell');
    await tap(tester, 'Back');
    await tap(tester, 'kg');
    await tap(tester, 'Continue');
    expect(find.text('60 kg'), findsOneWidget);
    await tap(tester, 'Continue');
    await tap(tester, 'Continue');
    await tap(tester, 'Continue');

    final profile = saved.value!;
    expect(profile.plateColours, PlateColours.competition);
    expect(profile.platesOffKg, [25]);
    expect(profile.platesOffLb, [45]);
    expect(profile.dumbbellsKg, [1, 2, 60]);
    expect(profile.dumbbellsLb, [2.5, 5, 90]);
    expect((profile.restSeconds, profile.highestLevel), (135, 21));
  });

  testWidgets('a restored gym replaces the answers', (tester) async {
    final (:stores, :saved, plans: _) = freshStores(
      backup: Backup(BackupResult.done),
    );
    await _pump(tester, stores);
    await toPlan(tester);
    for (var i = 0; i < 6; i++) {
      await tap(tester, 'Back');
    }
    saved.newProfile = const Profile(name: '', highestLevel: 33);

    await tap(tester, 'Restore a backup');
    await tester.pump(const Duration(seconds: 4));
    await toPlan(tester);
    await tap(tester, 'Back');
    await tap(tester, 'Back');

    expect(find.text('33'), findsOneWidget);
  });

  testWidgets('a name of spaces only is refused', (tester) async {
    final (:stores, saved: _, plans: _) = freshStores();
    await _pump(tester, stores);
    await tap(tester, 'Get started');

    expect(_enabled(tester, 'Continue'), isFalse);
    await enterName(tester, '   ');
    expect(_enabled(tester, 'Continue'), isFalse);
    await enterName(tester, 'A');
    expect(_enabled(tester, 'Continue'), isTrue);
  });

  testWidgets('a figure has to be chosen', (tester) async {
    final (:stores, saved: _, plans: _) = freshStores();
    await _pump(tester, stores);
    await tap(tester, 'Get started');
    await enterName(tester, 'A');
    await tap(tester, 'Continue');

    expect(_enabled(tester, 'Continue'), isFalse);
  });

  testWidgets('a double tap saves once', (tester) async {
    final (:stores, :saved, plans: _) = freshStores();
    await _pump(tester, stores);
    await toPlan(tester);

    await tester.tap(find.byType(ZButton));
    await tester.tap(find.byType(ZButton));
    await tester.pumpAndSettle();

    expect(saved.writes, ['profile', 'weight']);
  });

  testWidgets('a failed save shows a note and can be tried again', (
    tester,
  ) async {
    final (:stores, :saved, plans: _) = freshStores();
    saved.failing.add('profile');
    await _pump(tester, stores);
    await toPlan(tester);
    await tap(tester, RegExp('^Full body'));

    await tap(tester, 'Continue');

    expect(find.text("Couldn't save your profile"), findsOneWidget);
    expect(saved.writes, isEmpty);
    saved.failing.clear();
    await tester.pump(const Duration(seconds: 4));
    await tap(tester, 'Continue');
    expect(saved.writes, ['profile', 'weight', 'plan']);
  });

  testWidgets('a failure after the profile shows on the page that follows', (
    tester,
  ) async {
    final (:stores, :saved, plans: _) = freshStores();
    saved.failing.add('weight');
    await tester.pumpWidget(ZenithApp(stores: stores));
    await tester.pumpAndSettle();
    await toPlan(tester);
    await tap(tester, RegExp('^Full body'));

    await tap(tester, 'Continue');

    expect(find.byType(AppShell), findsOneWidget);
    expect(find.text("Couldn't save your body weight"), findsOneWidget);
    // The workouts do not depend on the weight.
    expect(saved.writes, ['profile', 'plan']);

    await tap(tester, 'Try again');
    expect(find.text('Not everything was saved'), findsOneWidget);
    expect(saved.writes, ['profile', 'plan']);
    await tester.pump(const Duration(seconds: 4));
    saved.failing.clear();
    await tap(tester, 'Try again');

    // Only what failed is written.
    expect(saved.writes, ['profile', 'plan', 'weight']);
    expect(find.text('Not everything was saved'), findsNothing);
  });

  testWidgets('what failed can also be left for later', (tester) async {
    final (:stores, :saved, plans: _) = freshStores();
    saved.failing.add('plan');
    await tester.pumpWidget(ZenithApp(stores: stores));
    await tester.pumpAndSettle();
    await toPlan(tester);
    await tap(tester, RegExp('^Full body'));
    await tap(tester, 'Continue');
    expect(find.text("Couldn't add the workouts"), findsOneWidget);

    await tap(tester, 'Not now');

    expect(find.text('Not everything was saved'), findsNothing);
    expect(saved.writes, ['profile', 'weight']);
  });

  for (final (result, note) in [
    (BackupResult.done, 'Backup restored. Now set up your profile.'),
    (BackupResult.cancelled, null),
    (BackupResult.notABackup, 'This is not a Zenith backup'),
    (BackupResult.tooNew, 'This backup is from a newer version'),
    (BackupResult.running, 'Finish your workout first'),
    (BackupResult.failed, "Couldn't restore the backup"),
  ]) {
    testWidgets('restoring with ${result.name}', (tester) async {
      final backup = Backup(result);
      final (:stores, :saved, plans: _) = freshStores(backup: backup);
      await _pump(tester, stores);

      await tap(tester, 'Restore a backup');

      expect(backup.restores, 1);
      expect(saved.writes, isEmpty);
      expect(find.text('Get started'), findsOneWidget);
      for (final text in [
        'Backup restored. Now set up your profile.',
        'This is not a Zenith backup',
        'This backup is from a newer version',
        'Finish your workout first',
        "Couldn't restore the backup",
      ]) {
        expect(find.text(text), text == note ? findsOneWidget : findsNothing);
      }
      await tester.pump(const Duration(seconds: 4));
    });
  }

  testWidgets('a restore that throws says so', (tester) async {
    final (:stores, saved: _, plans: _) = freshStores(
      backup: Backup(BackupResult.done, true),
    );
    await _pump(tester, stores);

    await tap(tester, 'Restore a backup');

    expect(find.text("Couldn't restore the backup"), findsOneWidget);
    await tester.pump(const Duration(seconds: 4));
  });

  testWidgets('the keyboard hides neither the field nor the button', (
    tester,
  ) async {
    final (:stores, saved: _, plans: _) = freshStores();
    await _pump(tester, stores);
    await tap(tester, 'Get started');

    // Only the keyboard of a field in use takes room.
    await tester.showKeyboard(find.byType(TextField));
    tester.view.viewInsets = const FakeViewPadding(bottom: 336);
    addTearDown(tester.view.resetViewInsets);
    await tester.pumpAndSettle();

    const top = 844 - 336;
    expect(tester.getRect(find.byType(TextField)).bottom, lessThan(top));
    expect(tester.getRect(find.byType(ZButton)).bottom, lessThan(top));
  });

  testWidgets('every step fits large text and has good targets', (
    tester,
  ) async {
    final (:stores, saved: _, plans: _) = freshStores();
    await _pump(tester, stores, textScale: 2, size: const Size(360, 780));
    Future<void> check() async {
      expect(tester.takeException(), isNull);
      await expectAccessibleTargets(tester);
    }

    await check();
    await tap(tester, 'Get started');
    await check();
    await enterName(tester, 'Alex');
    await tap(tester, 'Continue');
    await tap(tester, 'Male figure');
    await check();
    await tap(tester, 'Continue');
    await check();
    await tap(tester, 'Continue');
    await check();
    await tap(tester, 'Continue');
    await check();
    await tap(tester, 'Continue');
    await check();
  });

  testWidgets('with reduced motion nothing moves', (tester) async {
    final (:stores, saved: _, plans: _) = freshStores();
    await _pump(tester, stores, calm: true);

    await tester.tap(find.bySemanticsLabel('Get started'));
    await tester.pump();

    expect(tester.hasRunningAnimations, isFalse);
  });
}
