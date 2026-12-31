import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/services/sync/brake.dart';

void main() {
  List<String> many(String kind, int count) => [
    for (var i = 0; i < count; i++) '$kind/$i',
  ];
  bool ask(List<String> gone, {int plans = 100}) =>
      isMuch(gone, plansBefore: plans);

  test('a few of anything can go', () {
    expect(ask([]), isFalse);
    expect(
      ask([
        ...many('workout', 10),
        ...many('weight', 10),
        ...many('exercise', 5),
        ...many('plan', 50),
      ]),
      isFalse,
    );
  });

  test('more than that is asked, for each kind alone', () {
    expect(ask(many('workout', 11)), isTrue);
    expect(ask(many('weight', 11)), isTrue);
    expect(ask(many('exercise', 6)), isTrue);
    expect(ask(many('plan', 51)), isTrue);
  });

  test('of few plans three have to go, and more than half', () {
    expect(ask(many('plan', 2), plans: 2), isFalse);
    expect(ask(many('plan', 3), plans: 6), isFalse);
    expect(ask(many('plan', 3), plans: 5), isTrue);
  });

  test('an answer is for the same rows in the same state', () {
    BrakeQuestion question(
      int count, {
      BrakeSide side = BrakeSide.here,
      List<int>? left,
    }) => BrakeQuestion(side, {
      for (final key in many('workout', count)) key: left,
      'plan/1': null,
    }, earlier: 2);
    final one = question(11);
    expect((one.workouts, one.plans, one.weights), (11, 1, 0));
    expect(one.isSameAs(question(11)), isTrue);
    expect(one.isSameAs(question(12)), isFalse);
    expect(one.isSameAs(question(11, side: BrakeSide.elsewhere)), isFalse);
    expect(one.isSameAs(question(11, left: [1])), isFalse);
    expect(question(1, left: [1]).isSameAs(question(1, left: [1])), isTrue);
    expect(question(1, left: [1]).isSameAs(question(1, left: [2])), isFalse);
  });

  test('plans are counted by whether they are there', () {
    expect(plansIn(['plan/1/life', 'plan/1/name', 'workout/1/life']), 1);
  });
}
