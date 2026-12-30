import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/features/running/window_places.dart';

const _shape = WindowShape(
  cards: [400, 300, 190],
  rowSlot: 68,
  addSlot: 56,
  coverSpace: 230,
);

void main() {
  test('at the start the first card stands below the cover', () {
    final places = WindowPlaces.at(_shape, 0);

    expect(places.cardTop, firstTop + 230);
    expect(places.cover, 0);
  });

  test('the first exercise has its following rows below the card', () {
    final places = WindowPlaces.at(_shape, 1);

    expect((places.cardTop, places.cardHeight), (firstTop, 400));
    // Under the card, below it, then "Add exercise".
    expect(places.rows, [firstTop, firstTop + 400, firstTop + 468]);
    expect(places.scale, 1);
  });

  test('the exercise before is a row above the card', () {
    final places = WindowPlaces.at(_shape, 2);

    expect((places.cardTop, places.cardHeight), (restTop(68), 300));
    expect(places.rows[0], places.cardTop - 68);
    expect(places.rows[1], places.cardTop);
  });

  test('between two exercises the card is 4.5% smaller', () {
    final places = WindowPlaces.at(_shape, 1.5);

    expect(places.scale, closeTo(0.955, 1e-9));
    expect(places.cardHeight, 350);
    expect(places.faceShift(0), -175);
    expect(places.faceShift(1), 175);
    expect(places.showsFace(2), isFalse);
  });

  test('takes over what is left of an animated change', () {
    final places = WindowPlaces.at(_shape, 1, heightShift: -20, topShift: 5);

    expect((places.cardHeight, places.cardTop), (380, firstTop + 5));
  });

  test('a lifted window moves the card and the rows up', () {
    const lifted = WindowShape(
      cards: [400, 300, 190],
      rowSlot: 68,
      addSlot: 56,
      lift: 40,
    );
    final places = WindowPlaces.at(lifted, 2);
    final standing = WindowPlaces.at(_shape, 2);

    expect(places.cardTop, standing.cardTop - 40);
    expect(places.rows, [for (final top in standing.rows) top - 40]);
  });

  test('a raised card stands higher, and the row above with it', () {
    const raised = WindowShape(
      cards: [400, 300, 190],
      rowSlot: 68,
      addSlot: 56,
      raised: [0, 20],
    );
    final places = WindowPlaces.at(raised, 2);

    expect((places.cardTop, places.cardHeight), (restTop(68) - 20, 300));
    expect(places.rows[0], places.cardTop - 68);
    expect(WindowPlaces.at(raised, 1).cardTop, firstTop);
  });

  test('a row with a clock is taller only away from the card', () {
    const tall = WindowShape(
      cards: [400, 300, 190],
      rowSlot: 68,
      addSlot: 56,
      taller: [44, 0],
    );

    // In the card nothing changes.
    final at = WindowPlaces.at(tall, 1);
    expect(at.slots, [68, 68, 56]);
    expect((at.cardTop, at.rows[1]), (firstTop, firstTop + 400));
    // As the row above it pushes the card down.
    final below = WindowPlaces.at(tall, 2);
    expect(below.cardTop, restTop(112));
    expect(below.rows[0], below.cardTop - 112);
    // It grows with the way while the list rolls.
    expect(WindowPlaces.at(tall, 1.5).slots.first, 90);
    expect(
      WindowPlaces.at(tall, 1.999999).cardTop,
      closeTo(below.cardTop, 0.001),
    );
  });
}
