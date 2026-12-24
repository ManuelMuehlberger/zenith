import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/domain/muscle.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/features/volume/volume_page.dart';

import '../../helpers/redesign_checks.dart';

/// The day the sample stands still on.
final today = DateTime(2026, 12, 22, 18);

SampleStores sampleStores([SampleVariant variant = SampleVariant.full]) =>
    SampleStores(variant: variant, now: () => today);

/// The page on sample stores.
Future<SampleStores> pumpVolume(
  WidgetTester tester, {
  SampleVariant variant = SampleVariant.full,
  Muscle? muscle,
  Size size = const Size(390, 1700),
  double textScale = 1,
  bool pounds = false,
}) async {
  final stores = sampleStores(variant);
  if (pounds) {
    await stores.profile.save(const Profile(name: 'Alex', unit: WeightUnit.lb));
  }
  await pumpZ(
    tester,
    VolumePage(muscle: muscle),
    stores: stores,
    size: size,
    textScale: textScale,
  );
  await tester.pumpAndSettle();
  return stores;
}

Future<void> tapLabel(WidgetTester tester, Pattern label) async {
  final target = find.bySemanticsLabel(label).first;
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

Future<void> chooseTimeframe(
  WidgetTester tester, {
  required String now,
  required String next,
}) async {
  await tapLabel(tester, 'Timeframe, now $now. Change it');
  await tapLabel(tester, next);
}
