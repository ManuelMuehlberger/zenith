import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/services/exercise_switch_service.dart';
import 'package:zenith/services/sync/compare.dart';
import 'package:zenith/services/sync/part.dart';
import 'package:zenith/services/sync/part_key.dart';
import 'package:zenith/services/sync/phone_parts.dart';
import 'package:zenith/services/sync/stamp.dart';

import 'random_edits.dart';
import 'sync_phones.dart';

void main() {
  final lab = PhoneLab();
  late TestPhone phone;
  late RandomEdits edits;
  var book = <String, Part>{};
  var shown = <String, String>{};
  var count = 0;
  final writer = 'a' * 16;

  setUp(() async {
    await lab.setUp();
    phone = await lab.phone('a');
    book = {};
    shown = {};
    edits = RandomEdits(Random(5), Diary(), () => DateTime(2026, 5, 1, 18));
    await setUpProfile(phone);
  });
  tearDown(lab.tearDown);

  /// Notes what was changed and returns it.
  Future<Book> note({
    Deletions deletions = Deletions.write,
    Set<String> held = const {},
  }) async {
    final changes = Comparison(
      book: book,
      shown: shown,
      phone: PhoneParts.of(await phone.rows),
      stamp: Stamp.next(
        now: DateTime.fromMillisecondsSinceEpoch(++count),
        writer: writer,
      ),
      deletions: deletions,
      held: held,
    ).find();
    book.addAll(changes.parts);
    shown = changes.shown;
    return changes.parts;
  }

  Set<String> kinds(Book changes) => {
    for (final key in changes.keys)
      key.split('/').length == 3 && kindOf(key) != 'order'
          ? '${kindOf(key)} ${key.split('/').last}'
          : kindOf(key),
  };

  Future<Set<String>> kindsAfter(String edit) async {
    await edits.change(phone, edit);
    return kinds(await note());
  }

  test('sees every way the app writes, and only what it changed', () async {
    await edits.change(phone, 'exercise');
    await edits.change(phone, 'plan');
    await edits.change(phone, 'folder');
    await edits.change(phone, 'finish');
    expect(await note(), isNotEmpty);
    expect(await note(), isEmpty, reason: 'nothing was changed');

    expect(await kindsAfter('savePlanAgain'), isEmpty);
    expect(await kindsAfter('renamePlan'), {'plan name', 'plan life'});
    expect(await kindsAfter('mood'), {'workout mood', 'workout life'});
    expect(await kindsAfter('minutes'), {'workout time', 'workout life'});
    expect(await kindsAfter('weight'), {'weight'});
    // Around all the DAOs, as an upgrade writes.
    await phone.db.rawUpdate("UPDATE WorkoutTemplate SET notes = 'raw'");
    expect(await note().then(kinds), {'plan about', 'plan life'});
    await phone.run(
      () => ExerciseSwitchService.instance.record(
        workoutId: 'w',
        from: 'squat',
        to: 'pull-up',
        at: DateTime(2026),
      ),
    );
    expect(await note().then(kinds), containsAll(['switch', 'bundled']));
    // A workout that starts is not in the book, and is once it is finished.
    for (var i = 0; i < 9; i++) {
      await edits.change(phone, 'start');
    }
    expect(await phone.db.query('Workout', where: 'status = 1'), hasLength(1));
    expect(await note(), isEmpty);
    expect(await kindsAfter('finish'), contains('workout life'));
  });

  test('every kind of change is seen at some time', () async {
    final seen = <String>{};
    for (var i = 0; i < 400; i++) {
      final edit = await edits.change(phone);
      if ((await note()).isNotEmpty) seen.add(edit);
    }
    expect(
      seen,
      // The first only changes something with the others before it.
      RandomEdits.kinds.toSet()..removeAll(['savePlanAgain', 'start']),
    );
  });

  test('one stamp for all that is found at once', () async {
    await edits.change(phone, 'plan');
    final stamps = {
      for (final MapEntry(:key, :value) in (await note()).entries)
        if (kindOf(key) != 'bundled') value.stamp,
    };
    expect(stamps, hasLength(1));
  });

  group('a plan', () {
    late String id;
    setUp(() async {
      while ((await phone.db.query('WorkoutExercise')).length < 2) {
        await phone.db.delete('WorkoutTemplate');
        await phone.db.delete('WorkoutExercise');
        await edits.change(phone, 'plan');
      }
      id = (await phone.db.query('WorkoutTemplate')).single['id']! as String;
      await note();
    });

    test('that is deleted is gone, its exercises stay for an undo', () async {
      await edits.change(phone, 'deletePlan');
      final changes = await note();
      expect(changes.keys, ['plan/$id/life']);
      expect(changes['plan/$id/life']!.isGone, isTrue);
      expect(await note(), isEmpty);

      await edits.change(phone, 'undo');
      final back = await note();
      expect(back.keys, ['plan/$id/life']);
      expect(back['plan/$id/life']!.isGone, isFalse);
    });

    test('in a new order is one change of the order', () async {
      final rows = await phone.db.query(
        'WorkoutExercise',
        orderBy: 'orderIndex',
      );
      for (final (index, row) in rows.reversed.indexed) {
        await phone.db.update(
          'WorkoutExercise',
          {'orderIndex': index},
          where: 'id = ?',
          whereArgs: [row['id']],
        );
      }
      final changes = await note();
      expect(changes.keys, {'order/entries/plan/$id', 'plan/$id/life'});
    });

    test('that only gets another number is not changed', () async {
      await phone.db.rawUpdate(
        'UPDATE WorkoutExercise SET orderIndex = orderIndex * 5 + 3',
      );
      expect(await note(), isEmpty);
    });

    test('that is gone waits, or comes back, if that is said', () async {
      await edits.change(phone, 'deletePlan');
      final before = shown;
      expect(await note(deletions: Deletions.wait), isEmpty);
      expect(shown, before, reason: 'it is found again');
      expect(await note(deletions: Deletions.restore), isEmpty);
      expect(shown.keys.where((key) => key.startsWith('plan/$id')), isEmpty);
      expect(book['plan/$id/life']!.isGone, isFalse);
    });
  });

  test('a change says which version of another phone it replaced', () async {
    await edits.change(phone, 'weight');
    await note();
    final key = book.keys.firstWhere((key) => kindOf(key) == 'weight');
    final theirs = '000000009-0000-${'b' * 16}';
    Future<Part> change(int kg) async {
      await phone.db.rawUpdate('UPDATE WeightEntry SET value = $kg');
      return (await note())[key]!;
    }

    // One that was shown here.
    book[key] = Part(theirs, book[key]!.value);
    expect((await change(1)).over, theirs);
    // A second change of one's own does not hide it.
    expect((await change(2)).over, theirs);
    // One that is in the book, but was never shown.
    book[key] = Part(theirs, '{"timestamp":"2026-01-01","value":99}');
    expect((await change(3)).over, isNull);
  });

  test('the exercises of the app are noted once, before anything', () async {
    await edits.change(phone, 'finish');
    final found = {
      for (final MapEntry(:key, value: part) in (await note()).entries)
        if (kindOf(key) == 'bundled') key: part.stamp,
    };
    expect(found.values.toSet(), {bundledStamp});
    // An update renames them on this phone, and the others get it that way too.
    await phone.db.update('Exercise', {'name': 'New'}, where: 'isCustom = 0');
    expect(await note(), isEmpty);
  });

  test('a list that was empty for a while is not in a new order', () async {
    await phone.db.delete('WorkoutTemplate');
    for (final (index, id) in ['c', 'a', 'b'].indexed) {
      await phone.db.insert('WorkoutTemplate', {
        'id': id,
        'name': id,
        'orderIndex': index,
      });
    }
    expect(kinds(await note()), contains('order'));
    final rows = await phone.db.query('WorkoutTemplate', orderBy: 'rowid');
    await phone.db.delete('WorkoutTemplate');
    expect(kinds(await note()), isNot(contains('order')));
    // Another phone moved them meanwhile. The undo here must not count as later.
    book[orderKey(plansList(null))] = Part(
      Stamp.next(now: DateTime(2027), writer: 'b' * 16),
      '["b","c","a"]',
    );
    for (final row in rows) {
      await phone.db.insert('WorkoutTemplate', row);
    }
    expect(kinds(await note()), isNot(contains('order')));
  });

  test('entries of a held workout wait, or come back', () async {
    await edits.change(phone, 'finish');
    await note();
    final before = {...book};
    final root = rootOf(
      shown.keys.firstWhere((key) => key.startsWith('workout/')),
    );
    Changes find(PhoneParts now, Deletions deletions) => Comparison(
      book: book,
      shown: shown,
      phone: now,
      stamp: Stamp.next(now: DateTime(2027), writer: writer),
      deletions: deletions,
      held: {root},
    ).find();
    await phone.db.rawUpdate('UPDATE WorkoutSet SET actualReps = NULL');
    final now = PhoneParts.of(await phone.rows);
    expect(find(now, Deletions.wait).parts, isEmpty);
    expect(find(now, Deletions.wait).shown, shown);
    expect(find(now, Deletions.restore).parts, isEmpty);
    expect(find(now, Deletions.restore).shown, isNot(shown));
    expect(book, before);
  });

  test('an entry shown without its sets is not deleted with them', () async {
    await edits.change(phone, 'finish');
    await note();
    await phone.db.delete('WorkoutSet');
    // The sets stay in the book, and the tables wait for them.
    await note(
      deletions: Deletions.restore,
      held: {
        for (final key in shown.keys)
          if (key.startsWith('workout/')) rootOf(key),
      },
    );
    final full = {...book};
    await phone.db.delete('WorkoutExercise');
    expect((await note()).keys.where((key) => kindOf(key) == 'entry'), isEmpty);
    expect(book, full);

    await edits.change(phone, 'finish');
    await note();
    await phone.db.delete('WorkoutSet');
    // Here they are gone from the book too.
    expect(await note(), isNotEmpty);
    await phone.db.delete('WorkoutExercise');
    final gone = await note();
    expect(
      {
        for (final MapEntry(:key, :value) in gone.entries)
          if (kindOf(key) == 'entry') value.value,
      },
      {null},
    );
  });

  test('without a profile nothing says that it is gone', () async {
    await note();
    await phone.db.delete('UserData');
    expect(await note(), isEmpty);
  });

  test('a workout that runs again is not gone', () async {
    await edits.change(phone, 'finish');
    await note();
    await phone.db.update('Workout', {'status': 1});
    expect(await note(), isEmpty);
    await phone.db.update('Workout', {'status': 2});
    expect(await note(), isEmpty);
  });
}
