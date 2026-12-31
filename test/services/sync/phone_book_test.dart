import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/services/dao/plan_dao.dart';
import 'package:zenith/services/dao/workout_dao.dart';
import 'package:zenith/services/sync/brake.dart';
import 'package:zenith/services/sync/part.dart';
import 'package:zenith/services/sync/phone_book.dart';
import 'package:zenith/services/sync/sync_store.dart';

import 'random_edits.dart';
import 'sync_phones.dart';

void main() {
  final lab = PhoneLab();
  setUp(lab.setUp);
  tearDown(lab.tearDown);

  Future<TestPhone> phone(String name, String writer) async {
    final phone = await lab.phone(name);
    await SyncStore.create(phone.db);
    await SyncStore.write(phone.db, SyncValue.writer, writer);
    await SyncStore.write(phone.db, SyncValue.writers, writer);
    return phone;
  }

  for (var from = 0; from < 60; from += 10) {
    test('two phones that hand each other their books are the same, '
        'seeds from $from', () async {
      for (var seed = from; seed < from + 10; seed++) {
        final random = Random(seed);
        var now = DateTime(2026);
        final edits = RandomEdits(random, Diary(), () => now);
        final phones = [
          await phone('a$seed', 'a' * 16),
          await phone('b$seed', 'b' * 16),
        ];
        await setUpProfile(phones.first);
        Future<void> give(TestPhone from, TestPhone to) async {
          final book = await from.db.transaction((txn) async {
            final own = await PhoneBook.open(txn);
            await own.note(now: now);
            // Nothing came from outside, so nothing may change.
            final shown = await own.show(now: now, newId: edits.id);
            expect(shown.isChanged, isFalse, reason: 'seed $seed: own changes');
            return own.book;
          });
          await to.db.transaction((txn) async {
            final own = await PhoneBook.open(txn);
            await own.note(now: now);
            await own.take(book);
            await own.show(now: now, newId: edits.id);
          });
        }

        final log = <String>[];
        try {
          for (var i = 0; i < 60; i++) {
            now = now.add(Duration(seconds: random.nextInt(9999)));
            final one = random.nextInt(2);
            if (random.nextDouble() < .15) {
              log.add('give $one');
              await give(phones[one], phones[1 - one]);
            } else {
              log.add('$one ${await edits.change(phones[one])}');
            }
          }
          for (var i = 0; i < 2; i++) {
            await give(phones[0], phones[1]);
            await give(phones[1], phones[0]);
          }
          expectSameContent(
            await phones[0].content(),
            await phones[1].content(),
            reason: 'seed $seed',
          );
        } catch (_) {
          // ignore: avoid_print
          print(
            'seed $seed after ${log.length}: ${log.skip(max(0, log.length - 12))}',
          );
          rethrow;
        }
      }
    });
  }

  group('directed', () {
    var now = DateTime(2026);
    late TestPhone a;
    late TestPhone b;
    late RandomEdits edits;

    setUp(() async {
      now = DateTime(2026);
      edits = RandomEdits(Random(1), Diary(), () => now);
      a = await phone('a', 'a' * 16);
      b = await phone('b', 'b' * 16);
      await setUpProfile(a);
    });

    Future<T> on<T>(
      TestPhone phone,
      Future<T> Function(PhoneBook book) act,
    ) async {
      now = now.add(const Duration(minutes: 1));
      return phone.db.transaction(
        (txn) async => act(await PhoneBook.open(txn)),
      );
    }

    Future<BrakeQuestion?> note(
      TestPhone phone, {
      BrakeQuestion? asked,
      BrakeAnswer? answer,
    }) => on(phone, (own) => own.note(now: now, asked: asked, answer: answer));

    Future<ShowResult> take(
      TestPhone phone,
      Book book, {
      BrakeQuestion? asked,
      BrakeAnswer? answer,
    }) => on(phone, (own) async {
      await own.note(now: now);
      await own.take(book);
      return own.show(now: now, newId: edits.id, asked: asked, answer: answer);
    });

    Future<ShowResult> give(
      TestPhone from,
      TestPhone to, {
      BrakeQuestion? asked,
      BrakeAnswer? answer,
    }) async {
      await note(from);
      final book = await SyncStore.readBook(from.db);
      return take(to, book, asked: asked, answer: answer);
    }

    Future<void> bothWays() async {
      await give(a, b);
      await give(b, a);
      expectSameContent(await b.content(), await a.content());
    }

    Future<List<Object?>> idsIn(TestPhone phone, String table) async => [
      for (final row in await phone.db.query(table, orderBy: 'id')) row['id'],
    ];

    Future<void> make(TestPhone phone, String kind, int count) async {
      for (var i = 0; i < count; i++) {
        now = now.add(const Duration(minutes: 1));
        await edits.change(phone, kind);
      }
    }

    test('with nothing new, nothing is written', () async {
      await make(a, 'finish', 2);
      await make(a, 'plan', 2);
      await bothWays();
      for (final phone in [a, b]) {
        final before = await phone.everything;
        expect(await note(phone), isNull);
        final result = await take(phone, await SyncStore.readBook(b.db));
        expect(result.isChanged, isFalse);
        expectSameContent(await phone.everything, before);
      }
    });

    test('what cannot be shown is taken back whole', () async {
      await make(a, 'plan', 1);
      await bothWays();
      await make(a, 'finish', 1);
      await make(a, 'renamePlan', 1);
      await note(a);
      final book = await SyncStore.readBook(a.db);
      // A phone whose tables do not take what is written.
      await b.db.execute(
        'CREATE TRIGGER stops AFTER INSERT ON WorkoutSet '
        'BEGIN UPDATE WorkoutSet SET actualReps = 999 WHERE id = NEW.id; END',
      );
      final before = await b.everything;
      await expectLater(
        take(b, book),
        throwsA(
          isA<NotShown>().having((it) => '$it', 'text', 'NotShown: {entry}'),
        ),
      );
      expectSameContent(await b.everything, before);
      await b.db.execute('DROP TRIGGER stops');
      await take(b, book);
      expectSameContent(await b.content(), await a.content());
    });

    group('a change of one phone against a deletion on the other', () {
      setUp(() async {
        await make(a, 'exercise', 1);
        await make(a, 'folder', 1);
        for (var i = 0; i < 4; i++) {
          await make(a, 'plan', 1);
        }
        await make(a, 'finish', 2);
        await make(a, 'weight', 1);
        await bothWays();
      });

      /// Deletes on A, and changes on B before or after that.
      Future<bool> stays(
        Future<void> Function() delete,
        Future<void> Function() change, {
        required bool isChangedLater,
        required String table,
        required Object id,
        String column = 'id',
      }) async {
        final steps = [
          () async {
            await delete();
            await note(a);
          },
          () async {
            await change();
            await note(b);
          },
        ];
        for (final step in isChangedLater ? steps : steps.reversed) {
          await step();
        }
        await bothWays();
        final rows = await a.db.query(
          table,
          where: '$column = ?',
          whereArgs: [id],
        );
        return rows.isNotEmpty;
      }

      for (final isChangedLater in [true, false]) {
        final when = isChangedLater ? 'comes back' : 'stays gone';
        test('a plan $when', () async {
          final id = (await idsIn(a, 'WorkoutTemplate')).first! as String;
          final entries = await a.db.query(
            'WorkoutExercise',
            where: 'workoutTemplateId = ?',
            whereArgs: [id],
          );
          expect(
            await stays(
              () => a.run(() => PlanDao().delete(id)),
              () => b.db.update(
                'WorkoutTemplate',
                {'name': 'Mine'},
                where: 'id = ?',
                whereArgs: [id],
              ),
              isChangedLater: isChangedLater,
              table: 'WorkoutTemplate',
              id: id,
            ),
            isChangedLater,
          );
          // With all of its exercises.
          expect(
            await a.db.query(
              'WorkoutExercise',
              where: 'workoutTemplateId = ?',
              whereArgs: [id],
            ),
            hasLength(isChangedLater ? entries.length : 0),
          );
        });

        test('a workout $when', () async {
          final id = (await idsIn(a, 'Workout')).first! as String;
          expect(
            await stays(
              () => a.run(() => WorkoutDao().deleteWithUndo(id)),
              () => b.run(() => WorkoutDao().saveMinutes(id, 42)),
              isChangedLater: isChangedLater,
              table: 'Workout',
              id: id,
            ),
            isChangedLater,
          );
        });

        test('a weight $when', () async {
          final id = (await idsIn(a, 'WeightEntry')).first!;
          expect(
            await stays(
              () => a.db.delete('WeightEntry'),
              () => b.db.update('WeightEntry', {'value': 99.5}),
              isChangedLater: isChangedLater,
              table: 'WeightEntry',
              id: id,
            ),
            isChangedLater,
          );
        });

        test('an exercise of a workout $when', () async {
          final entry = (await a.db.query(
            'WorkoutExercise',
            where: 'workoutId IS NOT NULL',
          )).first['id']!;
          Future<void> remove() async {
            await a.db.delete(
              'WorkoutSet',
              where: 'workoutExerciseId = ?',
              whereArgs: [entry],
            );
            await a.db.delete(
              'WorkoutExercise',
              where: 'id = ?',
              whereArgs: [entry],
            );
          }

          expect(
            await stays(
              remove,
              () => b.db.update(
                'WorkoutSet',
                {'actualReps': 33},
                where: 'workoutExerciseId = ?',
                whereArgs: [entry],
              ),
              isChangedLater: isChangedLater,
              table: 'WorkoutExercise',
              id: entry,
            ),
            isChangedLater,
          );
        });
      }

      test('a folder goes, a plan put into it since stays', () async {
        final folder = (await idsIn(a, 'WorkoutFolder')).first! as String;
        final plan = (await idsIn(a, 'WorkoutTemplate')).first! as String;
        await stays(
          () => a.run(() => PlanDao().removeFolder(folder)),
          () => b.run(() => PlanDao().movePlan(plan, folderId: folder)),
          isChangedLater: true,
          table: 'WorkoutFolder',
          id: folder,
        );
        for (final phone in [a, b]) {
          expect(await idsIn(phone, 'WorkoutTemplate'), hasLength(4));
          expect(await idsIn(phone, 'WorkoutFolder'), isEmpty);
          expect(
            {
              for (final row in await phone.db.query('WorkoutTemplate'))
                row['folderId'],
            },
            {null},
          );
        }
      });

      test('an own exercise stays archived with its new name', () async {
        final slug =
            (await a.db.query(
                  'Exercise',
                  where: 'isCustom = 1',
                )).single['slug']!
                as String;
        await stays(
          () => a.run(() => PlanDao().archiveExercise(slug)),
          () =>
              b.db.update('Exercise', {'name': 'Mine'}, where: 'isCustom = 1'),
          isChangedLater: true,
          table: 'Exercise',
          column: 'slug',
          id: slug,
        );
        for (final phone in [a, b]) {
          final row = (await phone.db.query(
            'Exercise',
            where: 'isCustom = 1',
          )).single;
          expect((row['name'], row['isArchived']), ('Mine', 1));
        }
      });

      test('an undo comes back on both', () async {
        final id = (await idsIn(a, 'WorkoutTemplate')).first! as String;
        final before = await a.content();
        final undo = await a.run(() => PlanDao().delete(id));
        await bothWays();
        expect(await idsIn(b, 'WorkoutTemplate'), isNot(contains(id)));
        await a.run(undo);
        await bothWays();
        expectSameContent(await b.content(), before);
      });
    });

    test('different fields of one plan are both kept', () async {
      await make(a, 'plan', 1);
      await bothWays();
      await a.db.update('WorkoutTemplate', {'name': 'New name'});
      await b.db.update('WorkoutTemplate', {'notes': 'New note'});
      await note(a);
      await note(b);
      await bothWays();
      final row = (await a.db.query('WorkoutTemplate')).single;
      expect((row['name'], row['notes']), ('New name', 'New note'));
    });

    group('a lot is deleted', () {
      setUp(() async {
        await make(a, 'finish', mostWorkoutsGone + 1);
        await bothWays();
        await note(b);
      });

      Future<void> empty(TestPhone phone) async {
        for (final table in ['WorkoutSet', 'WorkoutExercise', 'Workout']) {
          await phone.db.delete(table);
        }
      }

      Future<int> workoutsOn(TestPhone phone) async =>
          (await phone.db.query('Workout')).length;

      test('here, and is not told to anybody before it is answered', () async {
        await empty(a);
        final question = (await note(a))!;
        expect((question.side, question.workouts), (BrakeSide.here, 11));
        // Everything else goes on.
        await make(a, 'plan', 1);
        await give(a, b);
        expect(await workoutsOn(b), 11);
        expect(await idsIn(b, 'WorkoutTemplate'), hasLength(1));
        // It is asked again until it is answered, also after a new start.
        expect((await note(a))!.isSameAs(question), isTrue);
      });

      test('here, and shall stay: all of it comes back', () async {
        await empty(a);
        final question = await note(a);
        await note(a, asked: question, answer: BrakeAnswer.keep);
        await take(a, {});
        expectSameContent(await a.content(), await b.content());
        expect(await workoutsOn(a), 11);
        expect(await note(a), isNull);
      });

      test('here, and shall go: it goes everywhere, but asks there', () async {
        await empty(a);
        final question = await note(a);
        expect(
          await note(a, asked: question, answer: BrakeAnswer.delete),
          isNull,
        );
        final there = (await give(a, b)).question!;
        expect((there.side, there.workouts), (BrakeSide.elsewhere, 11));
        expect(await workoutsOn(b), 11);
        await give(a, b, asked: there, answer: BrakeAnswer.delete);
        expect(await workoutsOn(b), 0);
      });

      test('elsewhere, and shall stay: it comes back there too', () async {
        final before = await b.content();
        await empty(a);
        final question = await note(a);
        await note(a, asked: question, answer: BrakeAnswer.delete);
        final there = (await give(a, b)).question;
        await give(a, b, asked: there, answer: BrakeAnswer.keep);
        expectSameContent(await b.content(), before);
        await give(b, a);
        expectSameContent(await a.content(), before);
      });

      test('and is replaced by something else: only then unasked', () async {
        await empty(a);
        await note(a, asked: await note(a), answer: BrakeAnswer.delete);
        final book = await SyncStore.readBook(a.db);
        final all = {
          for (final row in await b.db.query('Workout')) 'workout/${row['id']}',
        };
        Future<ShowResult> show(Set<String> replaced) => on(b, (own) async {
          await own.take(book);
          return own.show(now: now, newId: edits.id, replaced: replaced);
        });
        expect((await show({'plan/p'})).question!.workouts, 11);
        expect(await workoutsOn(b), 11);
        expect((await show(all)).question, isNull);
        expect(await workoutsOn(b), 0);
      });

      test('an answer does not count for other rows', () async {
        await empty(a);
        final question = await note(a);
        await make(a, 'finish', 1);
        await note(a);
        await a.db.delete('Workout');
        // One more is gone than was asked for.
        final next = await note(a, asked: question, answer: BrakeAnswer.delete);
        expect(next!.workouts, 12);
        final book = await SyncStore.readBook(a.db);
        expect(
          book.entries.where(
            (part) => part.key.startsWith('workout/') && part.value.isGone,
          ),
          isEmpty,
        );
      });
    });

    group('a version that lost', () {
      setUp(() async {
        await make(a, 'plan', 1);
        await bothWays();
        for (final phone in [a, b]) {
          await SyncStore.writeFile(
            phone.db,
            const SyncFile('last', FileState.mine, size: 1),
          );
          await SyncStore.write(phone.db, SyncValue.verified, 'last');
        }
      });
      Future<bool> keepsLast(TestPhone phone) async =>
          (await SyncStore.readFiles(phone.db))['last']!.holdsLost;

      Future<void> rename(TestPhone phone, String name) async {
        await phone.db.update('WorkoutTemplate', {'name': name});
        await note(phone);
      }

      Future<void> read(TestPhone from, TestPhone to) async {
        final parts = await SyncStore.readBook(from.db);
        await on(to, (own) => own.takeFile('file of ${from.name}', 1, parts));
      }

      test('without being seen is noted with the file it is in', () async {
        await rename(a, 'A');
        await rename(b, 'B');
        await read(b, a);
        await read(a, b);
        expect(await keepsLast(a), isTrue);
        expect(await keepsLast(b), isFalse);
      });

      test('after it was seen needs no file', () async {
        await rename(a, 'A');
        await give(a, b);
        await rename(b, 'B');
        await read(b, a);
        expect(await keepsLast(a), isFalse);
      });

      test('in the book of the other, but not shown there yet', () async {
        await rename(a, 'A');
        await read(a, b);
        // Nobody saw the A there before the B was typed. The change is found
        // against what was in the tables.
        await rename(b, 'B');
        await read(b, a);
        expect(await keepsLast(a), isTrue);
      });
    });

    test('only an earlier file with something new is passed on', () async {
      await make(a, 'plan', 1);
      await note(a);
      final parts = await SyncStore.readBook(a.db);
      Future<void> read(bool isLatest) => on(
        b,
        (own) => own.takeFile('f$isLatest', 1, parts, isLatest: isLatest),
      );
      Future<bool> hasToSend() async =>
          (await SyncStore.readValues(b.db)).containsKey(SyncValue.unsent);
      await read(false);
      expect(await hasToSend(), isTrue);
      await SyncStore.write(b.db, SyncValue.unsent, null);
      await read(false);
      expect(await hasToSend(), isFalse);
    });
  });
}
