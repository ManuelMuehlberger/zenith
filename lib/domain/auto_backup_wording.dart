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
      ),
      AutoBackupState.on when backup.hasUnsaved => 'Not all saved yet',
      AutoBackupState.on => savedText(backup.savedAt, now),
    };

/// `Wrong name or password`.
String issueTitle(AutoBackupIssue issue) => switch (issue) {
  AutoBackupIssue.offline => 'No connection to the server',
  AutoBackupIssue.full => 'The server is full',
  AutoBackupIssue.gone => 'The folder on the server is gone',
  AutoBackupIssue.notSafe => 'The server is not safe',
  AutoBackupIssue.strange => 'This is no WebDAV folder',
  AutoBackupIssue.notShown => "Changes of another phone can't be shown",
  AutoBackupIssue.failed => "Couldn't save",
  AutoBackupIssue.refused => 'Wrong name or password',
  AutoBackupIssue.unsupported => 'This server is not supported',
  AutoBackupIssue.locked => 'The password of your data is missing',
  AutoBackupIssue.noSecrets => 'The password is missing on this phone',
};

/// What it means and what to do.
String issueText(AutoBackupIssue issue) => switch (issue) {
  AutoBackupIssue.offline => 'Nothing is lost. Zenith tries again by itself.',
  AutoBackupIssue.full =>
    'Nothing more can be saved there. Make room, then save again.',
  AutoBackupIssue.gone => 'Check the address.',
  AutoBackupIssue.notSafe =>
    "It can't prove that it is the right one, so nothing was sent.",
  AutoBackupIssue.strange =>
    'Something else answers at this address. In a hotel or a train, open the '
        'page of the network first.',
  AutoBackupIssue.notShown => 'What you do here is still saved.',
  AutoBackupIssue.failed => 'Nothing is lost. Zenith tries again by itself.',
  AutoBackupIssue.refused => 'Nothing is saved until you enter them again.',
  AutoBackupIssue.unsupported =>
    'It asks for the password in a way that Zenith does not know.',
  AutoBackupIssue.locked =>
    'Nothing is saved until you enter it. The recovery key works too.',
  AutoBackupIssue.noSecrets => 'Nothing is saved until you enter it again.',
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

String deletedText(MuchDeleted deleted) => deleted.isHere
    ? 'On this phone, within a day. Should they go from the server and your '
          'other phones too? Until you answer they stay there.'
    : 'On another phone, within a day. Should they go here too? Until you '
          'answer they stay on this phone.';

/// `iPhone, saved today at 18:32` for data on a server.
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
List<String> joinNotes(JoinPreview preview, {required bool phoneCounts}) {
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
      'The server and all your phones get what this phone has now.',
      if (comes == 1) '1 workout is only on the server. It is deleted.',
      if (comes > 1)
        '${countText(comes, 'workout')} are only on the server. '
            'They are deleted.',
    ] else ...[
      if (goes.isNotEmpty)
        'From this phone ${listedText(goes)} '
            '${goes.length == 1 && goes.single.startsWith('1 ') ? 'goes' : 'go'} '
            'to the server.',
      if (differs != null)
        'Not the same on both: $differs. The server counts there.',
      if (!contents.isPhoneEmpty)
        'What was deleted on only one side comes back.',
    ],
    if (!contents.isPhoneEmpty)
      'What this phone has now is kept, so you can go back.',
    if (!preview.hasPassword)
      'The data has no password. Whoever can open the folder can read it.',
    if (preview.damaged > 0)
      "${countText(preview.damaged, 'file')} on the server can't be read. "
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
({String title, String text})? endText(JoinEnd end, AutoBackupIssue? issue) =>
    switch (end) {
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
        title: issueTitle(issue ?? AutoBackupIssue.offline),
        text: 'Nothing was changed.',
      ),
      JoinEnd.damaged => (
        title: "The data on the server can't be read",
        text: 'Nothing was changed, here or there.',
      ),
      JoinEnd.tooNew => (
        title: 'Update Zenith first',
        text: 'The data on the server is from a newer version.',
      ),
      JoinEnd.failed => (
        title: "That didn't work",
        text: 'Nothing was changed.',
      ),
    };

String unlockText(UnlockEnd end, AutoBackupIssue? issue) => switch (end) {
  UnlockEnd.open => '',
  UnlockEnd.wrong => 'Wrong password or recovery key.',
  UnlockEnd.damaged => "The data on the server can't be read.",
  UnlockEnd.tooNew =>
    'The data on the server is from a newer version. Update Zenith first.',
  UnlockEnd.server => '${issueTitle(issue ?? AutoBackupIssue.offline)}.',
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
