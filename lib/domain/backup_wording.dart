import 'backup_contents.dart';
import 'wording.dart';

const _thingsAndNames = 3;

/// `Backup from 3 December`. A file that does not say when it was saved is told
/// by its last workout. Null without one.
String? backupDateText(BackupContents backup, DateTime today) =>
    switch ((backup.savedAt, backup.lastWorkout)) {
      (final saved?, _) => 'Backup from ${monthDayText(saved, today)}',
      (null, final last?) => 'Last workout on ${monthDayText(last, today)}',
      _ => null,
    };

/// `31 body weights` and so on, only what there is.
List<String> _others(BackupContents backup) => [
  if (backup.bodyWeights > 0) countText(backup.bodyWeights, 'body weight'),
  if (backup.ownExercises == 1) '1 of your own exercises',
  if (backup.ownExercises > 1) '${backup.ownExercises} of your own exercises',
];

String _plansText(List<String> names) => switch (names.length) {
  1 => 'the workout ${names.single}',
  > _thingsAndNames => '${countText(names.length, 'workout')} to start',
  _ => 'the workouts ${listedText(names)}',
};

/// `a`, `a and b`, `a, b and c`.
// policy: allow-public-api also what the automatic backup says.
String listedText(List<String> parts) => parts.length < 2
    ? parts.join()
    : '${parts.take(parts.length - 1).join(', ')} and ${parts.last}';

/// What the most of what comes is, and whether that is one: `214 workouts`.
(String, bool) _most(BackupContents backup) {
  if (backup.onlyInBackup > 0) {
    return (
      countText(backup.onlyInBackup, 'workout'),
      backup.onlyInBackup == 1,
    );
  }
  if (_others(backup).firstOrNull case final first?) {
    return (first, first.startsWith('1 '));
  }
  final plans = backup.plans.length;
  return ('${countText(plans, 'workout')} to start', plans == 1);
}

/// `214 workouts come back`.
String backupTitle(BackupContents backup) {
  if (backup.hasNothingNew) {
    return backup.isPhoneEmpty
        ? 'Only your settings come back'
        : 'You have all of it already';
  }
  final (what, isOne) = _most(backup);
  return '$what ${isOne ? 'comes' : 'come'} back';
}

/// `214 workouts are back`, once it is done.
String backupDoneText(BackupContents backup) {
  if (backup.hasNothingNew) return 'Backup restored';
  final (what, isOne) = _most(backup);
  return '$what ${isOne ? 'is' : 'are'} back';
}

/// What comes besides [backupTitle], and what happens to the phone.
List<String> backupNotes(BackupContents backup) {
  if (backup.hasNothingNew) {
    return [if (!backup.isPhoneEmpty) 'There is nothing to add.'];
  }
  final others = [
    // The title says the first one if there are no workouts.
    ..._others(backup).skip(backup.onlyInBackup > 0 ? 0 : 1),
    if (backup.plans.isNotEmpty &&
        (backup.onlyInBackup > 0 || _others(backup).isNotEmpty))
      _plansText(backup.plans),
    if (backup.isPhoneEmpty) 'your settings',
  ];
  return [
    if (others.isNotEmpty) 'Also ${listedText(others)}.',
    if (!backup.isPhoneEmpty) 'Everything on this phone stays.',
    if (backup.changed == 1)
      '1 workout was changed since. The one on this phone stays.',
    if (backup.changed > 1)
      '${countText(backup.changed, 'workout')} were changed since. '
          'The ones on this phone stay.',
  ];
}

/// What is lost when the backup takes the place of everything.
String replaceText(BackupContents backup) {
  final lost = backup.onlyOnPhone;
  final own = countText(lost, 'workout');
  final inBackup = backup.inBoth + backup.onlyInBackup;
  if (backup.inBoth == 0) {
    return [
      if (lost == 0) 'Everything on this phone is deleted.',
      if (lost == 1) 'The workout on this phone is deleted.',
      if (lost > 1) 'The $own on this phone are deleted.',
      if (inBackup == 0) 'There are no workouts in the backup.',
      if (inBackup > 0)
        'Only the ${countText(inBackup, 'workout')} of the backup '
            '${inBackup == 1 ? 'is' : 'are'} left.',
    ].join(' ');
  }
  final changed = backup.changed;
  return [
    if (lost == 1)
      '1 workout on this phone is deleted. It is not in the backup.',
    if (lost > 1) '$own on this phone are deleted. They are not in the backup.',
    if (changed == 1) '1 workout goes back to how it was.',
    if (changed > 1)
      '${countText(changed, 'workout')} go back to how they were.',
    'Everything else will be as it is in the backup.',
  ].join(' ');
}
