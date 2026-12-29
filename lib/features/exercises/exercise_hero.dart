import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../domain/breaks.dart';
import '../../domain/calendar.dart';
import '../../domain/insights.dart';
import '../../domain/profile.dart';
import '../../domain/wording.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/surfaces.dart';
import 'exercise_chart.dart';
import 'exercise_chart_layout.dart';
import 'exercise_measure.dart';
import 'span_button.dart';

/// The number of an exercise, its stairs and line over time and the set behind
/// them.
class ExerciseHero extends StatelessWidget {
  ExerciseHero({
    required this.report,
    required this.frame,
    required this.unit,
    required this.today,
    required this.selected,
    required this.onSelected,
    required this.onFrame,
    super.key,
  });
  final ExerciseReport report;
  final Timeframe frame;
  final WeightUnit unit;
  final DateTime today;

  /// The workout picked by dragging, see [ExerciseMeasure.charted].
  final int? selected;
  final ValueChanged<int?> onSelected;
  final ValueChanged<Timeframe> onFrame;

  /// Worked out once, as it goes through all workouts.
  late final ExerciseMeasure _measure = ExerciseMeasure.of(
    report,
    frame,
    today,
  );

  /// What stands below the number. Nothing with weight, where the number itself
  /// says that it is the max.
  String? get _label => _measure != ExerciseMeasure.weight
      ? _measure.label
      : report.withBody
      ? 'with body weight'
      : null;

