import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/domain/muscle.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/domain/strength_waves.dart';
import 'package:zenith/features/strength/strength_words.dart';
import 'package:zenith/features/strength/wave_scene.dart';

import 'strength_harness.dart';

final _list = [
  strength('a', percent: 60, ago: const [500, 2]),
  strength('b', percent: 20, ago: const [500, 2], main: Muscle.back),
];

WaveModel _model({
  List<ExerciseStrength>? all,
  Timeframe frame = Timeframe.all,
  Muscle? muscle,
  String? picked,
}) {
  final list = all ?? _list;
  return WaveModel(
    all: list,
    span: WaveSpan(list, frame, today),
    muscle: muscle,
    picked: picked,
  );
}

Headline _headline(
  WaveModel m, [
  Timeframe f = Timeframe.all,
  DateTime? past,
]) => headlineOf(m, frame: f, unit: WeightUnit.kg, past: past);

void main() {
  test('says the gain and since when', () {
    expect(_headline(_model()), (
      value: '+40%',
      note: 'stronger since August 2025',
    ));
    expect(
      _headline(_model(muscle: Muscle.back)).note,
      'Back, since August 2025',
    );
    expect(_headline(_model(picked: 'a')).note, 'a, since August 2025');
  });

  test('says a day or a month that was dragged to', () {
    final past = today.subtract(const Duration(days: 100));

    expect(_headline(_model(), Timeframe.all, past).note, 'in September 2026');
    final short = _model(frame: Timeframe.weeks4);
    final back = today.subtract(const Duration(days: 10));
    expect(_headline(short, Timeframe.weeks4, back).note, 'on 12 Dec');
    expect(_headline(_model(picked: 'a'), Timeframe.all, past).value, '50 kg');
  });

  test('is the start before anything was repeated', () {
    final list = [
      strength('a', percent: null, ago: const [0]),
    ];

    expect(_headline(_model(all: list)).value, 'Your start');
    expect(_headline(_model(all: list, picked: 'a')).value, '50 kg');
    expect(datesOf(_model(all: list)), isEmpty);
    expect(endsOf(_model(all: list, picked: 'a'), WeightUnit.kg), isNull);
    expect(pictureText(_model(all: list)), 'a start');
  });

  test('has words without weight and for a muscle without it', () {
    expect(_headline(_model(all: const [])).value, 'Not yet');
    expect(
      _headline(_model(muscle: Muscle.glutes)).note,
      'No glutes exercises yet',
    );
  });

  test('says that nothing was trained lately', () {
    final list = [
      strength('a', ago: const [500, 100]),
    ];

    expect(
      _headline(_model(all: list, frame: Timeframe.days7), Timeframe.days7),
      (value: 'Not trained lately', note: 'in 7 days'),
    );
  });

  test('dates the picture and names the ends of one wave', () {
    expect(datesOf(_model()).map((d) => d.text), ['Aug 2025', '2026', 'Today']);
    expect(datesOf(_model(picked: 'a')).map((d) => d.text).first, 'Aug 2025');
    expect(endsOf(_model(picked: 'a'), WeightUnit.kg), (
      first: '50 kg',
      last: '80 kg',
    ));
    expect(pictureText(_model()), 'All together +40%, a +60%, b +20%');
  });
}
