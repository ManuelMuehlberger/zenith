import '../../domain/backup_contents.dart';
import '../../models/gym.dart';
import '../merge/merge_plan.dart';
import '../merge/merge_rows.dart';
import 'compare.dart';
import 'differences.dart';
import 'part.dart';
import 'part_key.dart';
import 'phone_parts.dart';
import 'show_target.dart';
import 'show_writes.dart';
import 'sync_schema.dart';

/// What the place and a phone with data of its own have together. The place
/// stays as it is, and the phone adds what is missing there.
// policy: allow-public-api what a phone that joins shows and writes.
final class JoinPlan {
  const JoinPlan(
    this.book,
    this.contents, {
    this.replaced = const {},
    this.differs = const Differences(),
  });

  /// The book of the place with the additions of the phone.
  final Book book;

  /// Counted as if the phone were a backup that is added to the place:
  /// `onlyInBackup` is what this phone adds, and `onlyOnPhone` what it gets.
  final BackupContents contents;

  /// Where the place counts, though the phone has something else.
  final Differences differs;

  /// What the phone has and the place has in another way: the same plan under
  /// another id, or another weight of the same day. It can go without a word.
  final Set<String> replaced;
}

/// Joins a phone with a place for the first time. No stamp says what of both is
/// newer, so this is adding a backup with the sides swapped, see [planMerge].
/// All that the phone adds is stamped with [stamp]. Throws a [FormatException]
/// if the phone has a time that cannot be read.
// policy: allow-public-api the first join of a phone with data.
JoinPlan planJoin({
  required Book place,
  required Rows phone,
  required String stamp,
}) {
  final there = rowsOfBook(place, bundled: phone);
  final known = {for (final row in there[_weights]!) row['id']};
  final merge = planMerge(
    phone: there,
    backup: {
      ...phone,
      // The same weight with another time is still the same one.
      _weights: [
        for (final row in phone[_weights]!)
          if (!known.contains(row['id'])) row,
      ],
    },
  );
  final joined = _joined(there, merge);
  _addWeights(joined, there: there, phone: phone);
  _addFolders(joined, phone);
  _addMachines(joined, phone);
  _chooseProfile(joined, there: there, phone: phone);
  final weights = {for (final row in joined[_weights]!) row['id']};
  return JoinPlan(
    {
      ..._changed(place, from: there, to: joined, stamp: stamp),
      // The health app of this phone would bring them back.
      for (final row in phone[_weights]!)
        if (!weights.contains(row['id']))
          partKey([weightTable.kind, '${row['id']}']): Part(stamp, null),
    },
    merge.contents,
    replaced: _replaced(joined, phone),
    differs: Differences.between(PhoneParts.of(phone), PhoneParts.of(joined)),
  );
}

/// Makes the place have what the phone has and nothing else, after a person
/// restored a backup that is to count everywhere. The other phones ask before
/// they delete much, and the files of the past stay.
// policy: allow-public-api the second answer after a restored backup.
JoinPlan planReplace({
  required Book place,
  required Rows phone,
  required String stamp,
}) {
  final there = rowsOfBook(place, bundled: phone);
  return JoinPlan(
    _changed(place, from: there, to: phone, stamp: stamp),
    planMerge(phone: there, backup: phone).contents,
  );
}

Book _changed(
  Book place, {
  required Rows from,
  required Rows to,
  required String stamp,
}) => {
  ...place,
  ...Comparison(
    book: place,
    shown: {
      ...PhoneParts.of(from).parts,
      for (final MapEntry(:key, value: part) in place.entries)
        if (kindOf(key) == orderKind) key: ?part.value,
    },
    phone: PhoneParts.of(to),
    stamp: stamp,
  ).find().parts,
};

/// Found by looking at both once more, not by asking the merge: whatever that
/// should have forgotten is not in here, and gets counted as lost.
Set<String> _replaced(Rows joined, Rows phone) {
  Set<Object?> all(String table, Object? Function(Row row) of) => {
    for (final row in joined[table]!) of(row),
  };
  Object? nameOf(Row row) => textKey(row['name']);
  final days = all(_weights, _dayOf);
  // As many exercises as well: with others in it, it is another plan.
  Object? planOf(Rows rows, Row plan) => (
    nameOf(plan),
    rows['WorkoutExercise']!
        .where((row) => row['workoutTemplateId'] == plan['id'])
        .length,
  );
  final plans = all(planTable.table, (row) => planOf(joined, row));
  final exercises = all(exerciseTable.table, nameOf);
  final workouts = all(workoutTable.table, (row) => row['id']);
  return {
    for (final row in phone[_weights]!)
      if (days.contains(_dayOf(row)))
        partKey([weightTable.kind, '${row['id']}']),
    for (final row in phone[planTable.table]!)
      if (plans.contains(planOf(phone, row)))
        partKey([planTable.kind, '${row['id']}']),
    for (final row in phone[exerciseTable.table]!)
      if (row['isArchived'] == 1 || exercises.contains(nameOf(row)))
        partKey([exerciseTable.kind, '${row['slug']}']),
    for (final row in phone[workoutTable.table]!)
      if (workouts.contains(otherId('${row['id']}')))
        partKey([workoutTable.kind, '${row['id']}']),
  };
}

