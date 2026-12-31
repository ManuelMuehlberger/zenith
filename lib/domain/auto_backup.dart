import 'package:flutter/foundation.dart';

import 'backup_contents.dart';

// policy: allow-public-api what the page of the automatic backup shows.
enum AutoBackupState {
  off,
  on,

  /// It was on, and then the data of the phone was replaced by a backup. The
  /// person has to say what counts.
  replaced,
}

/// The kinds of places that it can save in.
// policy: allow-public-api what a person chooses first.
enum BackupPlace {
  /// A WebDAV server.
  server,

  /// A folder that the iPhone keeps in a cloud, such as iCloud Drive.
  folder,

  /// A folder in the Google Drive of the person.
  googleDrive,

  /// The folder of the app in the OneDrive of the person.
  oneDrive,
}

/// Why nothing can be saved, or not all of it be shown.
// policy: allow-public-api what the page of the automatic backup shows.
enum AutoBackupIssue {
  /// No network, or no answer. It is tried again by itself, like all that
  /// follow up to [refused].
  offline,
  full,

  /// The folder is gone, or is another one than before.
  gone,

  /// The server cannot prove who it is.
  notSafe,

  /// Something else answers.
  strange,

  /// Saving works, but what another phone did cannot be shown.
  notShown,
  failed,

  /// Wrong name or password, or the right to the folder or the account was taken
  /// away.
  /// Nothing is tried before the person did something.
  refused,

  /// The server wants the password in a way that Zenith does not know.
  unsupported,

  /// The password of the data is not on this phone.
  locked,

  /// The phone cannot open what it kept.
  noSecrets;

  bool get needsPerson => index >= refused.index;
}

/// What was deleted, so much that it could be a mistake.
// policy: allow-public-api the question on the page.
@immutable
class MuchDeleted {
  const MuchDeleted({
    required this.isHere,
    this.workouts = 0,
    this.plans = 0,
    this.bodyWeights = 0,
    this.ownExercises = 0,
  });

  /// On this phone. Otherwise on another one.
  final bool isHere;
  final int workouts;

  /// Workouts to start.
  final int plans;
  final int bodyWeights;
  final int ownExercises;
}

// policy: allow-public-api a line in the list of phones.
typedef SavingPhone = ({String name, DateTime? savedAt, bool isThis});

/// Data that lies in a place.
// policy: allow-public-api what a person can join.
typedef FoundData = ({
  String id,
  int phones,
  DateTime savedAt,

  /// Whether a password has to be typed first.
  bool needsPassword,

  /// Whether this phone was saving there before. It just goes on.
  bool isKnown,
});

/// What a look at a place came to.
// policy: allow-public-api the first step of setting up.
sealed class ServerAnswer {
  const ServerAnswer();
}

// policy: allow-public-api a [ServerAnswer].
final class ServerFailed extends ServerAnswer {
  const ServerFailed(this.issue);
  final AutoBackupIssue issue;
}

/// It is not the address of a folder.
// policy: allow-public-api a [ServerAnswer].
final class AddressUnreadable extends ServerAnswer {
  const AddressUnreadable();
}

/// Without encryption on the way, and not in the own network.
// policy: allow-public-api a [ServerAnswer].
final class AddressNotSafe extends ServerAnswer {
  const AddressNotSafe();
}

/// Without encryption on the way, but in the own network. The person has to say
/// that this is fine.
// policy: allow-public-api a [ServerAnswer].
final class AddressIsOpen extends ServerAnswer {
  const AddressIsOpen();
}

/// It can be used. [data] is empty if nobody has saved there yet.
// policy: allow-public-api a [ServerAnswer].
final class ServerReached extends ServerAnswer {
  const ServerReached(this.data);
  final List<FoundData> data;
}

/// What is on this phone in another way than it will be, as the server counts
/// there.
// policy: allow-public-api shown before a phone joins.
@immutable
class DataDifferences {
  const DataDifferences({
    this.workouts = 0,
    this.bodyWeights = 0,
    this.plans = const [],
    this.exercises = const [],
    this.folders = const [],
    this.hasOtherSettings = false,
  });
  final int workouts;
  final int bodyWeights;

  /// Names of workouts to start, own exercises and folders.
  final List<String> plans;
  final List<String> exercises;
  final List<String> folders;
  final bool hasOtherSettings;

  bool get isEmpty =>
      workouts == 0 &&
      bodyWeights == 0 &&
      plans.isEmpty &&
      exercises.isEmpty &&
      folders.isEmpty &&
      !hasOtherSettings;
}

/// What joining would do.
// policy: allow-public-api shown before a phone joins.
@immutable
class JoinPreview {
  const JoinPreview({
    required this.contents,
    this.differs = const DataDifferences(),
    this.phones = const [],
    this.damaged = 0,
    this.hasPassword = false,
  });

  /// `onlyInBackup` goes from this phone to the server, and `onlyOnPhone` comes
  /// from there.
  final BackupContents contents;
  final DataDifferences differs;

  /// The names of the other phones.
  final List<String> phones;

  /// Files on the server that are not whole.
  final int damaged;
  final bool hasPassword;
}

/// What a step of setting up came to.
// policy: allow-public-api what the page says.
enum JoinEnd {
  done,

  /// Much would be deleted. See [AutoBackupSetup.question].
  asks,

  /// Something was changed on the phone meanwhile. There is a new preview.
  changed,

  /// Not while a workout runs.
  running,

  /// The phone could not copy its data first, so nothing was done.
  noCopy,

  /// The server failed, see [AutoBackupSetup.issue]. Nothing was done.
  server,

  /// No file on the server is whole.
  damaged,

  /// Written by a newer version of the app.
  tooNew,
  failed,
}

// policy: allow-public-api what became of a typed password.
enum UnlockEnd { open, wrong, damaged, tooNew, server, failed }

/// An earlier day that can be looked at.
// policy: allow-public-api a line in the list of earlier days.
typedef SavedDay = ({
  String id,
  DateTime savedAt,
  String? phone,

  /// What the phone had before it joined the others.
  bool isBeforeJoin,
});

// policy: allow-public-api what became of going back.
enum GoBackEnd {
  done,

  /// Something of this phone is nowhere else. It can be lost if the person says
  /// so.
  notSaved,
  noCopy,
  running,
  failed,
}
