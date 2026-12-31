import 'auto_backup.dart';
import 'backup_wording.dart';
import 'calendar.dart';
import 'stores.dart';
import 'wording.dart';

/// `today at 18:32`, `yesterday at 18:32`, `on 3 December`.
String _when(DateTime time, DateTime now) => switch (daysBetween(time, now)) {
  0 => 'today at ${timeOfDayText(time)}',
  1 => 'yesterday at ${timeOfDayText(time)}',
  _ => 'on ${monthDayText(time, now)}',
};

/// `the server`, in the middle of a sentence. The place is not known while the
/// phone does not give out how it is reached.
// policy: allow-public-api in all that is said about a place.
String placeWord(BackupPlace? place) => switch (place) {
  BackupPlace.server => 'the server',
  BackupPlace.folder => 'the folder',
  BackupPlace.googleDrive => 'Google Drive',
  BackupPlace.oneDrive => 'OneDrive',
  null => 'the place of the backup',
};

/// `on the server`.
String inPlace(BackupPlace? place) => switch (place) {
  BackupPlace.server => 'on ${placeWord(place)}',
  _ => 'in ${placeWord(place)}',
};

/// `on cloud.example`.
String whereSaved(BackupPlace? place, String? name) => switch ((place, name)) {
  (BackupPlace.server, final name?) => 'on $name',
  (BackupPlace.folder, final name?) => 'in the folder $name',
  _ => inPlace(place),
};

/// `Your own server`, where a person chooses.
String placeChoice(BackupPlace place) => switch (place) {
  BackupPlace.server => 'Your own server',
  BackupPlace.folder => 'iCloud Drive or another folder',
  BackupPlace.googleDrive => 'Google Drive',
  BackupPlace.oneDrive => 'OneDrive',
};

/// `Server`, beside its name.
String placeLabel(BackupPlace? place) => switch (place) {
  BackupPlace.server => 'Server',
  BackupPlace.folder => 'Folder',
  BackupPlace.googleDrive => 'Google Drive',
  BackupPlace.oneDrive => 'OneDrive',
  null => 'Place',
};

/// What to do where nothing is saved before the person did something.
String againLabel(AutoBackupIssue issue, BackupPlace? place) =>
    switch ((issue, place)) {
      (AutoBackupIssue.locked, _) => 'Enter it again',
      (AutoBackupIssue.noSecrets, _) || (_, null) => 'Set it up again',
      (_, BackupPlace.server) => 'Enter it again',
      (_, BackupPlace.folder) => 'Choose it again',
      (_, BackupPlace.googleDrive || BackupPlace.oneDrive) => 'Sign in again',
    };

String _upper(String text) => '${text[0].toUpperCase()}${text.substring(1)}';

/// `Saved today at 18:32`.
// policy: allow-public-api on the page and in the list of phones.
String savedText(DateTime? saved, DateTime now) =>
    saved == null ? 'Nothing saved yet' : 'Saved ${_when(saved, now)}';

/// The second line of the row in Profile. Null while it is off.
String? autoBackupRowText(AutoBackupStore backup, DateTime now) =>
    switch (backup.state) {
      AutoBackupState.off => null,
      AutoBackupState.replaced => 'Stopped, as a backup was restored',
      AutoBackupState.on when backup.question != null => 'Has a question',
      AutoBackupState.on when backup.issue?.needsPerson ?? false => issueTitle(
        backup.issue!,
        backup.place,
      ),
      AutoBackupState.on when backup.hasUnsaved => 'Not all saved yet',
      AutoBackupState.on => savedText(backup.savedAt, now),
    };

/// `Wrong name or password`.
String issueTitle(AutoBackupIssue issue, BackupPlace? place) => switch (issue) {
  AutoBackupIssue.offline => 'No connection to ${placeWord(place)}',
  AutoBackupIssue.full => switch (place) {
    BackupPlace.folder => 'No room left for the folder',
    _ => '${_upper(placeWord(place))} is full',
  },
  AutoBackupIssue.gone => switch (place) {
    BackupPlace.folder => 'This is not the folder from before',
    _ => 'The folder ${inPlace(place)} is gone',
  },
  AutoBackupIssue.notSafe => '${_upper(placeWord(place))} is not safe',
  AutoBackupIssue.strange => switch (place) {
    BackupPlace.server => 'This is no WebDAV folder',
    _ => "${_upper(placeWord(place))} can't be used",
  },
  AutoBackupIssue.notShown => "Changes of another phone can't be shown",
  AutoBackupIssue.failed => "Couldn't save",
  AutoBackupIssue.refused => switch (place) {
    BackupPlace.folder => 'Zenith may not open the folder',
    BackupPlace.googleDrive ||
    BackupPlace.oneDrive => 'Zenith has no access to ${placeWord(place)}',
    _ => 'Wrong name or password',
  },
  AutoBackupIssue.unsupported => switch (place) {
    BackupPlace.server => 'This server is not supported',
    BackupPlace.googleDrive ||
    BackupPlace.oneDrive => "This version can't use ${placeWord(place)}",
    _ => '${_upper(placeWord(place))} is not supported',
  },
  AutoBackupIssue.locked => 'The password of your data is missing',
  AutoBackupIssue.noSecrets => 'This phone lost the login',
};

