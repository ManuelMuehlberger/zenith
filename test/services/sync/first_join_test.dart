import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/services/merge/merge_plan.dart';
import 'package:zenith/services/merge/merge_rows.dart';
import 'package:zenith/services/sync/differences.dart';
import 'package:zenith/services/sync/first_join.dart';
import 'package:zenith/services/sync/part.dart';
import 'package:zenith/services/sync/part_key.dart';
import 'package:zenith/services/sync/phone_parts.dart';

import '../merge/merge_fixtures.dart';
import '../merge/random_data.dart';

const _seeds = int.fromEnvironment('SEEDS', defaultValue: 300);
const _first = int.fromEnvironment('SEED');

String stamp(int time, [String writer = 'a']) =>
    '${'$time'.padLeft(9, '0')}-0000-${writer * 16}';

/// The book of a phone with [rows], as its first file has it.
Book bookOf(Rows rows, {int time = 1}) {
  final phone = PhoneParts.of(rows);
  return {
    for (final MapEntry(:key, :value) in phone.parts.entries)
      key: Part(stamp(time), value),
  };
}

JoinPlan joinOf(Rows place, Rows phone) =>
    planJoin(place: bookOf(place), phone: phone, stamp: stamp(2, 'b'));

/// What the place holds after the join, as rows.
Rows after(JoinPlan plan, Rows phone) => rowsOfBook(plan.book, bundled: phone);

DateTime dayOf(Row weight) {
  final at = DateTime.parse('${weight['timestamp']}');
  return DateTime(at.year, at.month, at.day);
}

List<Row> finished(Rows rows) => [
  for (final row in rows['Workout']!)
    if (row['status'] == 2) row,
];

List<Object?> setsOf(Rows rows, Object? workout) => [
  for (final entry in rows['WorkoutExercise']!)
    if (entry['workoutId'] == workout)
      for (final set in rows['WorkoutSet']!)
        if (set['workoutExerciseId'] == entry['id'])
          (set['actualReps'], set['actualWeight'], set['isCompleted'] ?? 0),
]..sort((a, b) => '$a'.compareTo('$b'));

void main() {
  test('only what is there in another way counts as replaced', () {
    final phone =
        (Data(user: 'b')
              ..plan('p', 'Push', slugs: ['squat'])
              ..weight('k', DateTime(2026), 80))
            .rows;
    Set<String> replacedBy(Data place) => joinOf(place.rows, phone).replaced;
    expect(
      replacedBy(
        Data()
          ..plan('q', 'push', slugs: ['squat'])
          ..workout('w')
          ..weight('l', DateTime(2026, 1, 1, 9), 81),
      ),
      {'plan/p', 'weight/k'},
    );
  });

  test('a weight that goes for another one of its day is deleted', () {
    final phone =
        (Data(user: 'b')
              ..weight('k', DateTime(2026), 80)
              ..weight('m', DateTime(2026, 1, 2), 79))
            .rows;
    final place = Data()..weight('l', DateTime(2026, 1, 1, 9), 81);
    final book = joinOf(place.rows, phone).book;
    expect(book['weight/k'], Part(stamp(2, 'b'), null));
    expect(book['weight/m']!.isGone, isFalse);
  });

  test('which machines take plates comes along where the place is silent', () {
    Map<String, Object?> machine(String slug, {required bool plates}) => {
      'gymId': 'main',
      'exerciseSlug': slug,
      'loadsPlates': plates ? 1 : 0,
    };
    final phone = Data(user: 'b')
      ..add('GymMachine', machine('leg-press', plates: false))
      ..add('GymMachine', machine('squat', plates: false));
    final place = Data()
      ..workout('w')
      ..add('GymMachine', machine('squat', plates: true));
    final now = after(joinOf(place.rows, phone.rows), phone.rows);
    expect(
      {for (final row in now['GymMachine']!) row['exerciseSlug']: row},
      {
        'leg-press': machine('leg-press', plates: false),
        'squat': machine('squat', plates: true),
      },
    );
  });

  group('by chance', () {
    for (var from = _first; from < _first + _seeds; from += 50) {
      test('nothing is lost on either side, seeds from $from', () {
        for (var seed = from; seed < from + 50; seed++) {
          final pair = RandomPair(seed);
          _check(pair.phone.rows, pair.backup.rows, 'seed $seed');
        }
      });
    }
  });
}

/// What is gone from the phone is counted, unless something is there for it.
void _checkReplaced(JoinPlan plan, Rows phone, String reason) {
  final after = _partsOf(plan, phone);
  for (final key in PhoneParts.of(phone).parts.keys) {
    final kind = kindOf(key);
    final isThing =
        kind == 'weight' ||
        key == lifeOf(rootOf(key)) &&
            {'plan', 'workout', 'exercise'}.contains(kind);
    if (!isThing || after.contains(key)) continue;
    expect(plan.replaced, contains(rootOf(key)), reason: '$reason: $key');
  }
}

