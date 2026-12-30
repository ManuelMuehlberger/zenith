import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/backup_contents.dart';

void main() {
  test('there is something new once any part of it is missing', () {
    expect(
      const BackupContents(inBoth: 3, onlyOnPhone: 2, changed: 1).hasNothingNew,
      isTrue,
    );
    for (final contents in const [
      BackupContents(onlyInBackup: 1),
      BackupContents(bodyWeights: 1),
      BackupContents(ownExercises: 1),
      BackupContents(plans: ['Push']),
    ]) {
      expect(contents.hasNothingNew, isFalse);
    }
  });

  test('a copy keeps everything that is not given', () {
    final all = BackupContents(
      onlyInBackup: 1,
      inBoth: 2,
      onlyOnPhone: 3,
      changed: 4,
      bodyWeights: 5,
      ownExercises: 6,
      plans: const ['Push'],
      lastWorkout: DateTime(2026),
    );
    final copy = all.copyWith(savedAt: DateTime(2027), isPhoneEmpty: true);

    expect(
      (
        copy.onlyInBackup,
        copy.inBoth,
        copy.onlyOnPhone,
        copy.changed,
        copy.bodyWeights,
        copy.ownExercises,
        copy.plans.single,
        copy.lastWorkout,
      ),
      (1, 2, 3, 4, 5, 6, 'Push', DateTime(2026)),
    );
    expect((copy.savedAt, copy.isPhoneEmpty), (DateTime(2027), true));
    expect(copy.copyWith().savedAt, DateTime(2027));
    expect(copy.copyWith().isPhoneEmpty, isTrue);
  });
}
