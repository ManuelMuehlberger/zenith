import '../../domain/breaks.dart';
import '../../domain/insights.dart';
import '../../domain/profile.dart';
import '../../domain/strength_waves.dart';
import '../../domain/wording.dart';
import 'strength_texts.dart';
import 'wave_painter.dart';
import 'wave_scene.dart';

/// `5 months off`
String offText(TimeBreak rest) => '${rest.length} off';

/// What a screen reader says of the day at [share] of the picture.
String dayOrBreak(WaveModel model, double share) {
  final day = model.span.dayAt(share);
  final off = model.span.breakOn(day);
  return off == null ? dayText(day, model.span.today) : offText(off);
}

/// The big number of the card and the words below it, for [day].
typedef Headline = ({String value, String note});

/// Over this many days, dates are written as months.
const _longSpan = 300;

/// The estimate of an exercise on [day], in kg.
double _kgOn(ExerciseStrength e, DateTime today, DateTime day) =>
    e.toKg * ratioOn(e, day) / ratioOn(e, today);

/// Whether every one of [exercises] is shown with the same weight on [day] as
/// at the start, so that no percent beside them may say otherwise (HI5).
bool _sameShown(
  WaveModel model,
  Iterable<ExerciseStrength> exercises,
  DateTime day,
  WeightUnit unit,
) => exercises.every(
  (e) =>
      shownEstimate(e.fromKg, unit) ==
      shownEstimate(
        day == model.span.today ? e.toKg : _kgOn(e, model.span.today, day),
        unit,
      ),
);

/// The share of one wave on [day], for the legend and the screen reader.
String waveShare(
  WaveModel model,
  ExerciseStrength e,
  DateTime day,
  WeightUnit unit,
) {
  if (!model.grown || e.points.length < 2) return startText;
  if (_sameShown(model, [e], day, unit)) return shownChangeText(0, unit);
  return shareText(model.gainOf(e, day));
}

/// The share of all waves together on [day].
String overallShare(WaveModel model, DateTime day, WeightUnit unit) =>
    _sameShown(model, model.about, day, unit)
    ? shownChangeText(0, unit)
    : shareText(averageGain(model.about, model.span.from, day));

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
  // One exercise is named in kg, several in percent (HI5).
  final value = picked != null && past != null
      ? wholeWeightText(_kgOn(picked, span.today, past), unit)
      : picked != null
      ? estimateChangeText(picked.fromKg, picked.toKg, unit)
      : !trained
      ? notTrainedText
      : overallShare(model, day, unit);
  final off = past == null ? null : span.breakOn(past);
  final when = off != null
      ? offText(off)
      : past == null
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
        if (_yearX(span, year, solo) case final x
            when x > 96 && x < 290 && span.breakOn(DateTime(year)) == null)
          (x: x, text: '$year', align: 0.5),
    (x: 348, text: 'Today', align: 1),
  ];
}

double _yearX(WaveSpan span, int year, bool solo) {
  final share = span.stepOf(DateTime(year)) / waveSteps;
  return solo ? WaveLayout.soloX(share) : share * WaveLayout.width;
}

/// The first and the latest estimate of the exercise shown alone.
WaveEnds? endsOf(WaveModel model, WeightUnit unit) {
  final picked = model.picked;
  if (picked == null || !model.grown) return null;
  return (
    first: wholeWeightText(picked.fromKg, unit),
    last: wholeWeightText(picked.toKg, unit),
  );
}

/// What the picture says to a screen reader.
String pictureText(WaveModel model, WeightUnit unit) {
  final today = model.span.today;
  if (model.picked case final one? when model.grown && one.points.length > 1) {
    return [
      '${one.exercise.name} ${spanText(one.fromKg, one.toKg, unit)}',
      estimateChangeText(one.fromKg, one.toKg, unit),
      for (final fold in model.span.folds) offText(fold.rest),
    ].join(', ');
  }
  return [
    if (model.grown) 'All together ${overallShare(model, today, unit)}',
    for (final e in model.picked != null ? [model.picked!] : model.ranked)
      '${e.exercise.name} ${waveShare(model, e, today, unit)}',
    if (model.grown)
      for (final fold in model.span.folds) offText(fold.rest),
  ].join(', ');
}
