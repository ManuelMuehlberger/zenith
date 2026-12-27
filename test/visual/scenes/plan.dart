import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/app/app_scope.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/domain/exercise.dart';
import 'package:zenith/domain/plan.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/features/plan/plan_page.dart';
import 'package:zenith/ui/training.dart';

import '../../helpers/cover_picture.dart';
import '../scene.dart';

Widget _plan() => const PlanPage(planId: 'push-day');

Widget _new() => const PlanPage();

Future<void> _tap(WidgetTester tester, String label) async {
  await tester.tap(find.bySemanticsLabel(label).first);
  await tester.pumpAndSettle();
}

/// A new workout with a name and two exercises, not yet saved by its button.
Future<void> _named(WidgetTester tester) async {
  await tester.enterText(find.byType(TextField), 'Push day');
  await tester.pumpAndSettle();
  await _tap(tester, 'Add exercises');
  await _tap(tester, 'Add Bench press');
  await _tap(tester, 'Add Front squat');
  await _tap(tester, 'Add 2 exercises');
}

Future<void> _menu(WidgetTester tester) =>
    _tap(tester, 'Cover, folder and more');

Future<void> _sets(WidgetTester tester) =>
    _tap(tester, 'Bench press, 4 × 8, 60 kg');

Future<void> _eachSet(WidgetTester tester) async {
  await _sets(tester);
  await _tap(tester, 'Each set');
}

Future<void> _kinds(WidgetTester tester) async {
  await addKinds(AppScope.of(tester.element(find.byType(PlanPage))));
  await tester.pumpAndSettle();
  await _tap(tester, 'Bench press, 4 × 8, 60 kg');
}

Finder _field(String label) =>
    find.byWidgetPredicate((w) => w is NumberField && w.label == label);

/// A tap on the number of the field [label].
Future<void> _tapField(WidgetTester tester, String label) async {
  final field = tester.getRect(_field(label));
  await tester.tapAt(field.centerLeft + const Offset(30, 0));
  await tester.pumpAndSettle();
}

const _third = 'Set 3, 60 kg × 8';

Future<void> _open(WidgetTester tester) async {
  await _eachSet(tester);
  await _tap(tester, 'Fixed');
  await _tap(tester, _third);
}

Future<void> _warmUpOpen(WidgetTester tester) async {
  await _kinds(tester);
  await _tap(tester, 'Fixed');
  await _tap(tester, 'Warm-up, 40 kg × 10');
}

/// The weight of last time, which stands flat.
Future<void> _flatOpen(WidgetTester tester) async {
  await _eachSet(tester);
  await _tap(tester, 'Set 3, 60 kg × 8');
}

Future<void> _climbsOpen(WidgetTester tester) async {
  await _climbsEach(tester);
  await _tap(tester, 'Set 2, 60 kg × 8 to 12');
}

/// The wheel while a finger turns the weight.
Future<void> _turning(WidgetTester tester) async {
  await _open(tester);
  final finger = await tester.startGesture(tester.getCenter(_field('Weight')));
  for (var i = 0; i < 6; i++) {
    await finger.moveBy(const Offset(0, -16));
    await tester.pump(const Duration(milliseconds: 50));
  }
  await tester.pump(const Duration(milliseconds: 300));
}

Future<void> _weightPicker(WidgetTester tester) async {
  await _open(tester);
  await _tapField(tester, 'Weight');
}

Future<void> _repsPicker(WidgetTester tester) async {
  await _open(tester);
  await _tapField(tester, 'Reps');
}

/// Pull-ups, to which nothing is added.
Future<void> _bodyweight(WidgetTester tester) async {
  final stores = AppScope.of(tester.element(find.byType(PlanPage)));
  final plan = stores.plans.plans.firstWhere((plan) => plan.id == 'push-day');
  final info = stores.exercises.all.firstWhere((e) => e.name == 'Pull-up');
  await stores.plans.savePlan(
    WorkoutPlan(
      id: plan.id,
      name: plan.name,
      style: plan.style,
      color: plan.color,
      exercises: [
        PlannedExercise(
          id: 'new',
          exercise: info,
          restSeconds: 90,
          way: WeightWay.fixed,
          sets: List.filled(3, const SetEntry.strength(reps: 8, kg: 0)),
        ),
      ],
    ),
  );
  await tester.pumpAndSettle();
  await _tap(tester, 'Pull-up, 3 × 8');
  await _tap(tester, 'Each set');
  await _tap(tester, 'Set 2, 8 reps');
}

