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

  test(
    'to switch out, the closest come first until something is asked for',
    () {
      final store = sampleStores().exercises;
      final controller = BrowserController(
        store,
        replacing: 'bench-press',
        unavailable: {'bench-press', 'lunge'},
      );
      final closest = [
        for (final e in store.closestTo('bench-press'))
          if (e.id != 'lunge') e,
      ];

      expect(controller.isRanked, isTrue);
      expect(controller.hits, closest);

      controller.text = 'lunge';
      expect(controller.isRanked, isFalse);
      // A search still finds what cannot be chosen.
      expect(controller.hits.map((e) => e.id), contains('lunge'));

      controller.text = ' ';
      expect(controller.isRanked, isTrue);
      controller.equipment = Equipment.barbell;
      expect(controller.isRanked, isFalse);
      controller.dispose();
    },
  );

  test('search and filters also find the deleted ones', () async {
    final stores = sampleStores();
    final own = await createOwn(stores);
    await stores.exercises.delete(own.id);
    final controller = BrowserController(stores.exercises);
    List<String> gone() => [for (final e in controller.deleted) e.name];

    controller.text = 'zerch';
    expect(gone(), ['Zercher squat']);
    controller.equipment = Equipment.cable;
    expect(gone(), isEmpty);
  });

  test('what replaces an exercise with a part comes in groups', () {
    final controller = BrowserController(
      sampleStores().exercises,
      replacing: 'lat-pulldown',
    );

    expect(
      [for (final section in controller.sections) section.title],
      // The samples have no back exercise but those for the lats.
      ['Also for the lats', 'Others'],
    );
    expect([
      for (final e in controller.sections.first.exercises) e.id,
    ], containsAll(['pull-up', 'barbell-row']));

    // A search is one list.
    controller.text = 'row';
    expect(controller.sections.single.title, isNull);
    controller.dispose();
  });

  test('the headings fit the muscle, or keep the one of today', () {
    List<String?> titles(String replacing) => [
      for (final section in BrowserController(
        sampleStores().exercises,
        replacing: replacing,
      ).sections)
        section.title,
    ];

    expect(titles('lunge'), ['Closest to Lunge']);
    // Nothing else works the front shoulders most.
    expect(titles('overhead-press'), ['Shoulder exercises', 'Others']);
    expect(titles('bench-press').first, 'Also for the chest');
  });

  test('a part of the chosen muscle narrows the list', () async {
    final stores = sampleStores();
    final controller = BrowserController(stores.exercises);
    const chest = (muscle: Muscle.chest, cardio: false);
    controller.tapChip(chest);
    expect(controller.partsOpen, isTrue);
    final all = controller.hits.length;

    controller.tapPart(MusclePart.upperChest);
    expect(controller.hits, isNotEmpty);
    expect(controller.hits.length, lessThan(all));
    expect(controller.hits.map((e) => e.part).toSet(), {MusclePart.upperChest});

    controller.equipment = Equipment.dumbbell;
    expect(controller.hits.map((e) => e.equipment).toSet(), {
      Equipment.dumbbell,
    });
    controller.equipment = null;

    controller.tapChip(chest);
    expect(
      (controller.partsOpen, controller.part),
      (false, MusclePart.upperChest),
    );
    controller.tapChip(chest);
    controller.tapPart(MusclePart.upperChest);
    expect(controller.hits.length, all);

    for (final other in [allChip, cardioChip]) {
      controller
        ..tapChip(chest)
        ..tapPart(MusclePart.chest)
        ..tapChip(other);
      expect((controller.part, controller.partsOpen), (null, false));
    }
    controller
      ..tapChip(chest)
      ..tapPart(MusclePart.upperChest)
      ..clearFilters();
    expect((controller.part, controller.partsOpen), (null, false));
    controller.dispose();
  });

  test('own and deleted exercises show with the muscle only', () async {
    final stores = sampleStores();
    final own = await createOwn(stores);
    final gone = await createOwn(stores, name: 'Sled press');
    await stores.exercises.delete(gone.id);
    final controller = BrowserController(stores.exercises)
      ..chip = (muscle: Muscle.quads, cardio: false);
    expect(controller.hits.map((e) => e.id), contains(own.id));
    expect(controller.deleted.map((e) => e.id), [gone.id]);

    // Quads are not split, so the filter is tried with a part of the back.
    controller
      ..chip = (muscle: Muscle.back, cardio: false)
      ..tapPart(MusclePart.upperChest);
    expect(controller.hits.where((e) => e.isOwn), isEmpty);
    expect(controller.deleted, isEmpty);
    controller.dispose();
  });
}
