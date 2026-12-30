import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/dev/sample_data.dart';
import 'package:zenith/domain/muscle.dart';

void main() {
  late SampleData data;

  setUp(
    () => data = SampleData(now: () => DateTime(2026, 12, 22, 18))
      ..loadExercises()
      ..loadPlans()
      ..loadHistory(),
  );

  test('no plan is kept while nothing runs', () {
    expect((data.running, data.trace), (null, null));
  });

  test('slugs as in the database', () {
    expect(slug('Bench press'), 'bench-press');
    expect(slug('Pull-up'), 'pull-up');
  });

  test('the history uses the plans and exercises', () {
    final newest = data.history.first;
    final bench = data.exerciseNamed('Bench press');

    expect(newest.name, 'Leg day');
    expect(newest.planId, 'leg-day');
    expect(bench.main, Muscle.chest);
    expect(bench.steps, hasLength(3));
    expect(data.uses(bench.id), 17);
    expect(data.lastSets(bench.id).first.kg, 60);
    expect(data.lastSets('treadmill'), isEmpty);
  });

  test('one body weight per day', () {
    data
      ..putBodyWeight(79)
      ..putBodyWeight(80);

    expect(data.bodyWeights, hasLength(13));
    expect(data.bodyWeights.last.kg, 80);
  });

  test('a past day gets another body weight or none', () {
    final day = data.bodyWeights.first.date;

    data.putBodyWeight(70, on: day);
    expect(data.bodyWeights.first.kg, 70);

    data.putBodyWeight(null, on: day);
    expect(data.bodyWeights.first.date.isAfter(day), isTrue);
  });

  test('ids do not repeat and listeners hear of changes', () {
    var heard = 0;
    data.addListener(() => heard++);

    data.changed();

    expect(heard, 1);
    expect(data.nextId('a'), isNot(data.nextId('a')));
  });

  test('no exercise was switched out yet', () {
    expect(data.switches, isEmpty);
  });

  test('the leg press takes plates', () {
    expect(data.exerciseNamed('Leg press').loadsPlates, isTrue);
    expect(data.exerciseNamed('Bench press').loadsPlates, isFalse);
  });

  test('the last time of an exercise is that of the same plan first', () {
    final bench = data.exerciseNamed('Bench press').id;

    expect(data.lastSets(bench, planId: 'push-day'), data.lastSets(bench));
    expect(data.lastSets(bench, planId: 'gone'), data.lastSets(bench));
  });

  test('no set has taken over a weight yet', () {
    expect(data.untaken, isEmpty);
    expect(data.restSetId, isNull);
  });

  test('nothing is offered after a break until a workout starts', () {
    expect(SampleData(now: DateTime.now).lighter, isNull);
  });

  test('every sample exercise of a split muscle has a part', () {
    for (final exercise in data.exercises) {
      for (final muscle in [?exercise.main, ...exercise.helpers]) {
        expect(
          exercise.parts[muscle]?.muscle,
          MusclePart.of(muscle).isEmpty ? isNull : muscle,
          reason: '${exercise.name} ${muscle.name}',
        );
      }
    }
    expect(data.exerciseNamed('Lat pulldown').alsoWorks, [
      MusclePart.middleBack,
    ]);
  });
}