Future<void> _tenSets(WidgetTester tester) async {
  await _eachSet(tester);
  await _tap(tester, 'Fixed');
  for (var i = 0; i < 6; i++) {
    await tester.ensureVisible(find.bySemanticsLabel('Add a set'));
    await _tap(tester, 'Add a set');
  }
}

Future<void> _hugeText(WidgetTester tester) async {
  tester.platformDispatcher.textScaleFactorTestValue = 2;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  await tester.pumpAndSettle();
  await _sets(tester);
  for (final label in ['Each set', 'Fixed', _third]) {
    await tester.ensureVisible(find.bySemanticsLabel(label));
    await tester.pumpAndSettle();
    await _tap(tester, label);
  }
}

Future<void> _undo(WidgetTester tester) async {
  await _open(tester);
  await _tap(tester, 'Remove set 3');
}

Future<void> _cover(WidgetTester tester) =>
    _tap(tester, 'Change cover, now Mosaic');

Future<void> _coverAs(WidgetTester tester, String style, String color) async {
  await _cover(tester);
  await _tap(tester, style);
  await _tap(tester, color);
}

Future<void> _bloom(WidgetTester tester) => _coverAs(tester, 'Bloom', 'peach');

Future<void> _horizon(WidgetTester tester) =>
    _coverAs(tester, 'Horizon', 'night');

Future<void> _rings(WidgetTester tester) => _coverAs(tester, 'Rings', 'steel');

Future<void> _thread(WidgetTester tester) =>
    _coverAs(tester, 'Thread', 'white');

Future<void> _braid(WidgetTester tester) => _coverAs(tester, 'Braid', 'steel');

/// A drawn landscape stands for a picture of one's own.
Future<String?> _drawn() async {
  final path = '${Directory.systemTemp.path}/cover_scene.bmp';
  writeCoverPicture(path, width: 640, height: 480);
  return path;
}

Widget _pictured() => const PlanPage(planId: 'push-day', pickImage: _drawn);

/// The file is read outside the clock of the test.
Future<void> _read(WidgetTester tester) async {
  for (var round = 0; round < 5; round++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pumpAndSettle();
  }
}

Future<void> _ownPictureSheet(WidgetTester tester) async {
  await _cover(tester);
  await _tap(tester, 'Your own picture');
  await _read(tester);
}

Future<void> _ownPicture(WidgetTester tester) async {
  await _ownPictureSheet(tester);
  await _tap(tester, 'Done');
  await _read(tester);
}

Future<void> _climbs(WidgetTester tester) async {
  await _sets(tester);
  await _tap(tester, 'Climbs');
}

Future<void> _climbsEach(WidgetTester tester) async {
  await _climbs(tester);
  await _tap(tester, 'Each set');
}

Future<void> _range(WidgetTester tester) async {
  await _climbs(tester);
  await _tap(tester, '8 to 12 reps, change the range');
}

Future<void> _ways(WidgetTester tester) async {
  await _sets(tester);
  await _tap(tester, 'What the three mean');
}

Future<void> _fixed(WidgetTester tester) async {
  await _sets(tester);
  await _tap(tester, 'Fixed');
}

/// The list of the page with a range, after the sheet is closed.
Future<void> _climbsList(WidgetTester tester) async {
  await _climbs(tester);
  await tester.tapAt(const Offset(20, 20));
  await tester.pumpAndSettle();
}

