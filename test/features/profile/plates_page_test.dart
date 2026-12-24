import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/domain/stores.dart';
import 'package:zenith/features/profile/plates_page.dart';
import 'package:zenith/ui/controls.dart';
import 'package:zenith/ui/training.dart';

import '../../helpers/redesign_checks.dart';
import 'profile_harness.dart';

Future<void> _pump(
  WidgetTester tester,
  AppStores stores, {
  Size size = tallSize,
  double textScale = 1,
}) async {
  await pumpZ(
    tester,
    const PlatesPage(),
    stores: stores,
    size: size,
    textScale: textScale,
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('keeps the chosen colours', (tester) async {
    final stores = sampleStores();
    await _pump(tester, stores);

    await tap(tester, 'Competition');

    expect(stores.profile.profile!.plateColours, PlateColours.competition);
    expect(
      tester.widget<PlateFace>(find.byType(PlateFace).first).colours,
      PlateColours.competition,
    );
  });

  testWidgets('switches a size off and on again', (tester) async {
    final stores = sampleStores();
    await _pump(tester, stores);

    await tester.tap(find.text('25 kg'));
    await tester.pumpAndSettle();
    expect(stores.profile.profile!.platesOffKg, [25]);
    expect(tester.widget<PlateFace>(find.byType(PlateFace).first).off, isTrue);
    await tester.tap(find.text('25 kg'));
    await tester.pumpAndSettle();
    expect(stores.profile.profile!.platesOffKg, isEmpty);
  });

  testWidgets('the last size cannot be switched off', (tester) async {
    final store = TestProfileStore()
      ..profile = const Profile(
        name: 'Alex',
        platesOffKg: [25, 20, 10, 5, 2.5],
      );
    await _pump(tester, storesWith(profile: store));

    await tester.tap(find.text('1.25 kg'));
    await tester.tap(find.byType(ZSwitch).last, warnIfMissed: false);
    await tester.pumpAndSettle();

    expect(store.saved, isEmpty);
  });

  testWidgets('pounds have their own sizes', (tester) async {
    final store = TestProfileStore()
      ..profile = const Profile(name: 'Alex', unit: WeightUnit.lb);
    await _pump(tester, storesWith(profile: store));

    await tester.tap(find.text('45 lb'));
    await tester.pumpAndSettle();

    expect(store.profile!.platesOffLb, [45]);
    expect(store.profile!.platesOffKg, isEmpty);
    expect(find.text('25 kg'), findsNothing);
  });

  testWidgets('fits 320 with text twice as large', (tester) async {
    await _pump(
      tester,
      sampleStores(),
      size: const Size(320, 640),
      textScale: 2,
    );

    expect(tester.takeException(), isNull);
  });

  testWidgets('everything is large enough to tap', (tester) async {
    await _pump(tester, sampleStores());

    await expectAccessibleTargets(tester);
  });
}
