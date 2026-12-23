import 'package:flutter_test/flutter_test.dart';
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
    await edit.save();
    expect(stores.exercises.byId(id)!.logsLevel, isTrue);
  });

  test('editing keeps its own name free and updates', () async {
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

    expect(form.nameField.text, 'Zercher squat');
    expect(form.noteField.text, 'Pad');
    expect(form.imagePath, '/a.jpg');
    expect(form.helpers, [Muscle.core]);
    expect(form.missing, isNull);

    form.nameField.text = 'Zercher squat low';
    final count = stores.exercises.all.length;
    expect(await form.save(), own.id);
    expect(stores.exercises.all, hasLength(count));
    expect(stores.exercises.byId(own.id)!.name, 'Zercher squat low');
    form.dispose();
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
