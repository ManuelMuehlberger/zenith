import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/exercise.dart';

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
}
