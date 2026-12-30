import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/exercise.dart';
import 'package:zenith/domain/muscle.dart';

void main() {
  test('an exercise and a draft start without muscles', () {
    final info = ExerciseInfo(
      id: 'treadmill',
      name: 'Treadmill',
      kind: ExerciseKind.cardio,
      equipment: Equipment.machine,
    );
    final draft = OwnExerciseDraft();

    expect(info.main, isNull);
    expect(info.helpers, isEmpty);
    expect(info.isOwn, isFalse);
    expect(info.logsLevel, isTrue);
    expect(info.loadsPlates, isFalse);
    expect(draft.logsLevel, isTrue);
    expect(draft.name, isEmpty);
    expect(draft.kind, ExerciseKind.strength);
  });

  test('the weight of an assisted pull-up helps', () {
    ExerciseInfo info(String id) => ExerciseInfo(
      id: id,
      name: id,
      kind: ExerciseKind.strength,
      equipment: Equipment.machine,
    );

    expect(info('assisted-pull-up').weightHelps, isTrue);
    expect(info('band-assisted-bench-press').weightHelps, isFalse);
    for (final id in ['pull-up', 'chin-up', 'bar-dip', 'assisted-dip']) {
      expect(info(id).liftsBody, isTrue, reason: id);
    }
    // Only a part of the body, or none that is known.
    for (final id in ['push-up', 'bench-dip', 'scap-pull-up', 'lat-pulldown']) {
      expect(info(id).liftsBody, isFalse, reason: id);
    }
  });

  test('a draft of an own exercise keeps what it gets', () {
    const draft = OwnExerciseDraft(main: Muscle.back, helpers: [Muscle.biceps]);

    expect(draft.main, Muscle.back);
    expect(draft.helpers, [Muscle.biceps]);
    expect(draft.equipment, isNull);
  });

  test('the part of an exercise is the one of its main muscle', () {
    const info = ExerciseInfo(
      id: 'row',
      name: 'Row',
      kind: ExerciseKind.strength,
      equipment: Equipment.cable,
      main: Muscle.back,
      parts: {Muscle.back: MusclePart.lats, Muscle.core: MusclePart.abs},
    );

    expect(info.part, MusclePart.lats);
    expect(info.alsoWorks, isEmpty);
    expect(
      const ExerciseInfo(
        id: 'curl',
        name: 'Curl',
        kind: ExerciseKind.strength,
        equipment: Equipment.cable,
        main: Muscle.biceps,
      ).part,
      isNull,
    );
  });
}