const _weights = 'WeightEntry';

/// The rows that a phone would have that holds only [book]. The exercises of
/// the app are those of [bundled].
// policy: allow-public-api the place as if it were a phone.
Rows rowsOfBook(Book book, {required Rows bundled}) {
  final rows = <String, List<Row>>{
    for (final table in syncedTables) table: [],
    exerciseTable.table: [
      for (final row in bundled[exerciseTable.table]!)
        if (row['isCustom'] != 1) row,
    ],
  };
  final target = ShowTarget(book, PhoneParts.of(rows));
  for (final (:table, :row) in ShowWrites(
    target,
    newId: () => profileId,
  ).inserts) {
    final to = rows[table]!;
    // The database would number the switches in this order.
    to.add(table == switchTable.table ? {...row, 'id': to.length + 1} : row);
  }
  return rows;
}

Rows _joined(Rows there, MergePlan merge) {
  bool goes(Row entry) => merge.madeWay.contains(entry['workoutTemplateId']);
  final entries = {
    for (final row in there['WorkoutExercise']!)
      if (goes(row)) row['id'],
  };
  final joined = {
    ...there,
    planTable.table: [
      for (final row in there[planTable.table]!)
        if (!merge.madeWay.contains(row['id'])) row,
    ],
    'WorkoutExercise': [
      for (final row in there['WorkoutExercise']!)
        if (!goes(row)) row,
    ],
    'WorkoutSet': [
      for (final row in there['WorkoutSet']!)
        if (!entries.contains(row['workoutExerciseId'])) row,
    ],
  }.map((table, rows) => MapEntry(table, [...rows]));
  for (final (:table, :row) in merge.added) {
    joined[table]!.add(row);
  }
  return joined;
}

DateTime? _dayOf(Row weight) => dayOf(weight['timestamp']);

/// A backup only brings the last weight of a day. The phone keeps them all.
void _addWeights(Rows joined, {required Rows there, required Rows phone}) {
  final days = {for (final row in there[_weights]!) _dayOf(row)};
  final ids = {for (final row in joined[_weights]!) row['id']};
  joined[_weights]!.addAll([
    for (final row in phone[_weights]!)
      if (!days.contains(_dayOf(row)) && !ids.contains(row['id'])) row,
  ]);
}

/// A backup leaves empty folders out.
void _addFolders(Rows joined, Rows phone) {
  final folders = joined[folderTable.table]!;
  final names = {for (final row in folders) textKey(row['name'])};
  final ids = {
    for (final row in folders) ...[row['id'], otherId('${row['id']}')],
  };
  var next = folders.length;
  for (final row in phone[folderTable.table]!) {
    if (ids.contains(row['id']) || !names.add(textKey(row['name']))) continue;
    folders.add({...row, 'orderIndex': next++});
  }
}

/// Whether an exercise of the app takes plates, where the place says nothing.
void _addMachines(Rows joined, Rows phone) {
  final machines = joined['GymMachine']!;
  final known = {for (final row in machines) row['exerciseSlug']};
  final own = {
    for (final row in phone[exerciseTable.table]!)
      if (row['isCustom'] == 1) row['slug'],
  };
  for (final row in phone['GymMachine']!) {
    final slug = row['exerciseSlug'];
    if (own.contains(slug) || !known.add(slug)) continue;
    machines.add({...row, 'gymId': _gymOf(joined)});
  }
}

Object _gymOf(Rows rows) =>
    rows[gymTable.table]!.firstOrNull?['id'] ?? Gym.onlyId;

/// The place counts, unless nobody has used it yet: what a new phone was set up
/// with does not replace what a person chose long ago.
void _chooseProfile(Rows joined, {required Rows there, required Rows phone}) {
  final isPhoneOlder = !hasOwnData(there) && hasOwnData(phone);
  for (final table in [profileTable.table, gymTable.table]) {
    if (phone[table]!.isEmpty) continue;
    if (isPhoneOlder || joined[table]!.isEmpty) joined[table] = phone[table]!;
  }
  final gym = _gymOf(joined);
  joined['GymMachine'] = [
    for (final row in joined['GymMachine']!) {...row, 'gymId': gym},
  ];
}
