import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/domain/exercise.dart';
import 'package:zenith/domain/muscle.dart';

import '../../helpers/redesign_checks.dart';

SampleStores sampleStores([SampleVariant variant = SampleVariant.full]) =>
    SampleStores(variant: variant, now: () => DateTime(2026, 12, 22, 18));

/// Shows [page] on [stores], tall enough for the whole list of the sample.
Future<SampleStores> pumpExercises(
  WidgetTester tester,
  Widget page, {
  SampleStores? stores,
  Size size = const Size(390, 1900),
}) async {
  final shown = stores ?? sampleStores();
  await pumpZ(tester, page, stores: shown, size: size);
  await tester.pumpAndSettle();
  return shown;
}

Future<void> tap(WidgetTester tester, String label) async {
  await tester.tap(find.bySemanticsLabel(label).first);
  await tester.pumpAndSettle();
}

/// An own exercise with everything an info page can show.
Future<ExerciseInfo> createOwn(
  SampleStores stores, {
  String name = 'Zercher squat',
  ExerciseKind kind = ExerciseKind.strength,
  String note = 'Pad on the bar',
  String? imagePath,
}) => stores.exercises.create(
  OwnExerciseDraft(
    name: name,
    kind: kind,
    main: kind == ExerciseKind.cardio ? null : Muscle.quads,
    helpers: kind == ExerciseKind.cardio ? const [] : const [Muscle.core],
    equipment: Equipment.barbell,
    note: note,
    imagePath: imagePath,
  ),
);

/// Lets a note go away, whose timer would else outlive the test.
Future<void> expireNotes(WidgetTester tester) =>
    tester.pump(const Duration(seconds: 6));
