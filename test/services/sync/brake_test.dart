import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/services/sync/brake.dart';

void main() {
  List<String> lives(String kind, int count) => [
    for (var i = 0; i < count; i++) ...[
      '$kind/$i/life',
      // Their other parts do not count.
      '$kind/$i/name',
    ],
  ];
  List<String> weights(int count) => [
    for (var i = 0; i < count; i++) 'weight/$i',
  ];
  BrakeQuestion? ask(List<String> gone, {int plans = 100}) =>
      brakeFor(BrakeSide.here, gone, plansBefore: plans);

  test('a few of anything can go', () {
    expect(ask([]), isNull);
    expect(
      ask([
        ...lives('workout', 10),
        ...weights(10),
        ...lives('exercise', 5),
        ...lives('plan', 50),
        for (var i = 0; i < 99; i++) 'entry/$i',
      ]),
      isNull,
    );
  });

  test('more than that is asked, for each kind alone', () {
    expect(ask(lives('workout', 11))!.workouts, 11);
    expect(ask(weights(11))!.weights, 11);
    expect(ask(lives('exercise', 6))!.exercises, 6);
    expect(ask(lives('plan', 51))!.plans, 51);
  });

  test('of few plans three have to go, and more than half', () {
    expect(ask(lives('plan', 2), plans: 2), isNull);
    expect(ask(lives('plan', 3), plans: 6), isNull);
    expect(ask(lives('plan', 3), plans: 5)!.plans, 3);
  });

  test('an answer is for the same rows on the same side', () {
    final question = ask(lives('workout', 11))!;
    expect(question.isSameAs(ask(lives('workout', 11))!), isTrue);
    expect(question.isSameAs(ask(lives('workout', 12))!), isFalse);
    final other = brakeFor(
      BrakeSide.elsewhere,
      lives('workout', 11),
      plansBefore: 0,
    );
    expect(question.isSameAs(other!), isFalse);
  });

  test('plans are counted by whether they are there', () {
    expect(plansIn([...lives('plan', 3), ...lives('workout', 2)]), 3);
  });
}
