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
}
