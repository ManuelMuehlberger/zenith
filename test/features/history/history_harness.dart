import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/dev/sample_library_stores.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/domain/cover.dart';
import 'package:zenith/domain/exercise.dart';
import 'package:zenith/domain/history.dart';
import 'package:zenith/domain/plan.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/domain/stores.dart';
import 'package:zenith/features/history/past_workout_controller.dart';
import 'package:zenith/ui/press.dart';

import '../../helpers/redesign_checks.dart';

/// The day of the pictures.
final sampleDay = DateTime(2026, 12, 22, 18);

SampleStores sampleStores([
  SampleVariant variant = SampleVariant.full,
  DateTime? now,
]) => SampleStores(variant: variant, now: () => now ?? sampleDay);

/// The workout of a day of December 2026.
PastWorkout december(AppStores stores, int day) => stores.history.workouts
    .firstWhere((w) => w.startedAt.month == 12 && w.startedAt.day == day);

PastWorkout stored(AppStores stores, String id) =>
    stores.history.workouts.firstWhere((w) => w.id == id);

/// A workout of its own, put into the sample history.
PastWorkout add(
  AppStores stores, {
  required String id,
  required DateTime at,
  String name = 'Run',
  List<PastExercise> exercises = const [],
  int? mood,
  String note = '',
}) {
  final workout = PastWorkout(
    id: id,
    name: name,
    style: CoverStyle.mosaic,
    color: CoverColor.white,
    startedAt: at,
    minutes: 30,
    exercises: exercises,
    mood: mood,
    note: note,
  );
  (stores.history as SampleHistoryStore).data.addWorkout(workout);
  return workout;
}

/// A cardio exercise with one set of ten minutes.
PastExercise cardio({bool logsLevel = true, int level = 5}) => PastExercise(
  id: 'cardio',
  exercise: ExerciseInfo(
    id: 'rower',
    name: 'Rower',
    kind: ExerciseKind.cardio,
    equipment: Equipment.machine,
    logsLevel: logsLevel,
  ),
  sets: [SetEntry.cardio(seconds: 600, level: level)],
);

Future<void> useLb(AppStores stores) =>
    stores.profile.save(const Profile(name: 'Alex', unit: WeightUnit.lb));

PastWorkoutController controllerOf(AppStores stores, String id) =>
    PastWorkoutController(
      history: stores.history,
      insights: stores.insights,
      id: id,
    );

/// Shows [child] on its own in a scrolling column of the width of a phone.
Future<void> pumpCard(
  WidgetTester tester,
  Widget child, {
  double textScale = 1,
  double width = 390,
}) => pumpZ(
  tester,
  SingleChildScrollView(
    child: Padding(padding: const EdgeInsets.all(12), child: child),
  ),
  size: Size(width, 900),
  textScale: textScale,
);

/// A button that opens what [open] shows, for the sheets.
Future<void> pumpOpener(
  WidgetTester tester,
  void Function(BuildContext) open, {
  double textScale = 1,
  Size size = referenceSize,
}) async {
  // A sheet of an earlier call would cover the button.
  await tester.pumpWidget(const SizedBox.shrink());
  await pumpZ(
    tester,
    Builder(
      builder: (context) =>
          TextButton(onPressed: () => open(context), child: const Text('Open')),
    ),
    size: size,
    textScale: textScale,
  );
  await tester.tap(find.text('Open'));
  await tester.pumpAndSettle();
}

Future<void> tap(WidgetTester tester, Pattern label) async {
  await tester.tap(find.bySemanticsLabel(label).first);
  await tester.pumpAndSettle();
}

/// Less or More of the stepper that says [said].
Finder stepper(String label, String said) => find.byWidgetPredicate(
  (w) => w is ZTap && w.label == label && w.value == said,
);

Future<void> step(WidgetTester tester, String label, String said) async {
  await tester.ensureVisible(stepper(label, said));
  await tester.tap(stepper(label, said));
  await tester.pumpAndSettle();
}
