import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/auto_backup.dart';

void main() {
  test('only what the person can change waits for the person', () {
    expect(
      [
        for (final issue in AutoBackupIssue.values)
          if (issue.needsPerson) issue,
      ],
      [
        AutoBackupIssue.refused,
        AutoBackupIssue.unsupported,
        AutoBackupIssue.locked,
        AutoBackupIssue.noSecrets,
      ],
    );
  });

  test('a single difference is one', () {
    expect(const DataDifferences().isEmpty, isTrue);
    for (final one in const [
      DataDifferences(workouts: 1),
      DataDifferences(bodyWeights: 1),
      DataDifferences(plans: ['Push']),
      DataDifferences(exercises: ['Sled']),
      DataDifferences(folders: ['Gym']),
      DataDifferences(hasOtherSettings: true),
    ]) {
      expect(one.isEmpty, isFalse);
    }
  });
}
