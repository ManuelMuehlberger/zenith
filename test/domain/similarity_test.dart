import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/data/exercise_mapping.dart';
import 'package:zenith/domain/exercise.dart';
import 'package:zenith/domain/muscle.dart';
import 'package:zenith/domain/similarity.dart';
import 'package:zenith/services/dao/exercise_dao.dart';

import '../helpers/test_database.dart';

final _now = DateTime(2026, 12, 22, 18);

ExerciseSwitch _switch(String from, String to, {int daysAgo = 0}) =>
    ExerciseSwitch(
      from: from,
      to: to,
      at: _now.subtract(Duration(days: daysAgo)),
    );

void main() {
  useTestDatabase();
  late List<ExerciseInfo> all;

  setUp(() async {
    all = [
      for (final model in await ExerciseDao().getAllExercises())
        exerciseInfoOf(model),
    ];
  });

  ExerciseInfo named(String id) => all.firstWhere((e) => e.id == id);

  List<ExerciseInfo> ranked(
    String id, {
    List<ExerciseSwitch> switches = const [],
    Map<String, ExerciseUse> uses = const {},
  }) => rankedBySimilarity(
    named(id),
    all,
    now: _now,
    switches: switches,
    uses: uses,
  );

  List<String> ids(List<ExerciseInfo> list) => [for (final e in list) e.id];

  test('likeness is none without a shared muscle', () {
    expect(likeness(named('squat'), named('dumbbell-curl')), 0);
    expect(
      likeness(named('bench-press'), named('incline-bench-press')),
      greaterThan(likeness(named('bench-press'), named('squat'))),
    );
  });

  test('every other exercise is there once', () {
    final list = ids(ranked('bench-press'));

    expect(list, hasLength(all.length - 1));
    expect(list.toSet(), hasLength(list.length));
    expect(list, isNot(contains('bench-press')));
  });

  test('for the bench press the first ones differ in their equipment', () {
    final list = ranked('bench-press');
    final groups = groupedByPart(named('bench-press'), list);

    for (final group in [groups.samePart, groups.sameMuscle]) {
      expect(
        group.take(4).map((e) => e.equipment).toSet().length,
        greaterThanOrEqualTo(3),
      );
    }
    expect(ids(groups.samePart).take(4), contains('dumbbell-chest-press'));
    // All that train the chest come before the first that does not.
    final chest = all.where((e) => e.main == Muscle.chest).length - 1;
    expect(list.take(chest).map((e) => e.main).toSet(), {Muscle.chest});
  });

  test('for the squat the quads come first', () {
    final list = ranked('squat');

    expect(list.take(10).map((e) => e.main).toSet(), {Muscle.quads});
    expect(ids(list).take(10), contains('dumbbell-squat'));
    expect(ids(list).indexOf('front-squat'), lessThan(30));
  });

  test('for the curl machine the plain curls come first', () {
    final list = ids(ranked('machine-bicep-curl'));

    expect(list.take(4), containsAll(['barbell-curl', 'dumbbell-curl']));
    for (final special in ['bayesian-curl', 'spider-curl', 'zottman-curl']) {
      expect(
        list.indexOf(special),
        greaterThan(list.indexOf('dumbbell-curl')),
        reason: special,
      );
    }
  });

  test('for the lat pulldown other pulls for the back come first', () {
    final list = ranked('lat-pulldown-with-pronated-grip');

    for (final exercise in list.take(4)) {
      expect(exercise.main, Muscle.back, reason: exercise.id);
      expect(exercise.helpers, contains(Muscle.biceps), reason: exercise.id);
    }
    expect(ids(list).take(4), contains('close-grip-lat-pulldown'));
    expect(
      ids(list).indexOf('pull-up'),
      lessThan(ids(list).indexOf('straight-arm-lat-pulldown')),
    );
  });

  test('cardio only replaces cardio', () {
    final list = ranked('rowing-machine');

    final cardio = [
      for (final e in all)
        if (e.kind == ExerciseKind.cardio && e.id != 'rowing-machine') e.id,
    ];
    expect(cardio, contains('stationary-bike'));
    expect(ids(list).take(cardio.length).toSet(), cardio.toSet());
    expect(list.first.equipment, Equipment.machine);
    expect(
      ids(ranked('bench-press')).indexOf('rowing-machine'),
      greaterThan(200),
    );
  });

  test('how often and how lately it is done decides between equals', () {
    final usual = ids(ranked('bench-press'));
    final habit = ids(
      ranked('bench-press', uses: {'pin-bench-press': (count: 12, last: _now)}),
    );

    expect(usual.first, isNot('pin-bench-press'));
    expect(habit.first, 'pin-bench-press');
  });

  test('a habit does not lift what shares no muscle', () {
    final list = ids(
      ranked('bench-press', uses: {'squat': (count: 40, last: _now)}),
    );
    final chest = all.where((e) => e.main == Muscle.chest).length - 1;

    expect(list.indexOf('squat'), greaterThanOrEqualTo(chest));
  });

  test('one switch does not beat a clearly better match', () {
    final once = ids(
      ranked('bench-press', switches: [_switch('bench-press', 'squat')]),
    );

    expect(once.indexOf('squat'), greaterThan(once.indexOf('push-up')));
  });

  test('two or three recent switches put an exercise first', () {
    for (final times in [2, 3]) {
      final list = ids(
        ranked(
          'bench-press',
          switches: [
            for (var i = 0; i < times; i++)
              _switch('bench-press', 'squat', daysAgo: 7 * i),
          ],
          uses: {'incline-bench-press': (count: 30, last: _now)},
        ),
      );

      expect(list.first, 'squat', reason: '$times switches');
    }
  });

  test('an old switch counts for less', () {
    List<String> after(int daysAgo) => ids(
      ranked(
        'bench-press',
        switches: [_switch('bench-press', 'push-up', daysAgo: daysAgo)],
      ),
    );

    expect(after(0).first, 'push-up');
    expect(after(365).first, isNot('push-up'));
    expect(after(365).indexOf('push-up'), lessThan(20));
  });

  test('a switch also counts a little the other way round', () {
    final made = [
      for (var i = 0; i < 3; i++) _switch('bench-press', 'push-up'),
    ];
    final usual = ids(ranked('push-up'));
    final learned = ids(ranked('push-up', switches: made));

    expect(usual.first, isNot('bench-press'));
    expect(learned.first, 'bench-press');
    expect(
      ids(ranked('push-up', switches: [made.first])).indexOf('bench-press'),
      lessThanOrEqualTo(usual.indexOf('bench-press')),
    );
  });

  test('groups by the part, each group in the order it had', () {
    final pulldown = named('close-grip-lat-pulldown');
    final order = ranked(
      pulldown.id,
      switches: [_switch(pulldown.id, 'seated-machine-row')],
    );
    final groups = groupedByPart(pulldown, order);

    expect(groups.samePart.map((e) => e.part).toSet(), {MusclePart.lats});
    expect(groups.sameMuscle.map((e) => e.main).toSet(), {Muscle.back});
    expect(
      groups.sameMuscle.map((e) => e.part),
      isNot(contains(MusclePart.lats)),
    );
    expect(groups.others.map((e) => e.main), isNot(contains(Muscle.back)));
    // Switched to before: first of its group, not above the first group.
    expect(groups.sameMuscle.first.id, 'seated-machine-row');
    for (final group in [groups.samePart, groups.sameMuscle, groups.others]) {
      expect(group, order.where(group.contains));
    }
    expect(
      groups.samePart.length + groups.sameMuscle.length + groups.others.length,
      order.length,
    );
  });
}
