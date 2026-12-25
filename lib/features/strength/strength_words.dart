import '../../domain/calendar.dart';
import '../../domain/insights.dart';
import '../../domain/profile.dart';
import '../../domain/strength_waves.dart';
import '../../domain/wording.dart';
import 'strength_texts.dart';
import 'wave_painter.dart';
import 'wave_scene.dart';

/// The big number of the card and the words below it, for [day].
typedef Headline = ({String value, String note});

/// Over this many days, dates are written as months.
const _longSpan = 300;

/// The estimate of an exercise on [day], in kg.
double _kgOn(ExerciseStrength e, DateTime today, DateTime day) =>
    e.toKg * ratioOn(e, day) / ratioOn(e, today);

Headline _start(WaveModel model, WeightUnit unit) {
  final picked = model.picked;
  if (picked != null) {
    return (
      value: wholeWeightText(picked.toKg, unit),
      note: picked.exercise.name,
    );
  }
  return (value: 'Your start', note: 'repeat an exercise to see it grow');
}

Headline _empty(WaveModel model) => (
  value: notYetText,
  note: switch (model.muscle) {
    final muscle? => 'No ${muscle.label.toLowerCase()} exercises yet',
    null => 'repeat an exercise first',
  },
);

/// [past] is the day that was dragged to.
Headline headlineOf(
  WaveModel model, {
  required Timeframe frame,
  required WeightUnit unit,
  DateTime? past,
}) {
  if (model.about.isEmpty) return _empty(model);
  if (!model.grown) return _start(model, unit);
  final span = model.span;
  final picked = model.picked;
  final day = past ?? span.today;
  final trained = model.about.any((e) => span.pointsOf(e).isNotEmpty);
  final value = picked != null && past != null
      ? wholeWeightText(_kgOn(picked, span.today, past), unit)
      : picked != null
      ? shareText(model.gainOf(picked))
      : !trained
      ? notTrainedText
      : shareText(averageGain(model.about, span.from, day));
  final when = past == null
      ? (span.sinceStart
            ? 'since ${monthYearText(span.from)}'
            : 'in ${frame.label}')
      : span.days > _longSpan
      ? 'in ${monthYearText(past)}'
      : 'on ${shortDayText(past)}';
  final about = picked != null
      ? '${picked.exercise.name}, '
      : model.muscle != null
      ? '${model.muscle!.label}, '
      // Nothing gained or lost is not called stronger.
      : past == null && value.startsWith('+')
      ? 'stronger '
      : '';
  return (value: value, note: '$about$when');
}

/// The start, the new years and today below the picture.
List<WaveDate> datesOf(WaveModel model) {
  if (!model.grown) return const [];
  final span = model.span;
  final long = span.days > _longSpan;
  final solo = model.picked != null;
  return [
    (
      x: 18,
      text: long ? shortMonthText(span.from) : shortDayText(span.from),
      align: 0,
    ),
    if (long)
      for (var year = span.from.year + 1; year <= span.today.year; year++)
        if (_yearX(span, year, solo) case final x when x > 96 && x < 290)
          (x: x, text: '$year', align: 0.5),
    (x: 348, text: 'Today', align: 1),
  ];
}

double _yearX(WaveSpan span, int year, bool solo) {
  final share = daysBetween(span.from, DateTime(year)) / span.days;
  return solo ? WaveLayout.soloX(share) : share * WaveLayout.width;
}

/// The first and the latest estimate of the exercise shown alone.
WaveEnds? endsOf(WaveModel model, WeightUnit unit) {
  final picked = model.picked;
  if (picked == null || !model.grown) return null;
  return (
    first: wholeWeightText(
      _kgOn(picked, model.span.today, model.span.from),
      unit,
    ),
    last: wholeWeightText(picked.toKg, unit),
  );
}

/// What the picture says to a screen reader.
String pictureText(WaveModel model) {
  String gain(ExerciseStrength e) => !model.grown || e.points.length < 2
      ? startText
      : shareText(model.gainOf(e));
  return [
    if (model.grown)
      'All together '
          '${shareText(averageGain(model.about, model.span.from, model.span.today))}',
    for (final e in model.picked != null ? [model.picked!] : model.ranked)
      '${e.exercise.name} ${gain(e)}',
  ].join(', ');
}
