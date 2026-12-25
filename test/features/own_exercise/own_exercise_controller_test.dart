import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/domain/later_writer.dart';
import 'package:zenith/domain/exercise.dart';
import 'package:zenith/domain/muscle.dart';
import 'package:zenith/features/own_exercise/own_exercise_controller.dart';

import 'own_exercise_harness.dart';

OwnExerciseController _form({String name = ''}) =>
    OwnExerciseController(sampleStores().exercises, name: name);

void main() {
  test('says what is missing, in order', () {
    final form = _form();
    expect(form.missing, 'Give it a name');
    form.nameField.text = ' bench PRESS ';
    expect(form.missing, 'This name is taken');
    form.nameField.text = 'Zercher squat';
    expect(form.missing, 'Choose a main muscle');
    form.tapMuscle(Muscle.quads);
    expect(form.missing, 'Choose the equipment');
    form.equipment = Equipment.barbell;
    expect(form.missing, isNull);
  });

  test('the first main muscle leads on to the helpers', () {
    final form = _form();
    expect(form.mode, TapMode.main);
    expect(form.hint, 'Tap the main muscle');

    form.tapMuscle(Muscle.quads);
    expect(form.mode, TapMode.help);
    expect(form.hint, 'Tap the muscles that help, they count half');

    form
      ..tapMuscle(Muscle.glutes)
      ..tapMuscle(Muscle.core)
      ..tapMuscle(Muscle.glutes)
      ..tapMuscle(Muscle.glutes);
    expect(form.helpers, [Muscle.core, Muscle.glutes]);
  });

  test('the main muscle tapped again is not a helper', () {
    final form = _form()
      ..tapMuscle(Muscle.quads)
      ..tapMuscle(Muscle.quads);
    expect(form.hint, 'Quads is already the main muscle');
    expect(form.helpers, isEmpty);
    expect(form.main, Muscle.quads);

    form.mode = TapMode.main;
    expect(form.hint, 'Tap the main muscle');
    form.tapMuscle(Muscle.quads);
    expect(form.main, Muscle.quads);
    expect(form.mode, TapMode.main);
  });

  test('a helper chosen as main stops helping', () {
    final form = _form()
      ..tapMuscle(Muscle.quads)
      ..tapMuscle(Muscle.core)
      ..mode = TapMode.main
      ..tapMuscle(Muscle.core);

    expect(form.main, Muscle.core);
    expect(form.helpers, isEmpty);
    // The main muscle was changed, not chosen for the first time.
    expect(form.mode, TapMode.main);
  });

  test('cardio needs only a name and drops the muscles', () async {
    final stores = sampleStores();
    final form = OwnExerciseController(stores.exercises, name: 'Stair climber')
      ..tapMuscle(Muscle.quads)
      ..equipment = Equipment.barbell
      ..kind = ExerciseKind.cardio;

    expect(form.choices, [Equipment.machine, Equipment.bodyweight]);
    expect(form.equipment, isNull);
    expect(form.missing, isNull);

    final saved = stores.exercises.byId((await form.save())!)!;
    expect(saved.kind, ExerciseKind.cardio);
    expect(saved.main, isNull);
    expect(saved.helpers, isEmpty);
    expect(saved.logsLevel, isTrue);
  });

  test('cardio can go without a level', () async {
    final stores = sampleStores();
    final form = OwnExerciseController(stores.exercises, name: 'Walk')
      ..kind = ExerciseKind.cardio
      ..logsLevel = false;
    final id = (await form.save())!;
    expect(stores.exercises.byId(id)!.logsLevel, isFalse);

    final edit = OwnExerciseController(stores.exercises, editId: id);
    expect(edit.logsLevel, isFalse);
    // Strength has no switch, so the choice must not stay behind.
    edit
      ..kind = ExerciseKind.strength
      ..tapMuscle(Muscle.quads)
      ..equipment = Equipment.bodyweight;
    await edit.flush();
    expect(stores.exercises.byId(id)!.logsLevel, isTrue);
  });

  Future<(SampleStores, OwnExerciseController)> edited() async {
    final stores = sampleStores();
    final own = await stores.exercises.create(
      const OwnExerciseDraft(
        name: 'Zercher squat',
        main: Muscle.quads,
        helpers: [Muscle.core],
        equipment: Equipment.barbell,
        note: 'Pad',
        imagePath: '/a.jpg',
      ),
    );
    final form = OwnExerciseController(stores.exercises, editId: own.id);
    addTearDown(form.dispose);
    return (stores, form);
  }

  test('editing keeps its own name free and stores at once', () async {
    final (stores, form) = await edited();

    expect(form.editing, isTrue);
    expect(form.nameField.text, 'Zercher squat');
    expect(form.noteField.text, 'Pad');
    expect(form.imagePath, '/a.jpg');
    expect(form.helpers, [Muscle.core]);
    expect(form.missing, isNull);

    final count = stores.exercises.all.length;
    form.equipment = Equipment.dumbbell;
    await form.flush();
    final id = form.editId!;
    expect(stores.exercises.all, hasLength(count));
    expect(stores.exercises.byId(id)!.equipment, Equipment.dumbbell);

    form.nameField.text = 'Zercher squat low';
    expect(stores.exercises.byId(id)!.name, 'Zercher squat');
    await Future<void>.delayed(LaterWriter.pause * 1.5);
    expect(stores.exercises.byId(id)!.name, 'Zercher squat low');
    expect(form.missing, isNull);
    expect(await form.save(), isNull);
  });

  test('a name that will not do keeps the old one', () async {
    final (stores, form) = await edited();

    form.nameField.text = 'Bench press';
    form.equipment = Equipment.cable;
    await form.flush();

    expect(form.missing, 'This name is taken');
    final now = stores.exercises.byId(form.editId!)!;
    expect(now.name, 'Zercher squat');
    expect(now.equipment, Equipment.cable);
  });

  test('nothing is stored while the equipment is missing', () async {
    final (stores, form) = await edited();

    form
      ..kind = ExerciseKind.cardio
      ..kind = ExerciseKind.strength
      ..equipment = null;
    await form.flush();

    expect(form.missing, 'Choose the equipment');
    expect(
      stores.exercises.byId(form.editId!)!.equipment,
      isNot(Equipment.bodyweight),
    );
  });

  test('leaving takes everything back', () async {
    final (stores, form) = await edited();
    form
      ..nameField.text = 'Low squat'
      ..noteField.text = 'Belt'
      ..tapMuscle(Muscle.glutes);

    final left = form.leave()!;
    expect(left.name, 'Low squat');
    await left.undo();

    final now = stores.exercises.byId(form.editId!)!;
    expect(now.name, 'Zercher squat');
    expect(now.note, 'Pad');
  });

  test('leaving as it was opened says nothing', () async {
    final (stores, form) = await edited();
    expect(form.leave(), isNull);

    form.equipment = Equipment.cable;
    form.equipment = Equipment.barbell;

    expect(form.leave(), isNull);
    await pumpEventQueue();
    expect(stores.exercises.byId(form.editId!)!.equipment, Equipment.barbell);
  });

  test('a failed write says so and is tried again', () async {
    final stores = sampleStores(SampleVariant.failing);
    var failures = 0;
    final form = OwnExerciseController(
      stores.exercises,
      editId: 'lunge',
      onWriteFailed: () => failures++,
    );
    addTearDown(form.dispose);

    form.equipment = Equipment.cable;

    expect(await form.flush(), isFalse);
    expect(failures, 2);
    expect(form.equipment, Equipment.cable);
  });

  test('saves once however often it is asked', () async {
    final stores = sampleStores();
    final form = OwnExerciseController(stores.exercises, name: 'Row hard')
      ..kind = ExerciseKind.cardio;
    final count = stores.exercises.all.length;

    final ids = await Future.wait([form.save(), form.save()]);

    expect(ids.nonNulls, hasLength(1));
    expect(stores.exercises.all, hasLength(count + 1));
  });
}
