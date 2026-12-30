import 'package:sqflite/sqflite.dart';

import '../domain/backup_contents.dart';
import '../models/exercise.dart';
import '../models/user_data.dart';
import '../models/workout.dart';
import '../models/workout_achievement.dart';
import '../models/workout_exercise.dart';
import '../models/workout_folder.dart';
import '../models/workout_set.dart';
import '../models/workout_template.dart';
import 'backup_merge.dart';
import 'database_helper.dart';
import 'database_safety.dart';
import 'merge/merge_plan.dart';
import 'merge/merge_rows.dart';
import 'merge/read_rows.dart';

/// When a backup was saved, as its name says: `zenith_backup_2026-12-30_14-05`,
/// or milliseconds in the names of earlier versions. Null for any other name
/// and for a time that is not there or still to come.
// policy: allow-public-api tells the person which backup it is.
DateTime? savedAtOf(String name, {required DateTime now}) {
  final time = RegExp(
    r'zenith_backup_(\d{4}-\d{2}-\d{2})_(\d{2})-(\d{2})',
  ).firstMatch(name);
  final milliseconds = RegExp(r'zenith_backup_(\d{13})(?!\d)').firstMatch(name);
  DateTime? at;
  if (time != null) {
    final text = '${time[1]} ${time[2]}:${time[3]}';
    at = DateTime.tryParse(text);
    // 31 February would become a day in March.
    if (at?.toIso8601String().startsWith(text.replaceFirst(' ', 'T')) != true) {
      return null;
    }
  } else if (milliseconds != null) {
    at = DateTime.fromMillisecondsSinceEpoch(int.parse(milliseconds[1]!));
  }
  // A phone on a journey can be a day ahead.
  final latest = now.add(const Duration(days: 1));
  return at == null || at.isAfter(latest) ? null : at;
}

/// A checked copy of a picked backup next to the database, compared with the
/// data on the phone. [close] removes the copy.
// policy: allow-public-api what the backup store asks the person about.
class PickedBackup {
  PickedBackup._(
    this._helper,
    this._files,
    this._backup,
    this._savedAt,
    this._onStep,
  );

  final DatabaseHelper _helper;
  final DatabaseFiles _files;
  final Rows _backup;
  final DateTime? _savedAt;
  final RestoreStep? _onStep;
  late MergePlan _plan;
  late BackupContents _contents;

  /// The numbers of what [add] will do.
  BackupContents get contents => _contents;

  /// Brings the staged copy to the schema of the app and compares it. Throws a
  /// [FormatException] if it has rows that the app could not read.
  static Future<PickedBackup> compare(
    DatabaseFiles files, {
    required DatabaseHelper helper,
    DateTime? savedAt,
    RestoreStep? onStep,
  }) async {
    await helper.upgradeCopy(files.staged);
    final copy = await openDatabase(
      files.staged,
      readOnly: true,
      singleInstance: false,
    );
    final Rows backup;
    try {
      backup = await readRows(copy);
    } finally {
      await copy.close();
    }
    final picked = PickedBackup._(helper, files, backup, savedAt, onStep);
    await picked._compare();
    return picked;
  }

  Future<void> _compare() async {
    final phone = await readRows(await _helper.database);
    try {
      _plan = planMerge(phone: phone, backup: _backup);
      _plan.added.forEach(_read);
      final isEmpty = !hasOwnData(phone);
      // Then all of the backup is restored, also what the phone would keep.
      final shown = isEmpty
          ? planMerge(phone: const {}, backup: _backup)
          : _plan;
      _contents = shown.contents.copyWith(
        savedAt: _savedAt,
        isPhoneEmpty: isEmpty,
      );
    } on TypeError catch (error) {
      throw FormatException('A row of the backup cannot be read: $error');
    }
  }

  /// One row that cannot be read would keep the app from starting.
  static void _read(TableRow added) {
    final row = added.row;
    switch (added.table) {
      case 'Exercise':
        Exercise.fromMap(row);
      case 'WorkoutFolder':
        WorkoutFolder.fromMap(row);
      case 'WorkoutTemplate':
        WorkoutTemplate.fromMap(row);
      case 'Workout':
        Workout.fromMap(row);
      case 'WorkoutExercise':
        WorkoutExercise.fromMap(row);
      case 'WorkoutSet':
        WorkoutSet.fromMap(row);
      case 'WorkoutAchievement':
        WorkoutAchievement.fromMap(row);
      case 'ExerciseSwitch':
        DateTime.parse(row['switchedAt']! as String);
      case 'WeightEntry':
        WeightEntry.fromMap(row);
    }
  }

  /// Adds what the phone lacks. After a [PhoneChangedException] nothing was
  /// added and [contents] is new.
  Future<AddedBackup> add() async {
    try {
      return await BackupMerge(
        database: await _helper.database,
        files: _files,
        onStep: _onStep,
      ).add(_plan, backup: _backup, staged: _files.staged);
    } on PhoneChangedException {
      await _compare();
      rethrow;
    }
  }

  Future<void> close() async {
    await DatabaseFiles.deleteIfExists(_files.staged);
    await DatabaseFiles.deleteSidecars(_files.staged);
  }
}
