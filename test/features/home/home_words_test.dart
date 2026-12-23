import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/muscle.dart';
import 'package:zenith/features/home/home_words.dart';

void main() {
  final today = DateTime(2026, 12, 22);

  test('the first card says which muscles are rested', () {
    expect(
      restedText([Muscle.chest, Muscle.shoulders]),
      'Chest and shoulders are rested',
    );
    expect(restedText([Muscle.back]), 'Back is rested');
    expect(restedText([Muscle.quads]), 'Quads are rested');
  });

  test('the other cards say when they were trained', () {
    String ago(int days) =>
        lastTrainedText(DateTime(2026, 12, 22 - days, 23), today);
    expect(ago(0), 'Trained today');
    expect(ago(1), 'Last trained yesterday');
    expect(ago(3), 'Last trained on Saturday');
    expect(ago(7), 'Last trained 1 week ago');
    expect(ago(15), 'Last trained 2 weeks ago');
  });

  test('a list of exercises reads as one sentence', () {
    expect(
      exerciseListText([
        'Front squat',
        'Romanian deadlift',
        'Leg press',
        'EZ curl',
        'T-bar row',
      ]),
      'Front squat, Romanian deadlift, leg press, EZ curl, T-bar row',
    );
  });

  test('days and months are written out', () {
    expect(longDayText(DateTime(2026, 12, 2)), 'Wednesday 2 December');
    expect(monthName(DateTime(2027)), 'January');
  });
}
