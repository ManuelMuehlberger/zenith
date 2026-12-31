import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/backup_contents.dart';
import 'package:zenith/domain/backup_wording.dart';

void main() {
  test('a list reads like a sentence', () {
    expect(listedText([]), '');
    expect(listedText(['a']), 'a');
    expect(listedText(['a', 'b']), 'a and b');
    expect(listedText(['a', 'b', 'c']), 'a, b and c');
  });

  final today = DateTime(2026, 12, 30);

  test('a backup is told by its date, else by its last workout', () {
    final last = DateTime(2025, 12, 1);
    expect(
      backupDateText(
        BackupContents(savedAt: DateTime(2026, 12, 3), lastWorkout: last),
        today,
      ),
      'Backup from 3 December',
    );
    expect(
      backupDateText(BackupContents(lastWorkout: last), today),
      'Last workout on 1 December 2025',
    );
    expect(backupDateText(const BackupContents(), today), isNull);
  });

  test('names what comes, only what there is', () {
    const all = BackupContents(
      onlyInBackup: 214,
      onlyOnPhone: 38,
      bodyWeights: 31,
      ownExercises: 2,
      plans: ['Push day', 'Legs'],
    );
    expect(backupTitle(all), '214 workouts come back');
    expect(backupDoneText(all), '214 workouts are back');
    expect(backupNotes(all), [
      'Also 31 body weights, 2 of your own exercises and the workouts '
          'Push day and Legs.',
      'Everything on this phone stays.',
    ]);
    expect(backupNotes(const BackupContents(onlyInBackup: 2, changed: 2)), [
      'Everything on this phone stays.',
      '2 workouts were changed since. The ones on this phone stay.',
    ]);
  });

  test('has the words for one', () {
    const one = BackupContents(
      onlyInBackup: 1,
      changed: 1,
      bodyWeights: 1,
      ownExercises: 1,
      plans: ['Legs'],
    );
    expect(backupTitle(one), '1 workout comes back');
    expect(backupDoneText(one), '1 workout is back');
    expect(backupNotes(one), [
      'Also 1 body weight, 1 of your own exercises and the workout Legs.',
      'Everything on this phone stays.',
      '1 workout was changed since. The one on this phone stays.',
    ]);
  });

  test('counts workouts to start when there are many', () {
    String also(int count) => backupNotes(
      BackupContents(
        onlyInBackup: 5,
        plans: [for (var i = 0; i < count; i++) 'P$i'],
      ),
    ).first;
    expect(also(3), 'Also the workouts P0, P1 and P2.');
    expect(also(4), 'Also 4 workouts to start.');
  });

  test('leads with something else when no workout comes', () {
    for (final (backup, title, done, note) in const [
      (
        BackupContents(bodyWeights: 1, ownExercises: 2),
        '1 body weight comes back',
        '1 body weight is back',
        'Also 2 of your own exercises.',
      ),
      (
        BackupContents(ownExercises: 12, plans: ['Legs']),
        '12 of your own exercises come back',
        '12 of your own exercises are back',
        'Also the workout Legs.',
      ),
      (
        BackupContents(plans: ['Legs']),
        '1 workout to start comes back',
        '1 workout to start is back',
        'Everything on this phone stays.',
      ),
      (
        BackupContents(plans: ['Legs', 'Push']),
        '2 workouts to start come back',
        '2 workouts to start are back',
        'Everything on this phone stays.',
      ),
    ]) {
      expect(backupTitle(backup), title);
      expect(backupDoneText(backup), done);
      expect(backupNotes(backup).first, note);
    }
  });

  test('says when there is nothing to add', () {
    const nothing = BackupContents(inBoth: 271, onlyOnPhone: 1);
    expect(backupTitle(nothing), 'You have all of it already');
    expect(backupNotes(nothing), ['There is nothing to add.']);
  });

  test('brings the settings to an empty phone', () {
    const backup = BackupContents(
      onlyInBackup: 271,
      bodyWeights: 58,
      isPhoneEmpty: true,
    );
    expect(backupNotes(backup), ['Also 58 body weights and your settings.']);
    const settings = BackupContents(isPhoneEmpty: true);
    expect(backupTitle(settings), 'Only your settings come back');
    expect(backupNotes(settings), isEmpty);
    expect(backupDoneText(settings), 'Backup restored');
  });

  test('replacing names what is lost', () {
    const rest = 'Everything else will be as it is in the backup.';
    for (final (backup, text) in const [
      (
        BackupContents(onlyInBackup: 214, onlyOnPhone: 38),
        'The 38 workouts on this phone are deleted. '
            'Only the 214 workouts of the backup are left.',
      ),
      (
        BackupContents(onlyInBackup: 1, onlyOnPhone: 1),
        'The workout on this phone is deleted. '
            'Only the 1 workout of the backup is left.',
      ),
      (
        BackupContents(),
        'Everything on this phone is deleted. '
            'There are no workouts in the backup.',
      ),
      (
        BackupContents(inBoth: 9, onlyOnPhone: 3, changed: 2),
        '3 workouts on this phone are deleted. They are not in the backup. '
            '2 workouts go back to how they were. $rest',
      ),
      (
        BackupContents(inBoth: 9, onlyOnPhone: 1, changed: 1),
        '1 workout on this phone is deleted. It is not in the backup. '
            '1 workout goes back to how it was. $rest',
      ),
      (BackupContents(inBoth: 9), rest),
    ]) {
      expect(replaceText(backup), text);
    }
  });
}