/// What it means and what to do.
String issueText(AutoBackupIssue issue, BackupPlace? place) => switch (issue) {
  AutoBackupIssue.offline => 'Nothing is lost. Zenith tries again by itself.',
  AutoBackupIssue.full =>
    'Nothing more can be saved there. Make room, then save again.',
  AutoBackupIssue.gone => switch (place) {
    BackupPlace.folder =>
      'It was deleted, or belongs to another account, or its files are not '
          'here yet. Nothing is saved in another one by itself.',
    BackupPlace.googleDrive || BackupPlace.oneDrive =>
      'It was deleted, or belongs to another account. Nothing is saved in '
          'another one by itself.',
    _ => 'Check the address.',
  },
  AutoBackupIssue.notSafe =>
    "It can't prove that it is the right one, so nothing was sent.",
  AutoBackupIssue.strange => switch (place) {
    BackupPlace.server =>
      'Something else answers at this address. In a hotel or a train, open '
          'the page of the network first.',
    _ => 'Nothing is lost. Zenith tries again by itself.',
  },
  AutoBackupIssue.notShown => 'What you do here is still saved.',
  AutoBackupIssue.failed => 'Nothing is lost. Zenith tries again by itself.',
  AutoBackupIssue.refused => switch (place) {
    BackupPlace.folder => 'Nothing is saved until you choose it again.',
    BackupPlace.googleDrive ||
    BackupPlace.oneDrive => 'Nothing is saved until you sign in again.',
    _ => 'Nothing is saved until you enter them again.',
  },
  AutoBackupIssue.unsupported => switch (place) {
    BackupPlace.googleDrive || BackupPlace.oneDrive =>
      'Nothing is saved there. Update Zenith, or choose another place.',
    _ => 'It asks for the password in a way that Zenith does not know.',
  },
  AutoBackupIssue.locked =>
    'Nothing is saved until you enter it. The recovery key works too.',
  AutoBackupIssue.noSecrets => 'Nothing is saved until you set it up again.',
};

/// What is wrong, below what was typed or chosen. What it says elsewhere is
/// about data that was saved before.
String choiceProblem(AutoBackupIssue issue, BackupPlace place) =>
    switch (issue) {
      AutoBackupIssue.strange ||
      AutoBackupIssue.notSafe ||
      AutoBackupIssue.unsupported when place == BackupPlace.server =>
        '${issueTitle(issue, place)}. ${issueText(issue, place)}',
      _ => '${issueTitle(issue, place)}.',
    };

/// What to know before the first data goes to an empty place. If it [isMove],
/// the phone saved somewhere else before. Null if there is nothing to say.
String? emptyText(BackupPlace place, {required bool isMove}) => switch (place) {
  _ when isMove =>
    'From now on this phone saves there. Your other phones go on in the '
        'place from before, until you change it there too.',
  BackupPlace.server => null,
  BackupPlace.folder =>
    'If another phone already saves in this folder, wait until the Files '
        'app shows its files here, and then set it up.',
  BackupPlace.googleDrive || BackupPlace.oneDrive =>
    'If another phone already saves there, look whether it uses the same '
        'account. What it saved last can take a minute to show here.',
};

/// `12 workouts and 3 body weights were deleted`.
String deletedTitle(MuchDeleted deleted) {
  final (:text, :isOne) = _deleted(deleted);
  return '$text ${isOne ? 'was' : 'were'} deleted';
}

({String text, bool isOne}) _deleted(MuchDeleted deleted) {
  final parts = [
    if (deleted.workouts > 0) countText(deleted.workouts, 'workout'),
    if (deleted.plans > 0) '${countText(deleted.plans, 'workout')} to start',
    if (deleted.bodyWeights > 0) countText(deleted.bodyWeights, 'body weight'),
    if (deleted.ownExercises > 0)
      countText(deleted.ownExercises, 'own exercise'),
  ];
  return (
    text: parts.isEmpty ? 'A lot' : listedText(parts),
    isOne: parts.isEmpty || parts.length == 1 && parts.single.startsWith('1 '),
  );
}

String deletedText(MuchDeleted deleted, BackupPlace? place) => deleted.isHere
    ? 'On this phone, within a day. Should they go from ${placeWord(place)} '
          'and your other phones too? Until you answer they stay there.'
    : 'On another phone, within a day. Should they go here too? Until you '
          'answer they stay on this phone.';

/// `iPhone, saved today at 18:32` for data in a place.
String foundText(FoundData data, DateTime now) =>
    '${countText(data.phones, 'phone')}, '
    'last saved ${_when(data.savedAt, now)}';

/// `214 workouts come to this phone`.
String joinTitle(JoinPreview preview, {required bool phoneCounts}) {
  if (phoneCounts) return 'Use the backup everywhere?';
  return switch (preview.contents.onlyOnPhone) {
    0 => 'Put both together?',
    1 => '1 workout comes to this phone',
    final comes => '${countText(comes, 'workout')} come to this phone',
  };
}

