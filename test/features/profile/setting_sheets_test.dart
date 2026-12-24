import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/ui/controls.dart';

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
}
