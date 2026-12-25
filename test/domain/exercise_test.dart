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

  test('alternatives prefer the movement, then the equipment, then use', () {
    ExerciseInfo info(
      String id,
      Equipment equipment, {
      List<Muscle> helpers = const [],
      Muscle main = Muscle.shoulders,
    }) => ExerciseInfo(
      id: id,
      name: id,
      kind: ExerciseKind.strength,
      equipment: equipment,
      main: main,
      helpers: helpers,
    );
    const press = [Muscle.triceps];
    final overhead = info('overhead', Equipment.barbell, helpers: press);
    // Most used first.
    final ranked = [
      info('face-pull', Equipment.cable, helpers: [Muscle.back]),
      info('upright-row', Equipment.barbell),
      info('machine-press', Equipment.machine, helpers: press),
      overhead,
      info('push-press', Equipment.barbell, helpers: press),
      info('bench', Equipment.barbell, helpers: press, main: Muscle.chest),
    ];
    List<String> ids({Set<String> without = const {}}) => [
      for (final other in closestAlternatives(
        overhead,
        ranked,
        without: without,
      ))
        other.id,
    ];

    expect(ids(), ['push-press', 'machine-press']);
    expect(ids(without: {'push-press'}), ['machine-press', 'upright-row']);
    expect(ids(without: {'push-press', 'machine-press', 'upright-row'}), [
      'face-pull',
    ]);
  });
}
