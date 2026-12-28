import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/theme/palettes.dart';
import 'package:zenith/ui/training/solid_plates.dart';
import 'package:zenith/ui/training/stack_scene.dart';

import '../../helpers/dark.dart';
import '../../helpers/letters.dart';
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
    for (final plate in [3, 5]) {
      motion.go(plate);
      for (var i = 0; motion.step(.2); i++) {
        expect(i, lessThan(60));
      }
      expect(motion.pin, 0);
      expect(motion.at, plate);
    }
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

  group('from one weight to another', () {
    final numbers = SolidNumbers();
    tearDownAll(numbers.dispose);
    const many = 12;

    /// Every frame of the way from [from] to [to], with the scene of it.
    Iterable<(StackMotion, StackScene)> frames(int from, int to) sync* {
      final motion = StackMotion(from);
      final scene = StackScene(
        motion: motion,
        count: many,
        label: (place) => '$place',
        numbers: numbers,
      );
      yield (motion, scene);
      motion.go(to);
      for (var i = 0; motion.step(.2); i++) {
        expect(i, lessThan(200));
        yield (motion, scene);
      }
      yield (motion, scene);
    }

    for (final (from, to) in [(3, 6), (6, 3), (-1, 11), (11, -1), (4, 5)]) {
      test('$from to $to: the rails only show in the gap', () {
        for (final (motion, scene) in frames(from, to)) {
          final rails = scene.rails;
          if (motion.lift < .01) {
            expect(rails, isNull);
            continue;
          }
          final (top, bottom) = rails!;
          expect(top, greaterThan(bottom));
          // Neither over the plate above nor over the one below.
          expect(top, lessThan(scene.heightOf(motion.hung)));
          if (motion.hung < many - 1) {
            expect(bottom, greaterThan(scene.heightOf(motion.hung + 1)));
            expect(top - bottom, lessThan(.5));
          }
        }
      });

      test('$from to $to: only a stack that lies changes its load', () {
        var hung = from;
        var lift = StackMotion(from).lift;
        for (final (motion, scene) in frames(from, to)) {
          if (motion.hung != hung) {
            expect((hung, motion.hung), (from, to));
            expect(motion.lift, 0);
            expect(motion.pin, lessThan(.35));
          }
          // No plate jumps against the others.
          expect((motion.lift - lift).abs(), lessThan(.25));
          for (var place = 0; place < many - 1; place++) {
            final gap = scene.heightOf(place) - scene.heightOf(place + 1);
            final open = place == motion.hung ? motion.lift : 0;
            expect(gap, closeTo(1.12 + open, 1e-9));
          }
          hung = motion.hung;
          lift = motion.lift;
        }
        expect(hung, to);
      });
    }
  });

  test('at once, without a movement', () {
    final motion = StackMotion(2)..go(5, still: true);
    expect((motion.at, motion.hung, motion.pin), (5, 5, 1));
    expect(motion.step(.2), isFalse);
  });

  test('its shadow follows the appearance of the sheet', () {
    final numbers = SolidNumbers();
    addTearDown(numbers.dispose);
    for (final tones in [PickerTones.light, PickerTones.dark]) {
      final scene = StackScene(
        motion: StackMotion(3),
        count: 12,
        label: (place) => '$place',
        numbers: numbers,
        height: 300,
        tones: tones,
      );
      expect(
        (Canvas canvas) => scene.paint(canvas, const Size(350, 300)),
        paintsColour(tones.solidContact),
      );
    }
  });

  test('the numbers keep their size while the sheet slides', () {
    final numbers = SolidNumbers();
    addTearDown(numbers.dispose);
    final scene = StackScene(
      motion: StackMotion(8),
      count: 40,
      label: (place) => '$place',
      numbers: numbers,
    );
    Set<Letters> at(double down) =>
        lettersIn((canvas) => scene.draw(canvas, 0), down: down);

    final up = at(0);
    expect(up, isNotEmpty);
    expect({...up, for (var i = 1; i < 20; i++) ...at(i * 31.7)}, up);
    // About as large as they are seen, in letters laid out 40 tall.
    for (final letters in up) {
      expect(letters.size, inInclusiveRange(100, 200));
    }
  });
}