/// Everything that joining would do, one sentence each.
List<String> joinNotes(
  JoinPreview preview,
  BackupPlace place, {
  required bool phoneCounts,
}) {
  final there = inPlace(place);
  final contents = preview.contents;
  final differs = _differsText(preview.differs);
  final comes = contents.onlyOnPhone;
  final goes = [
    if (contents.onlyInBackup > 0) countText(contents.onlyInBackup, 'workout'),
    if (contents.plans.isNotEmpty)
      '${countText(contents.plans.length, 'workout')} to start',
    if (contents.bodyWeights > 0)
      countText(contents.bodyWeights, 'body weight'),
    if (contents.ownExercises > 0)
      countText(contents.ownExercises, 'own exercise'),
  ];
  return [
    if (phoneCounts) ...[
      '${_upper(placeWord(place))} and all your phones get what this phone '
          'has now.',
      if (comes == 1) '1 workout is only $there. It is deleted.',
      if (comes > 1)
        '${countText(comes, 'workout')} are only $there. '
            'They are deleted.',
    ] else ...[
      if (goes.isNotEmpty)
        'From this phone ${listedText(goes)} '
            '${goes.length == 1 && goes.single.startsWith('1 ') ? 'goes' : 'go'} '
            'to ${placeWord(place)}.',
      if (differs != null)
        'Not the same on both: $differs. ${_upper(placeWord(place))} counts '
            'there.',
      if (!contents.isPhoneEmpty)
        'What was deleted on only one side comes back.',
    ],
    if (!contents.isPhoneEmpty)
      'What this phone has now is kept, so you can go back.',
    if (!preview.hasPassword)
      'The data has no password. Whoever can open the folder can read it.',
    if (preview.damaged > 0)
      "${countText(preview.damaged, 'file')} $there can't be read. "
          'Something may be missing.',
  ];
}

/// `2 workouts, the workout to start Push day and your settings`.
String? _differsText(DataDifferences differs) {
  String named(String one, String many, List<String> names) =>
      names.length == 1 ? '$one ${names.single}' : '${names.length} $many';
  final parts = [
    if (differs.workouts > 0) countText(differs.workouts, 'workout'),
    if (differs.bodyWeights > 0) countText(differs.bodyWeights, 'body weight'),
    if (differs.plans.isNotEmpty)
      named('the workout to start', 'workouts to start', differs.plans),
    if (differs.exercises.isNotEmpty)
      named('your exercise', 'of your own exercises', differs.exercises),
    if (differs.folders.isNotEmpty)
      named('the folder', 'folders', differs.folders),
    if (differs.hasOtherSettings) 'your settings',
  ];
  return parts.isEmpty ? null : listedText(parts);
}

/// Why the last step was not done. Null for what is not said like this.
({String title, String text})? endText(
  JoinEnd end,
  AutoBackupIssue? issue,
  BackupPlace place,
) => switch (end) {
  JoinEnd.done || JoinEnd.asks || JoinEnd.changed => null,
  JoinEnd.running => (
    title: 'Finish your workout first',
    text: 'Nothing was changed.',
  ),
  JoinEnd.noCopy => (
    title: "This phone can't copy its data",
    text:
        'Without a copy you could not go back, so nothing was changed. '
        'Look whether there is room on the phone.',
  ),
  JoinEnd.server => (
    title: issueTitle(issue ?? AutoBackupIssue.offline, place),
    text: 'Nothing was changed.',
  ),
  JoinEnd.damaged => (
    title: "The data ${inPlace(place)} can't be read",
    text: 'Nothing was changed, here or there.',
  ),
  JoinEnd.tooNew => (
    title: 'Update Zenith first',
    text: 'The data ${inPlace(place)} is from a newer version.',
  ),
  JoinEnd.failed => (title: "That didn't work", text: 'Nothing was changed.'),
};

String unlockText(UnlockEnd end, AutoBackupIssue? issue, BackupPlace place) =>
    switch (end) {
      UnlockEnd.open => '',
      UnlockEnd.wrong => 'Wrong password or recovery key.',
      UnlockEnd.damaged => "The data ${inPlace(place)} can't be read.",
      UnlockEnd.tooNew =>
        'The data ${inPlace(place)} is from a newer version. Update Zenith '
            'first.',
      UnlockEnd.server =>
        '${issueTitle(issue ?? AutoBackupIssue.offline, place)}.',
      UnlockEnd.failed => 'Not enough memory. Close other apps and try again.',
    };

/// `Sat 19 Dec at 18:32`.
String earlierDayTitle(SavedDay day, DateTime now) =>
    '${dayText(day.savedAt, now)} at ${timeOfDayText(day.savedAt)}';

String? earlierDayText(SavedDay day) => switch ((day.phone, day.isBeforeJoin)) {
  (final phone?, true) => '$phone, before it joined',
  (null, true) => 'Before a phone joined',
  (final phone, false) => phone,
};
