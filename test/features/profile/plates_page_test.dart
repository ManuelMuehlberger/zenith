import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/appearance.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/domain/stores.dart';
import 'package:zenith/features/profile/plates_page.dart';
import 'package:zenith/theme/zenith_tokens.dart';
import 'package:zenith/ui/controls.dart';
import 'package:zenith/ui/training.dart';

import '../../helpers/contrast.dart';
import '../../helpers/dark.dart';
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
    expect(
      tester.widget<PlateColourChoice>(find.byType(PlateColourChoice)).selected,
      PlateColours.competition,
    );
    expect(
      tester.getSemantics(find.bySemanticsLabel('Competition')),
      isSemantics(isButton: true, isSelected: true),
    );
  });

  testWidgets('switches a size off and on again', (tester) async {
    final stores = sampleStores();
    await _pump(tester, stores);

    await tester.tap(find.text('25 kg'));
    await tester.pumpAndSettle();
    expect(stores.profile.profile!.platesOffKg, [15, 25]);
    expect(tester.widget<PlateFace>(find.byType(PlateFace).first).off, isTrue);
    await tester.tap(find.text('25 kg'));
    await tester.pumpAndSettle();
    expect(stores.profile.profile!.platesOffKg, [15]);
  });

  testWidgets('15 kg is off until it is switched on', (tester) async {
    final stores = sampleStores();
    await _pump(tester, stores);
    PlateFace face() => tester.widget<PlateFace>(
      find.byWidgetPredicate((w) => w is PlateFace && w.weight == 15),
    );
    expect(face().off, isTrue);

    await tester.tap(find.text('15 kg'));
    await tester.pumpAndSettle();

    expect(face().off, isFalse);
    expect(stores.profile.profile!.platesOffKg, isEmpty);
  });

  testWidgets('the last size cannot be switched off', (tester) async {
    final store = TestProfileStore()
      ..profile = const Profile(
        name: 'Alex',
        platesOffKg: [25, 20, 15, 10, 5, 2.5],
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
    expect(store.profile!.platesOffKg, [15]);
    expect(find.text('25 kg'), findsNothing);
  });

  testWidgets('keeps the dumbbells of the gym', (tester) async {
    final store = TestProfileStore();
    await _pump(
      tester,
      storesWith(profile: store),
      size: const Size(390, 1200),
    );

    await tester.tap(find.text('Every 2.5'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();

    expect(store.profile!.dumbbellsKg, [1, 2.5, 50, 28.5]);
    expect(store.profile!.platesOffKg, [15]);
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

  testWidgets('colours to choose from can be told from the dark card', (
    tester,
  ) async {
    final stores = sampleStores();
    await stores.phone!.chooseAppearance(Appearance.dark);
    await _pump(tester, stores);

    final ground = groundsOf(tester, find.text('Iron')).single;
    expect(contrastOf(ground, ZColors.dark.card), greaterThan(1.2));
    for (final label in ['Zenith', 'Competition', 'Iron']) {
      expectTextsRead(tester, find.bySemanticsLabel(label).first);
    }
  });

  testWidgets('sets the highest level of cardio from 5 to 40', (tester) async {
    final stores = sampleStores();
    await _pump(tester, stores, size: const Size(390, 1500));
    expect(find.text('Weights'), findsOneWidget);
    expect(find.text('Cardio'), findsOneWidget);

    await tap(tester, 'Raise the highest level');
    expect(stores.profile.profile!.highestLevel, 21);
    await tap(tester, 'Lower the highest level');
    await tap(tester, 'Lower the highest level');
    expect(stores.profile.profile!.highestLevel, 19);

    for (final (level, label) in [
      (5, 'Lower the highest level'),
      (40, 'Raise the highest level'),
    ]) {
      await stores.profile.save(
        stores.profile.profile!.copyWith(highestLevel: level),
      );
      await _pump(tester, stores, size: const Size(390, 1500));
      await tester.tap(find.bySemanticsLabel(label), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(stores.profile.profile!.highestLevel, level);
    }
  });
}