Set<String> _partsOf(JoinPlan plan, Rows phone) =>
    PhoneParts.of(after(plan, phone)).parts.keys.toSet();

/// Looks at the rows alone: what is the same everywhere is not told, and what a
/// person would see to be another one is.
void _checkDiffers(Differences differs, Rows phone, Rows now, String reason) {
  Row? byId(String table, Row row) =>
      now[table]!.where((other) => other['id'] == row['id']).firstOrNull;
  final workouts = [
    for (final row in finished(phone))
      if (byId('Workout', row) case final other?)
        if (other['name'] != row['name'] ||
            other['notes'] != row['notes'] ||
            other['startedAt'] != row['startedAt'] ||
            !listEquals(setsOf(now, row['id']), setsOf(phone, row['id'])))
          row,
  ];
  expect(
    differs.workouts,
    greaterThanOrEqualTo(workouts.length),
    reason: reason,
  );
  final plans = [
    for (final row in phone['WorkoutTemplate']!)
      if (byId('WorkoutTemplate', row) case final other?)
        if (other['name'] != row['name']) row['name'],
  ];
  expect(differs.plans, containsAll(plans), reason: reason);
  for (final row in phone['UserData']!.take(1)) {
    final other = now['UserData']!.first;
    final isOther = [
      'name',
      'restSeconds',
    ].any((column) => other[column] != row[column]);
    if (isOther) expect(differs.hasOtherSettings, isTrue, reason: reason);
  }
}

void _check(Rows place, Rows phone, String reason) {
  final book = bookOf(place);
  final plan = joinOf(place, phone);
  final now = after(plan, phone);
  _checkDiffers(plan.differs, phone, now, reason);
  final isPlaceNew = !hasOwnData(place) && hasOwnData(phone);

  // The place keeps what it has, but for ready-made plans and the profile.
  final gone = {
    for (final key in book.keys)
      if (plan.book[key]!.isGone) rootOf(key),
  };
  final readyMade = {for (final plan in place['WorkoutTemplate']!) plan['id']};
  for (final root in gone) {
    if (kindOf(root) == 'entry') continue;
    if (isPlaceNew && {'profile', 'gym', 'machine'}.contains(kindOf(root))) {
      continue;
    }
    expect(kindOf(root), 'plan', reason: reason);
    expect(readyMade, contains(wordsOf(root)[1]), reason: reason);
  }
  for (final MapEntry(:key, :value) in book.entries) {
    final kind = kindOf(key);
    if (isPlaceNew && {'profile', 'gym', 'machine'}.contains(kind)) continue;
    if (kind == 'order' || plan.book[key]!.isGone) continue;
    expect(plan.book[key]!.value, value.value, reason: '$reason: $key');
  }

  List<Object?> ids(String table) => [for (final row in now[table]!) row['id']];
  // All workouts of the phone are there, with their sets if they were added.
  for (final row in finished(phone)) {
    final id = '${row['id']}';
    final own = ids('Workout').contains(id) ? id : otherId(id);
    expect(ids('Workout'), contains(own), reason: '$reason: workout $id');
    if (finished(place).any((other) => other['id'] == own)) continue;
    expect(setsOf(now, own), setsOf(phone, id), reason: '$reason: $id');
  }
  final days = {for (final row in place['WeightEntry']!) dayOf(row)};
  for (final row in phone['WeightEntry']!) {
    final isThere = ids('WeightEntry').contains(row['id']);
    expect(isThere || days.contains(dayOf(row)), isTrue, reason: reason);
  }
  // The same plan can have another name by now. Then that of the place counts.
  void names(String table, bool Function(Row row) isOwn, {String id = 'id'}) {
    final known = {for (final row in place[table]!) row[id]};
    final there = {for (final row in now[table]!) textKey(row['name'])};
    for (final row in phone[table]!) {
      if (!isOwn(row) || known.contains(row[id])) continue;
      if (known.contains(otherId('${row[id]}'))) continue;
      expect(there, contains(textKey(row['name'])), reason: '$reason: $table');
    }
  }

  names('WorkoutFolder', (_) => true);
  names('WorkoutTemplate', (_) => true);
  names(
    'Exercise',
    (row) => row['isCustom'] == 1 && row['isArchived'] != 1,
    id: 'slug',
  );

  _checkReplaced(plan, phone, reason);

  // A second join of the same phone finds everything there.
  final again = planJoin(place: plan.book, phone: now, stamp: stamp(3, 'c'));
  expect(
    {
      for (final MapEntry(:key, value: part) in again.book.entries)
        if (part != plan.book[key]) key: '${plan.book[key]} -> $part',
    },
    isEmpty,
    reason: '$reason: a second time',
  );
  expect(again.contents.hasNothingNew, isTrue, reason: reason);
  expect(again.contents.changed, 0, reason: reason);
}
