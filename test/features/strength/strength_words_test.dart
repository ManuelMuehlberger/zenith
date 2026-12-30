import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/domain/muscle.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/domain/strength_waves.dart';
import 'package:zenith/features/strength/strength_words.dart';
import 'package:zenith/features/strength/wave_scene.dart';
import 'package:zenith/theme/palettes.dart';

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
    tones: WaveTones.light,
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

  test('one exercise changes by the difference of its two numbers', () {
    for (final (percent, value) in [
      // 50 to 80 kg.
      (60.0, '+30 kg'),
      // 50 to 45 kg.
      (-10.0, '−5 kg'),
      // 50 to 50.4 kg, both written 50.
      (0.8, 'Same'),
    ]) {
      final model = _model(
        all: [strength('a', percent: percent)],
        picked: 'a',
      );
      final ends = endsOf(model, WeightUnit.kg)!;

      expect(_headline(model).value, value, reason: '$percent');
      expect(pictureText(model, WeightUnit.kg), endsWith(value));
      expect(ends.first, '50 kg');
    }
    expect(
      headlineOf(
        _model(picked: 'a'),
        frame: Timeframe.all,
        unit: WeightUnit.lb,
      ).value,
      // 110 lb to 176 lb.
      '+66 lb',
    );
  });

  test('no percent says more than the two weights beside it', () {
    final list = [strength('a', percent: 0.8)];
    final model = _model(all: list);

    expect(pictureText(model, WeightUnit.kg), 'All together Same, a Same');
    expect(_headline(model).value, 'Same');
    // In lb the same two weights are written 110 and 111.
    expect(pictureText(model, WeightUnit.lb), 'All together +1%, a +1%');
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
    expect(pictureText(_model(all: list), WeightUnit.kg), 'a start');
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
    expect(
      pictureText(_model(), WeightUnit.kg),
      'All together +40%, a +60%, b +20%',
    );
  });

  test('says the break that is dragged over', () {
    final list = [
      strength('a', ago: const [300, 290, 40, 2]),
    ];
    final model = WaveModel(
      all: list,
      span: WaveSpan(
        list,
        Timeframe.all,
        today,
        trained: [for (final p in list.single.points) p.date],
      ),
      tones: WaveTones.light,
    );
    final fold = model.span.folds.single;
    final share = (fold.from + 5) / waveSteps;

    expect(dayOrBreak(model, share), '8 months off');
    expect(dayOrBreak(model, 0), isNot(contains('off')));
    expect(
      headlineOf(
        model,
        frame: Timeframe.all,
        unit: WeightUnit.kg,
        past: model.span.dayAt(share),
      ).note,
      '8 months off',
    );
    expect(pictureText(model, WeightUnit.kg), endsWith(', 8 months off'));
  });
}