/// An exercise that was never done.
Future<void> _neverDone(WidgetTester tester) async {
  final stores = AppScope.of(tester.element(find.byType(PlanPage)));
  final plan = stores.plans.plans.firstWhere((plan) => plan.id == 'push-day');
  final squat = stores.exercises.all.firstWhere((e) => e.name == 'Plank');
  await stores.plans.savePlan(
    WorkoutPlan(
      id: plan.id,
      name: plan.name,
      style: plan.style,
      color: plan.color,
      exercises: [
        PlannedExercise(
          id: 'new',
          exercise: ExerciseInfo(
            id: 'own',
            name: 'Zercher squat',
            kind: squat.kind,
            equipment: Equipment.barbell,
          ),
          restSeconds: 120,
          sets: List.filled(3, const SetEntry.strength(reps: 8, kg: 0)),
        ),
      ],
    ),
  );
  await tester.pumpAndSettle();
  await _tap(tester, 'Zercher squat, 3 × 8');
}

Future<void> _pounds(WidgetTester tester) async {
  final profile = AppScope.of(tester.element(find.byType(PlanPage))).profile;
  await profile.save(profile.profile!.copyWith(unit: WeightUnit.lb));
  await tester.pumpAndSettle();
  await _tap(tester, 'Bench press, 4 × 8, 132.5 lb');
  await _tap(tester, 'Climbs');
}

Future<void> _largeText(WidgetTester tester) async {
  tester.platformDispatcher.textScaleFactorTestValue = 1.6;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  await tester.pumpAndSettle();
  await _climbs(tester);
}

const planScenes = <Scene>[
  Scene('plan-sets--climbs', page: _plan, act: _climbs),
  Scene('plan-sets--climbs-320', page: _plan, act: _climbs, width: 320),
  Scene('plan-sets--climbs-each', page: _plan, act: _climbsEach),
  Scene('plan-sets--range', page: _plan, act: _range),
  Scene('plan-sets--fixed', page: _plan, act: _fixed),
  Scene('plan-sets--ways', page: _plan, act: _ways),
  Scene('plan-sets--never-done', page: _plan, act: _neverDone),
  Scene('plan-sets--climbs-lb', page: _plan, act: _pounds),
  Scene('plan-sets--climbs-large', page: _plan, act: _largeText),
  Scene('plan--climbs', page: _plan, act: _climbsList),
  Scene('plan', page: _plan),
  Scene('plan-new', page: _new, variant: SampleVariant.empty),
  Scene('plan-new--named', page: _new, act: _named),
  Scene('plan--menu', page: _plan, act: _menu),
  Scene('plan-sets', page: _plan, act: _sets),
  Scene('plan-sets--each-set', page: _plan, act: _eachSet),
  Scene('plan-sets--kinds', page: _plan, act: _kinds),
  Scene('plan-sets--open', page: _plan, act: _open),
  Scene('plan-sets--open-warm-up', page: _plan, act: _warmUpOpen),
  Scene('plan-sets--open-flat', page: _plan, act: _flatOpen),
  Scene('plan-sets--open-climbs', page: _plan, act: _climbsOpen),
  Scene('plan-sets--open-turning', page: _plan, act: _turning, still: true),
  Scene('plan-sets--open-weight', page: _plan, act: _weightPicker),
  Scene('plan-sets--open-reps', page: _plan, act: _repsPicker),
  Scene('plan-sets--open-bodyweight', page: _plan, act: _bodyweight),
  Scene('plan-sets--open-ten', page: _plan, act: _tenSets),
  Scene('plan-sets--open-huge', page: _plan, act: _hugeText, width: 320),
  Scene('plan-sets--open-undo', page: _plan, act: _undo, still: true),
  Scene('plan-cover', page: _plan, act: _cover),
  Scene('plan-cover--own-picture', page: _pictured, act: _ownPictureSheet),
  Scene('plan--own-picture', page: _pictured, act: _ownPicture),
  Scene('plan-cover--bloom-peach', page: _plan, act: _bloom),
  Scene('plan-cover--horizon-night', page: _plan, act: _horizon),
  Scene('plan-cover--rings-steel', page: _plan, act: _rings),
  Scene('plan-cover--thread-white', page: _plan, act: _thread),
  Scene('plan-cover--braid-steel', page: _plan, act: _braid),
];
