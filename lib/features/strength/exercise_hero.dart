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
  const ExerciseHero({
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

  ExerciseMeasure get _measure => ExerciseMeasure.of(report);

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
            _chart(charted, at!),
            const SizedBox(height: 12),
            _set(context, shown),
          ],
        ],
      ),
    );
  }

  Widget _top(BuildContext context, ExerciseSession? shown) => Wrap(
    alignment: WrapAlignment.spaceBetween,
    crossAxisAlignment: WrapCrossAlignment.end,
    spacing: 12,
    runSpacing: 8,
    children: [
      Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 8,
        children: [
          Text(
            shown == null
                ? notYetText
                : _measure.text(_measure.valueOf(shown), unit),
            style: ZText.number.copyWith(
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
            textScaler: MediaQuery.textScalerOf(
              context,
            ).clamp(maxScaleFactor: 1.3),
          ),
          _legend(context),
        ],
      ),
      if (report.sessions.isNotEmpty) ?_gain(),
    ],
  );

  /// The white mark stands for the line, which needs a weight.
  Widget _legend(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    spacing: 7,
    children: [
      if (_measure == ExerciseMeasure.weight)
        Container(
          width: 14,
          height: 4,
          decoration: BoxDecoration(
            color: context.z.onNight,
            borderRadius: const BorderRadius.all(Radius.circular(2)),
          ),
        ),
      Flexible(child: Text(_measure.label, style: ZText.small)),
    ],
  );

  /// Null until there is something to compare.
  Widget? _gain() {
    final dates = report.sessions.map((s) => s.workout.startedAt);
    if (!trainedIn(dates, frame, today)) {
      return const Text(notTrainedText, style: ZText.label);
    }
    final gain = report.gainKg;
    if (gain == null) return null;
    // The difference of the whole numbers that are shown for both ends.
    final last = report.sessions.lastWhere((s) => s.oneRepMaxKg > 0);
    final whole =
        weightIn(last.oneRepMaxKg, unit).round() -
        weightIn(last.oneRepMaxKg - gain, unit).round();
    final text = whole == 0
        ? 'Same'
        : '${whole > 0 ? '+' : ''}${numberText(whole)} ${unit.name}';
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      spacing: 3,
      children: [
        Text(text, style: ZText.label),
        Text(
          // The gain starts with the first workout with weight.
          frame == Timeframe.all
              ? sinceMonthText(
                  report.sessions
                      .firstWhere((s) => s.oneRepMaxKg > 0)
                      .workout
                      .startedAt,
                )
              : 'in ${frame.label}',
          style: ZText.small,
        ),
      ],
    );
  }

  Widget _chart(List<ExerciseSession> charted, int at) => ExerciseChart(
    points: [
      for (final session in charted)
        LiftPoint(
          date: session.workout.startedAt,
          step: _measure.stepOf(session),
          line: _measure == ExerciseMeasure.weight ? session.oneRepMaxKg : null,
          inFrame: session.inFrame,
        ),
    ],
    today: today,
    shown: at,
    selected: selected,
    onSelected: onSelected,
    stepText: (step, {required long}) =>
        _measure.stepText(step, unit, withUnit: long),
    semanticLabel: _measure == ExerciseMeasure.weight
        ? 'One-rep max and heaviest set'
        : _measure.label,
    describe: (index) {
      final session = charted[index];
      final day = dayText(session.workout.startedAt, today);
      final value = _measure.text(_measure.valueOf(session), unit);
      if (_measure != ExerciseMeasure.weight) return '$day, $value';
      final set = setText(_measure.setOf(session), unit);
      return '$day, $value, heaviest set $set';
    },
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
        Text(setText(_measure.setOf(shown), unit), style: ZText.label),
      ],
    ),
  );
}
