import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/plate_machine.dart';

void main() {
  test('an exercise of the app has the machine it is done on', () {
    // Read from the file that ships with the app, so that a new name of an
    // exercise is noticed.
    final slugs = RegExp('^slug = "(.*)"', multiLine: true)
        .allMatches(
          File('assets/gym_exercises_complete.toml').readAsStringSync(),
        )
        .map((match) => match.group(1)!);
    final own = <PlateMachine, List<String>>{};
    for (final slug in slugs) {
      own.putIfAbsent(plateMachineOf(slug), () => []).add(slug);
    }

    expect(own[PlateMachine.legPress], ['leg-press']);
    expect(own[PlateMachine.hackSquat], ['hack-squat-machine']);
    expect(own[PlateMachine.calfRaise], ['seated-calf-raise']);
    expect(own[PlateMachine.floorBar], [
      'landmine-press',
      'one-arm-landmine-press',
      'landmine-hack-squat',
      'landmine-squat',
      't-bar-row',
    ]);
    expect(own[PlateMachine.smith], hasLength(9));
    expect(own[PlateMachine.smith], everyElement(contains('smith-machine')));
  });

  test('every other exercise is shown on an arm', () {
    expect(plateMachineOf('barbell-hack-squat'), PlateMachine.arm);
    expect(plateMachineOf('own-3'), PlateMachine.arm);
  });
}