  @override
  Widget build(BuildContext context) {
    final charted = _measure.charted(report.sessions, frame, today);
    final at = charted.isEmpty ? null : selected ?? _measure.current(charted);
    final shown = at == null ? null : charted[at];
    return ZCard(
      surface: ZSurface.orange,
      padding: const EdgeInsets.fromLTRB(
        ZSize.cardPadding,
        20,
        ZSize.cardPadding,
        16,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _top(context, shown),
          // Never an empty chart (GR6).
          if (shown != null) ...[
            const SizedBox(height: 14),
            _chart(charted, _gaps(charted), at!),
            const SizedBox(height: 12),
            _set(context, shown),
          ],
        ],
      ),
    );
  }

  /// The number and, to its right, the gain. Without room for both the gain
  /// moves below and starts at the left like the rest.
  Widget _top(BuildContext context, ExerciseSession? shown) {
    final value = shown == null
        ? notYetText
        : _measure.text(_measure.valueOf(shown), unit);
    final label = _label;
    final isMax = _measure == ExerciseMeasure.weight && shown != null;
    final number = TextSpan(
      text: value,
      style: ZText.number.copyWith(
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
      children: [
        if (isMax) const TextSpan(text: ' $maxText', style: ZText.numberWord),
      ],
    );
    final scaler = MediaQuery.textScalerOf(context);
    final numberScaler = scaler.clamp(maxScaleFactor: 1.3);
    final span = _span();

    double width(InlineSpan text, TextScaler scaler) {
      final painter = TextPainter(
        text: TextSpan(
          style: DefaultTextStyle.of(context).style,
          children: [text],
        ),
        textDirection: Directionality.of(context),
        textScaler: scaler,
      )..layout();
      final width = painter.width;
      painter.dispose();
      return width;
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final left = max(
          width(number, numberScaler),
          label == null
              ? 0.0
              : width(TextSpan(text: label, style: ZText.small), scaler),
        );
        final right = span == null
            ? 0.0
            : 2 * SpanButton.side +
                  max(
                    width(
                      TextSpan(text: span.gain, style: ZText.label),
                      scaler,
                    ),
                    width(
                      TextSpan(text: span.words, style: ZText.small),
                      scaler,
                    ),
                  );
        final beside = left + 12 + right <= constraints.maxWidth;
        final first = Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 8,
          children: [
            Text.rich(
              number,
              textScaler: numberScaler,
              semanticsLabel: isMax ? '$value, ${_measure.label}' : null,
            ),
            if (label != null) Text(label, style: ZText.small),
          ],
        );
        final second = span == null
            ? null
            : SpanButton(
                frame: span.frame,
                choices: span.choices,
                gain: span.gain,
                words: span.words,
                atEnd: beside,
                onChanged: onFrame,
              );
        return beside
            ? Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [first, ?second],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 8,
                children: [first, ?second],
              );
      },
    );
  }

  /// The timeframe and the gain in it. Null until there is something to
  /// compare. Reps and time have no gain and always show six months or more, so
  /// that is what they can choose from.
  ({Timeframe frame, List<Timeframe> choices, String? gain, String words})?
  _span() {
    final sessions = report.sessions;
    if (sessions.isEmpty) return null;
    final weight = _measure == ExerciseMeasure.weight;
    final shown = weight || frame == Timeframe.all ? frame : Timeframe.months6;
    final trained = trainedIn(
      sessions.map((s) => s.workout.startedAt),
      shown,
      today,
    );
    if (trained && sessions.length < 2) return null;
    final gainKg = weight && trained ? report.gainKg : null;
    final gain = gainKg == null ? null : _gainText(gainKg);
    // The gain starts with the first workout with weight.
    final start = sessions.firstWhere((s) => gain == null || s.oneRepMaxKg > 0);
    return (
      frame: shown,
      choices: weight
          ? Timeframe.values
          : const [Timeframe.months6, Timeframe.all],
      gain: trained ? gain : 'Not trained',
      words: shown == Timeframe.all
          ? sinceMonthText(start.workout.startedAt)
          : trained && gain == null
          ? shown.label
          : 'in ${shown.label}',
    );
  }

  String _gainText(double gainKg) {
    final last = report.sessions.lastWhere((s) => s.oneRepMaxKg > 0);
    return estimateChangeText(
      last.oneRepMaxKg - gainKg,
      last.oneRepMaxKg,
      unit,
    );
  }

  /// For each of [charted] the day of the first workout without weight after it
  /// and before the next one, which leaves a gap in the chart of weights.
  List<DateTime?> _gaps(List<ExerciseSession> charted) {
    final gaps = List<DateTime?>.filled(charted.length, null);
    if (_measure != ExerciseMeasure.weight) return gaps;
    var before = -1;
    // Both are oldest first.
    for (final session in report.sessions) {
      final day = session.workout.startedAt;
      while (before + 1 < charted.length &&
          charted[before + 1].workout.startedAt.isBefore(day)) {
        before++;
      }
      if (before >= 0 && session.oneRepMaxKg <= 0) gaps[before] ??= day;
    }
    return gaps;
  }

  Widget _chart(List<ExerciseSession> charted, List<DateTime?> gaps, int at) =>
      ExerciseChart(
        points: [
          for (final (index, session) in charted.indexed)
            LiftPoint(
              date: session.workout.startedAt,
              step: _measure.stepOf(session),
              // Without the body weight, as the stairs are.
              line: _measure == ExerciseMeasure.weight
                  ? session.oneRepMaxKg - session.bodyKg
                  : null,
              inFrame: session.inFrame,
              gapFrom: gaps[index],
            ),
        ],
        condense: frame == Timeframe.all,
        // A short timeframe has too few workouts to tell what is usual.
        breakDays: breakDays([
          for (final session in _measure.charted(
            report.sessions,
            Timeframe.all,
            today,
          ))
            session.workout.startedAt,
        ]),
        today: today,
        shown: at,
        selected: selected,
        onSelected: onSelected,
        stepText: (step, {required long}) => _measure.stepText(
          step,
          unit,
          withUnit: long,
          equipment: report.exercise.equipment,
        ),
        semanticLabel: _measure == ExerciseMeasure.weight
            ? 'One-rep max and heaviest set'
            : _measure.label,
        describe: (index) {
          final session = charted[index];
          final day = dayText(session.workout.startedAt, today);
          final value = _measure.text(_measure.valueOf(session), unit);
          if (_measure != ExerciseMeasure.weight) return '$day, $value';
          final set = _setText(session);
          return '$day, $value, heaviest set $set';
        },
      );

  /// Added weight keeps its `+`, as on the progress page.
  String _setText(ExerciseSession session) => setText(
    _measure.setOf(session),
    unit,
    equipment: report.exercise.equipment,
  );

  Widget _set(BuildContext context, ExerciseSession shown) => Container(
    padding: const EdgeInsets.only(top: 12),
    decoration: BoxDecoration(
      border: Border(
        top: BorderSide(color: context.z.onAccent.withValues(alpha: 0.22)),
      ),
    ),
    child: Wrap(
      alignment: WrapAlignment.spaceBetween,
      spacing: 12,
      runSpacing: 4,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 7,
          children: [
            Container(
              width: 12,
              height: 12,
              decoration: BoxDecoration(
                color: context.z.onAccent,
                borderRadius: const BorderRadius.all(Radius.circular(3)),
              ),
            ),
            Flexible(
              child: Text(
                '${_measure.setLabel}, '
                '${dayText(shown.workout.startedAt, today)}',
                style: ZText.body,
              ),
            ),
          ],
        ),
        Text(_setText(shown), style: ZText.label),
      ],
    ),
  );
}
