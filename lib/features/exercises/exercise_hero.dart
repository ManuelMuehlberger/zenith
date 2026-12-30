import 'package:material_ui/material_ui.dart';

import '../../domain/breaks.dart';
import '../../domain/insights.dart';
import '../../domain/profile.dart';
import '../../domain/wording.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/navigation.dart';
import '../../ui/surfaces.dart';
import 'exercise_chart.dart';
import 'exercise_chart_layout.dart';
import 'exercise_measure.dart';

/// The number of an exercise, its stairs and line over time and the set behind
/// them, over the workouts of a timeframe.
class ExerciseHero extends StatelessWidget {
  ExerciseHero({
    required this.report,
    required this.frame,
    required this.unit,
    required this.today,
    required this.selected,
    required this.onSelected,
    required this.onFrame,
    this.byWeight,
    this.onByWeight,
    super.key,
  });
  final ExerciseReport report;

  /// The timeframe of the app. Without a workout in it the card shows a longer
  /// one.
  final Timeframe frame;
  final WeightUnit unit;
  final DateTime today;

  /// The workout picked by dragging, see [ExerciseMeasure.charted].
  final int? selected;
  final ValueChanged<int?> onSelected;
  final ValueChanged<Timeframe> onFrame;

  /// Which view is chosen, see [ExerciseMeasure.of].
  final bool? byWeight;
  final ValueChanged<bool>? onByWeight;

  static const double _side = 4;

  late final ExerciseMeasure _measure = ExerciseMeasure.of(
    report,
    frame,
    today,
    byWeight: byWeight,
  );

  /// Worked out once, as they go through all workouts.
  late final Timeframe _shownFrame = _measure.frameFor(
    report.sessions,
    frame,
    today,
  );

  @override
  Widget build(BuildContext context) {
    final charted = _measure.charted(report.sessions, frame, today);
    final at = charted.isEmpty ? null : selected ?? _measure.current(charted);
    final shown = at == null ? null : charted[at];
    return ZCard(
      surface: ZSurface.orange,
      // The timeframe button stands closer to the corner than the rest.
      padding: const EdgeInsets.fromLTRB(
        ZSize.cardPadding,
        14,
        ZSize.cardPadding - _side,
        16,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _top(context, shown),
          // Never an empty chart (GR6).
          if (shown != null)
            _inset(
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 14),
                  _chart(charted, _gaps(charted), at!),
                  const SizedBox(height: 12),
                  _set(context, shown),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _inset(Widget child) => Padding(
    padding: const EdgeInsets.only(right: _side),
    child: child,
  );

  /// The number with the timeframe button to its right, and what it means
  /// below.
  Widget _top(BuildContext context, ExerciseSession? shown) {
    final value = shown == null
        ? notYetText
        : _measure.text(
            _measure.valueOf(shown),
            unit,
            isMax: _measure.isMax(shown),
          );
    final note = shown == null ? null : _note(shown);
    final line = shown == null ? null : _line(shown);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 4,
          children: [
            Expanded(child: _number(context, value, shown)),
            // As wide as the open choices, which never cover the number.
            if (shown != null)
              SizedBox(
                width: ZTimeframeButton.compactSide(context),
                child: Align(
                  alignment: Alignment.topRight,
                  heightFactor: 1,
                  child: ZTimeframeButton(
                    value: _shownFrame,
                    untrained: _measure.emptyFrames(report.sessions, today),
                    compact: true,
                    views: ExerciseMeasure.hasViews(report)
                        ? _views()
                        : const [],
                    onChanged: onFrame,
                  ),
                ),
              ),
          ],
        ),
        if (note != null) _inset(Text(note, style: ZText.small)),
        if (line != null) ...[
          const SizedBox(height: 6),
          _inset(Text(line, style: ZText.smallStrong)),
        ],
      ],
    );
  }

  /// Gets smaller where it has no room beside the choices.
  Widget _number(BuildContext context, String value, ExerciseSession? shown) {
    final isMax = shown != null && _measure.isMax(shown);
    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 2),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: AlignmentDirectional.centerStart,
        child: Text.rich(
          TextSpan(
            text: value,
            style: ZText.number.copyWith(
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
            children: [
              if (isMax)
                const TextSpan(text: ' $maxText', style: ZText.numberWord),
            ],
          ),
          textScaler: MediaQuery.textScalerOf(
            context,
          ).clamp(maxScaleFactor: 1.3),
          semanticsLabel: isMax ? '$value, ${_measure.label}' : null,
        ),
      ),
    );
  }

  /// The bold line: the day of a picked workout, after a long break the last
  /// one, else the gain.
  String? _line(ExerciseSession shown) {
    final day = shown.workout.startedAt;
    if (selected != null) return dateText(day, today);
    final days = [for (final s in report.sessions) s.workout.startedAt];
    final resting = breaksIn(
      days,
      today,
    ).any((rest) => rest.after == days.length - 1);
    if (resting) return 'Last on ${dateText(days.last, today)}';
    final gain = _measure.gain(report.sessions, _shownFrame, today, unit);
    final first = report.sessions.length == 1;
    return gain ?? (first ? dateText(day, today) : null);
  }

  /// The same order as on the volume page.
  List<ZTimeframeView> _views() => [
    ZTimeframeView(
      label: 'Reps',
      selected: _measure != ExerciseMeasure.added,
      onChosen: () => onByWeight?.call(false),
    ),
    ZTimeframeView(
      label: 'Weight',
      short: unit.name,
      selected: _measure == ExerciseMeasure.added,
      onChosen: () => onByWeight?.call(true),
    ),
  ];

  /// What the number means. Behind three dots the timeframe is out of sight, so
  /// it stands here.
  String? _note(ExerciseSession shown) {
    final note = _measure.note(shown, unit, body: report.withBody);
    if (note == null || !ExerciseMeasure.hasViews(report)) return note;
    final span = _shownFrame == Timeframe.all
        ? 'All time'
        : 'Last ${_shownFrame.label}';
    return '$span, ${note[0].toLowerCase()}${note.substring(1)}';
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
              line: _measure.lineOf(session),
              gapFrom: gaps[index],
            ),
        ],
        condense: _shownFrame == Timeframe.all,
        // A short timeframe has too few workouts to tell what is usual.
        breakDays: breakDays([
          for (final session in _measure.chartable(report.sessions))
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
        semanticLabel: switch (_measure) {
          ExerciseMeasure.weight => 'One-rep max and heaviest set',
          ExerciseMeasure.added => 'Max on top of the body and added weight',
          ExerciseMeasure.bodyReps => 'Max reps without weight and reps done',
          ExerciseMeasure.reps || ExerciseMeasure.time => _measure.label,
        },
        describe: (index) {
          final session = charted[index];
          final day = dayText(session.workout.startedAt, today);
          final value = _measure.text(
            _measure.valueOf(session),
            unit,
            isMax: _measure.isMax(session),
          );
          if (_measure.setLabel != 'Heaviest set') return '$day, $value';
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
