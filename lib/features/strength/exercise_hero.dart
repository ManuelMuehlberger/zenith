import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../domain/insights.dart';
import '../../domain/profile.dart';
import '../../domain/wording.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/surfaces.dart';
import 'exercise_chart.dart';
import 'exercise_chart_layout.dart';
import 'exercise_measure.dart';
import 'strength_texts.dart';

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
    super.key,
  });
  final ExerciseReport report;
  final Timeframe frame;
  final WeightUnit unit;
  final DateTime today;

  /// The workout picked by dragging, see [ExerciseMeasure.charted].
  final int? selected;
  final ValueChanged<int?> onSelected;

  /// Worked out once, as it goes through all workouts.
  late final ExerciseMeasure _measure = ExerciseMeasure.of(
    report,
    frame,
    today,
  );

  String get _label => _measure == ExerciseMeasure.weight && report.withBody
      ? 'One-rep max with body weight'
      : _measure.label;

  /// The mark before the word below the number.
  static const _mark = 14.0;
  static const _markGap = 7.0;
  double get _markWidth =>
      _measure == ExerciseMeasure.weight ? _mark + _markGap : 0;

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
    final number = ZText.number.copyWith(
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final scaler = MediaQuery.textScalerOf(context);
    final numberScaler = scaler.clamp(maxScaleFactor: 1.3);
    final gain = report.sessions.isEmpty ? null : _gain();

    double width(String text, TextStyle style, TextScaler scaler) {
      final painter = TextPainter(
        text: TextSpan(
          text: text,
          style: DefaultTextStyle.of(context).style.merge(style),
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
          width(value, number, numberScaler),
          width(_label, ZText.small, scaler) + _markWidth,
        );
        final right = gain == null
            ? 0.0
            : max(
                width(gain.$1, ZText.label, scaler),
                width(gain.$2 ?? '', ZText.small, scaler),
              );
        final beside = left + 12 + right <= constraints.maxWidth;
        final first = Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 8,
          children: [
            Text(value, style: number, textScaler: numberScaler),
            _legend(context),
          ],
        );
        final second = gain == null
            ? null
            : Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: beside
                    ? CrossAxisAlignment.end
                    : CrossAxisAlignment.start,
                spacing: 3,
                children: [
                  Text(gain.$1, style: ZText.label),
                  if (gain.$2 case final note?) Text(note, style: ZText.small),
                ],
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

  /// The white mark stands for the line, which needs a weight.
  Widget _legend(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    spacing: _markGap,
    children: [
      if (_measure == ExerciseMeasure.weight)
        Container(
          width: _mark,
          height: 4,
          decoration: BoxDecoration(
            color: context.z.onNight,
            borderRadius: const BorderRadius.all(Radius.circular(2)),
          ),
        ),
      Flexible(child: Text(_label, style: ZText.small)),
    ],
  );

  /// The gain and what it is measured over. Null until there is something to
  /// compare.
  (String, String?)? _gain() {
    final dates = report.sessions.map((s) => s.workout.startedAt);
    if (!trainedIn(dates, frame, today)) {
      return (notTrainedText, null);
    }
    final gain = report.gainKg;
    if (gain == null || _measure != ExerciseMeasure.weight) return null;
    // The difference of the whole numbers that are shown for both ends.
    final last = report.sessions.lastWhere((s) => s.oneRepMaxKg > 0);
    final whole =
        weightIn(last.oneRepMaxKg, unit).round() -
        weightIn(last.oneRepMaxKg - gain, unit).round();
    final text = whole == 0
        ? 'Same'
        : '${whole > 0 ? '+' : ''}${numberText(whole)} ${unit.name}';
    return (
      text,
      // The gain starts with the first workout with weight.
      frame == Timeframe.all
          ? sinceMonthText(
              report.sessions
                  .firstWhere((s) => s.oneRepMaxKg > 0)
                  .workout
                  .startedAt,
            )
          : 'in ${frame.label}',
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
            : _label,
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
        top: BorderSide(color: context.z.ink.withValues(alpha: 0.22)),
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
                color: context.z.ink,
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
