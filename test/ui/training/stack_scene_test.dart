import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/ui/training/solid_plates.dart';
import 'package:zenith/ui/training/stack_scene.dart';

import '../../helpers/redesign_checks.dart';

void main() {
  test('the pin comes out, the plates move, the pin goes in', () {
    final motion = StackMotion(3)..go(6);
    final heard = <String>[];
    void hear(String what) {
      if (heard.isEmpty || heard.last != what) heard.add(what);
    }

    var steps = 0;
    var at = motion.at;
    var pin = motion.pin;
    while (motion.step(.2)) {
      if (motion.pin < pin) hear('out');
      if ((motion.at - at).abs() > .05) {
        hear('move');
        expect(motion.pin, lessThan(.4));
      }
      if (motion.pin > pin) hear('in');
      at = motion.at;
      pin = motion.pin;
      expect(++steps, lessThan(200));
    }

    expect(heard.first, 'out');
    expect(heard, contains('move'));
    expect(heard.last, 'in');
    expect((motion.at, motion.pin), (6, 1));
    expect(motion.lift, greaterThan(0));
  });

  test('the pin stays out while a finger holds the stack', () {
    final motion = StackMotion(3)..held = true;
    for (var i = 0; i < 60; i++) {
      expect(motion.step(.2), isTrue);
    }
    expect(motion.pin, 0);
    motion.held = false;
    for (var i = 0; motion.step(.2); i++) {
      expect(i, lessThan(200));
    }
    expect(motion.pin, 1);
  });

  testWidgets('finds plates and draws both ends', (tester) async {
    final numbers = SolidNumbers();
    addTearDown(numbers.dispose);
    for (final goal in [-1, 0, 8, 39]) {
      final scene = StackScene(
        motion: StackMotion(goal),
        count: 40,
        label: (place) => '$place',
        numbers: numbers,
        height: 300,
      );
      const middle = Offset(195, 150);
      const plate = Offset(0, StackScene.pitch);
      expect(scene.placeAt(middle), goal);
      expect(scene.placeAt(middle + plate * 2), goal + 2);
      if (goal == 8) expect(scene.placeAt(middle - plate * 2), 6);
      await pumpZ(
        tester,
        CustomPaint(size: const Size(350, 300), painter: scene),
      );
      expect(tester.takeException(), isNull);
    }
  });
}
