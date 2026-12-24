import 'package:material_ui/material_ui.dart';

import '../../domain/insights.dart';
import '../../domain/profile.dart';
import '../../domain/wording.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/charts.dart';
import '../../ui/surfaces.dart';
import 'exercise_measure.dart';
import 'strength_texts.dart';

/// The number of an exercise, one bar for each workout and the set behind it.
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

  /// The bar picked by dragging, see [ExerciseMeasure.bars].
  final int? selected;
  final ValueChanged<int?> onSelected;

  /// The bars reach a little further out than the text.
  static const double _chartSide = 17;
  static const double _textInset = ZSize.cardPadding - _chartSide;

  ExerciseMeasure get _measure => ExerciseMeasure.of(report);

  Widget _inset(Widget child) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: _textInset),
    child: child,
  );

  @override
  Widget build(BuildContext context) {
    final sessions = report.sessions;
    final bars = _measure.bars(sessions);
    final shown = sessions.isEmpty
        ? null
        : selected != null
        ? bars[selected!]
        : sessions[_measure.current(sessions)];
    return ZCard(
      surface: ZSurface.orange,
      padding: const EdgeInsets.fromLTRB(_chartSide, 20, _chartSide, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _inset(_top(context, shown)),
          // Never an empty chart (GR6).
          if (shown != null) ...[
            const SizedBox(height: 18),
            _bars(bars),
            const SizedBox(height: 8),
            _inset(_dates(bars)),
            const SizedBox(height: 12),
            _inset(_set(context, shown)),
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
          Text(_measure.label, style: ZText.small),
        ],
      ),
      if (report.sessions.isNotEmpty) ?_gain(),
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
          frame == Timeframe.all
              ? 'since ${monthTitle(dates.first, today)}'
              : 'in ${frame.label}',
          style: ZText.small,
        ),
      ],
    );
  }

  Widget _bars(List<ExerciseSession> sessions) {
    return ZBars(
      values: [for (final session in sessions) _measure.valueOf(session)],
      selected: selected,
      highlighted: {
        for (final (index, session) in sessions.indexed)
          if (session.inFrame) index,
      },
      height: 150,
      onOrange: true,
      onSelected: onSelected,
      describe: (index) {
        final session = sessions[index];
        final day = dayText(session.workout.startedAt, today);
        return '$day, ${_measure.text(_measure.valueOf(session), unit)}';
      },
    );
  }

  Widget _dates(List<ExerciseSession> bars) {
    final days = {
      // A first bar can stand for a group of workouts.
      dateText(report.sessions.first.workout.startedAt, today),
      dateText(bars.last.workout.startedAt, today),
    };
    return ExcludeSemantics(
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        spacing: 12,
        children: [for (final day in days) Text(day, style: ZText.tiny)],
      ),
    );
  }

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
      children: [
        Text(dayText(shown.workout.startedAt, today), style: ZText.body),
        Text(setText(shown.best, unit), style: ZText.label),
      ],
    ),
  );
}
