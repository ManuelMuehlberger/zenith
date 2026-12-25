import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/domain/cover.dart';
import 'package:zenith/domain/exercise.dart';
import 'package:zenith/domain/history.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/domain/muscle.dart';
import 'package:zenith/domain/plan.dart';
import 'package:zenith/domain/profile.dart';

import '../../helpers/redesign_checks.dart';

/// The day the sample stands still on.
final today = DateTime(2026, 12, 22, 18);

SampleStores sampleStores([SampleVariant variant = SampleVariant.full]) =>
    SampleStores(variant: variant, now: () => today);

/// A page on sample stores.
Future<SampleStores> pumpPage(
  WidgetTester tester,
  Widget page, {
  SampleStores? stores,
  Size size = const Size(390, 1500),
  double textScale = 1,
  bool pounds = false,
}) async {
  final used = stores ?? sampleStores();
  if (pounds) {
    await used.profile.save(const Profile(name: 'Alex', unit: WeightUnit.lb));
  }
  await pumpZ(tester, page, stores: used, size: size, textScale: textScale);
  await tester.pumpAndSettle();
  return used;
}

Future<void> tapLabel(WidgetTester tester, Pattern label) async {
  final target = find.bySemanticsLabel(label).first;
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

ExerciseInfo exercise(
  String name, {
  Muscle main = Muscle.chest,
  ExerciseKind kind = ExerciseKind.strength,
}) => ExerciseInfo(
  id: name,
  name: name,
  kind: kind,
  equipment: Equipment.barbell,
  main: main,
);

/// A gain of [percent], from 50 kg, with a point [ago] days back for each of
/// [points].
ExerciseStrength strength(
  String name, {
  double? percent = 10,
  List<int> ago = const [40, 2],
  Muscle main = Muscle.chest,
  bool withBody = false,
}) => ExerciseStrength(
  exercise: exercise(name, main: main),
  points: [
    for (final (index, days) in ago.indexed)
      StrengthPoint(
        date: today.subtract(Duration(days: days)),
        percent: index == 0 ? 0 : percent ?? 0,
      ),
  ],
  firstKg: 50,
  fromKg: 50,
  toKg: 50 * (1 + (percent ?? 0) / 100),
  gainPercent: percent,
  withBody: withBody,
);

/// A workout of one exercise, [ago] days back.
ExerciseSession session(
  List<SetEntry> sets, {
  int ago = 2,
  bool inFrame = true,
  double oneRepMaxKg = 0,
  double bodyKg = 0,
}) => ExerciseSession(
  workout: PastWorkout(
    id: 'w$ago',
    name: 'Push day',
    style: CoverStyle.mosaic,
    color: CoverColor.orange,
    startedAt: today.subtract(Duration(days: ago)),
    minutes: 40,
    exercises: const [],
  ),
  sets: sets,
  best: sets.first,
  oneRepMaxKg: oneRepMaxKg,
  bodyKg: bodyKg,
  inFrame: inFrame,
);
