import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/ui/training/level_knob_scene.dart';
import 'package:zenith/ui/training/solid_plates.dart';

import '../../helpers/letters.dart';

LevelKnobScene _scene(int top, [double at = 1]) {
  final numbers = SolidNumbers();
  addTearDown(numbers.dispose);
  return LevelKnobScene(
    top: top,
    at: () => at,
    lit: () => true,
    numbers: numbers,
  );
}

void main() {
  test('1, every fifth level and the highest have a number', () {
    expect(LevelKnobScene.numbered(20), {1, 5, 10, 15, 20});
    expect(LevelKnobScene.numbered(10), {1, 5, 10});
    expect(LevelKnobScene.numbered(40), {
      1,
      for (var level = 5; level <= 40; level += 5) level,
    });
    // 20 would touch 21.
    expect(LevelKnobScene.numbered(21), {1, 5, 10, 15, 21});
    expect(LevelKnobScene.numbered(6), {1, 5, 6});
  });

  test('the knob covers no mark and no number at any level', () {
    for (var top = 5; top <= 40; top++) {
      final scene = _scene(top);
      for (var level = 1; level <= top; level++) {
        final mark = scene.markAt(level);
        expect(scene.onKnob(mark), isFalse, reason: '$level of $top');
        expect(scene.onPlate(mark), isTrue);
        expect(scene.levelAt(mark), level);
        // The grip stands above the plate and is 65 wide from its middle, a
        // long mark reaches 7 towards it.
        expect((mark - scene.centre).distance, greaterThan(73));
      }
    }
  });

  test('turns 270 degrees from 1 to the highest', () {
    final scene = _scene(20);
    final first = scene.markAt(1) - scene.centre;
    final last = scene.markAt(20) - scene.centre;

    // Both below the middle, one on each side.
    expect((first.dx < 0, first.dy > 0), (true, true));
    expect((last.dx > 0, last.dy > 0), (true, true));
  });

  test('no number changes its size while it turns', () {
    Set<Letters> at(double level) => lettersIn(
      (canvas) => _scene(20, level).paint(canvas, const Size(350, 270)),
    );

    expect(at(1), isNotEmpty);
    expect(at(7.3), at(1));
    expect(at(20), at(1));
  });
}
