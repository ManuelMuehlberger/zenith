import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/mood.dart';
import 'package:zenith/features/mood/mood_view.dart';

MoodBin _bin(int day) => MoodBin(
  from: DateTime(2026, 12, day),
  to: DateTime(2026, 12, day),
  entries: const [0],
  mean: 3,
);

void main() {
  test('a mood stands out until it is tapped again', () {
    final view = MoodView()..toggle(2);

    expect(view.only, 2);
    expect(view.picked, isTrue);
    view.toggle(2);
    expect(view.picked, isFalse);
  });

  test('a second tap on a column clears it, another one picks it', () {
    final view = MoodView()..tap(_bin(1));

    expect(view.pick!.from, DateTime(2026, 12));
    view.tap(_bin(2));
    expect(view.pick!.to, DateTime(2026, 12, 2));
    view.tap(_bin(2));
    expect(view.pick, isNull);
  });

  test('a tap while a mood stands out, or on nothing, clears', () {
    final view = MoodView()
      ..toggle(4)
      ..tap(_bin(1));
    expect(view.picked, isFalse);

    view
      ..tap(_bin(1))
      ..tap(null);
    expect(view.picked, isFalse);
  });
}
