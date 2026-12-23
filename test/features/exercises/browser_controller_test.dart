import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/exercise.dart';
import 'package:zenith/domain/muscle.dart';
import 'package:zenith/features/exercises/browser_controller.dart';

import 'exercises_harness.dart';

void main() {
  test('search, equipment and muscle work together', () {
    final controller = BrowserController(sampleStores().exercises)
      ..text = 'sqat'
      ..equipment = Equipment.barbell
      ..chip = (muscle: Muscle.quads, cardio: false);

    expect([for (final e in controller.hits) e.name], ['Front squat']);

    controller.chip = cardioChip;
    expect(controller.hits, isEmpty);

    controller.clearFilters();
    expect(controller.text, isEmpty);
    expect(controller.equipment, isNull);
    expect(controller.chip, allChip);
    expect(controller.hits, hasLength(controller.store.all.length));
  });

  test('keeps the order of adding and forgets deleted ones', () async {
    final stores = sampleStores();
    final controller = BrowserController(stores.exercises)
      ..toggle('lunge')
      ..toggle('plank')
      ..toggle('bench-press')
      ..toggle('plank');
    expect(controller.picked, ['lunge', 'bench-press']);

    await stores.exercises.delete('lunge');

    expect(controller.picked, ['bench-press']);
    expect(controller.hits.any((e) => e.id == 'lunge'), isFalse);
    controller.dispose();
  });
}
