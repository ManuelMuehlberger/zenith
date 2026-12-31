import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/appearance.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/theme/zenith_tokens.dart';
import 'package:zenith/ui/controls.dart';
import 'package:zenith/ui/training.dart';

import '../../helpers/contrast.dart';
import '../../helpers/dark.dart';
import '../../helpers/redesign_checks.dart';
import 'profile_harness.dart';

Future<void> _outside(WidgetTester tester) async {
  await tester.tapAt(const Offset(195, 40));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('keeps the weekly goal however the sheet closes', (tester) async {
    final stores = sampleStores();
    await pumpProfile(tester, stores);
    await tap(tester, RegExp('^Weekly goal'));

    await tap(tester, '1');
    expect(stores.profile.profile!.weeklyGoal, 1);
    await tap(tester, 'Done');
    expect(find.text('1 workout'), findsOneWidget);

    await tap(tester, RegExp('^Weekly goal'));
    await tap(tester, '7');
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('7 workouts'), findsOneWidget);
  });

  testWidgets('steps the rest between 0 and 10 minutes', (tester) async {
    final stores = sampleStores();
    await pumpProfile(tester, stores);
    await tap(tester, RegExp('^Rest between sets'));

    expect(tester.widget<RestStepper>(find.byType(RestStepper)).size, 56);
    await tap(tester, 'More rest');
    expect(stores.profile.profile!.restSeconds, 135);
    await tap(tester, 'Less rest');
    await tap(tester, 'Less rest');
    expect(stores.profile.profile!.restSeconds, 105);
    await _outside(tester);
    expect(find.text('1:45'), findsOneWidget);
  });

  for (final (seconds, label) in [(0, 'Less rest'), (600, 'More rest')]) {
    testWidgets('$label ends at $seconds seconds', (tester) async {
      final store = TestProfileStore()
        ..profile = Profile(name: 'Alex', restSeconds: seconds);
      await pumpProfile(tester, storesWith(profile: store));
      await tap(tester, RegExp('^Rest between sets'));

      await tap(tester, label);

      expect(store.saved, isEmpty);
    });
  }

  testWidgets('a unit closes its sheet', (tester) async {
    final stores = sampleStores();
    await pumpProfile(tester, stores);
    await tap(tester, RegExp('^Weight unit'));
    expect(tester.widget<ZRadio>(find.byType(ZRadio).first).selected, isTrue);

    await tap(tester, RegExp('^Pounds'));

    expect(find.byType(ZRadio), findsNothing);
    expect(stores.profile.profile!.unit, WeightUnit.lb);
  });

  testWidgets('an appearance counts at once and closes its sheet', (
    tester,
  ) async {
    final stores = sampleStores();
    await pumpProfile(tester, stores);

    for (final (choice, label, colors) in [
      ('Dark', 'Dark', ZColors.dark),
      ('Light', 'Light', ZColors.light),
      ('Same as the phone', 'Automatic', ZColors.light),
    ]) {
      await tap(tester, RegExp('^Appearance'));
      expect(find.byType(ZRadio), findsNWidgets(3));

      await tap(tester, RegExp('^$choice'));

      expect(find.byType(ZRadio), findsNothing);
      expect(stores.phone!.appearance.label, label);
      expect(find.text(label), findsOneWidget);
      expect(tester.element(find.text(label)).z, colors);
    }
  });

  testWidgets('the sheet marks the appearance in use', (tester) async {
    final stores = sampleStores();
    await stores.phone!.chooseAppearance(Appearance.dark);
    await pumpProfile(tester, stores);

    await tap(tester, RegExp('^Appearance'));

    expect(
      [
        for (final radio in tester.widgetList<ZRadio>(find.byType(ZRadio)))
          radio.selected,
      ],
      [false, false, true],
    );
  });

  testWidgets('names where the exercises come from', (tester) async {
    await pumpProfile(tester);

    await tap(tester, RegExp('^Exercise list'));

    expect(find.text('strengthlog.com/exercise-directory'), findsOneWidget);
    await tap(tester, 'Done');
    expect(find.text('strengthlog.com/exercise-directory'), findsNothing);
  });

  for (final row in [
    'Weekly goal',
    'Rest between sets',
    'Weight unit',
    'Appearance',
    'Exercise list',
  ]) {
    testWidgets('$row has accessible targets', (tester) async {
      await pumpProfile(tester);
      await tap(tester, RegExp('^$row'));

      await expectAccessibleTargets(tester);
    });

    testWidgets('$row fits large text without motion', (tester) async {
      await pumpProfile(tester, null, smallSize, 2, true);

      await scrollAndTap(tester, row);

      expect(tester.takeException(), isNull);
      expect(tester.hasRunningAnimations, isFalse);
    });
  }

  testWidgets('all goals fit the narrowest screen', (tester) async {
    await pumpProfile(tester, null, const Size(320, 900));

    await tap(tester, RegExp('^Weekly goal'));

    expect(tester.takeException(), isNull);
    expect(find.text('7'), findsOneWidget);
    await expectAccessibleTargets(tester);
  });

  testWidgets('goals to choose from can be told from the dark sheet', (
    tester,
  ) async {
    final stores = sampleStores();
    await stores.phone!.chooseAppearance(Appearance.dark);
    await pumpProfile(tester, stores);
    await tap(tester, RegExp('^Weekly goal'));

    final ground = groundsOf(tester, find.text('7')).single;
    expect(contrastOf(ground, ZColors.dark.card), greaterThan(1.2));
    expect(groundsOf(tester, find.text('3')), [ZColors.dark.selected]);
    expectTextsRead(tester, find.bySemanticsLabel('7').first);
    expectTextsRead(tester, find.bySemanticsLabel('3').first);
  });
}
