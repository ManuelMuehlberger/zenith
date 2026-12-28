import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../domain/breaks.dart';
import '../../domain/insights.dart';
import '../../domain/profile.dart';
import '../../domain/wording.dart';
import '../../theme/palettes.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/charts/scrub.dart';
import '../../ui/icons.dart';
import '../../ui/press.dart';
import '../../ui/surfaces.dart';
import '../../ui/text_scale.dart';
import 'progress_axis.dart';
import 'progress_line.dart';

/// The exercises of the chosen time, each with its best set, the change and its
/// line over all times. The last row opens that workout.
class ProgressRows extends StatelessWidget {
  const ProgressRows({
    required this.progress,
    required this.axis,
    required this.chosen,
    required this.unit,
    required this.today,
    required this.onChosen,
    super.key,
  });
  final WorkoutProgress progress;
  final ProgressAxis axis;
  final int chosen;
  final WeightUnit unit;
  final DateTime today;
  final ValueChanged<int> onChosen;

  @override
  Widget build(BuildContext context) {
    final rows = progress.rowsAt(chosen);
    return ZCard(
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (index, row) in rows.indexed)
            _Row(
              row,
              key: ValueKey(row.exercise.id),
              divider: index > 0,
              axis: axis,
              gaps: _gaps(row),
              chosen: chosen,
              unit: unit,
              describe: (time) => _describe(row, time),
              onChosen: onChosen,
            ),
          _open(context, divider: rows.isNotEmpty),
        ],
      ),
    );
  }

  // An exercise can be absent while the workout continues. Keep its dots
  // on the workout axis, and leave a break of the whole workout to it.
  List<(int, int)> _gaps(ExerciseProgress row) {
    final done = [
      for (final (i, entry) in row.entries.indexed)
        if (entry?.value != null) i,
    ];
    final dates = [for (final i in done) progress.times[i].startedAt];
    final gaps = <(int, int)>[];
    for (final gap in breaksIn(dates, today)) {
      if (gap.after + 1 == done.length) continue;
      final left = done[gap.after];
      final right = done[gap.after + 1];
      if (right <= axis.first || left >= axis.end - 1) continue;
      if (right == left + 1 && axis.folds.contains(left)) continue;
      gaps.add((left, right));
    }
    return gaps;
  }

  String _describe(ExerciseProgress row, int time) {
    final day = dayText(progress.times[time].startedAt, today);
    final entry = row.entries[time];
    if (entry == null) return '$day, not done';
    return '$day, ${progressText(row, entry, unit)}, '
        '${changeText(entry.change, unit)}';
  }

  Widget _open(BuildContext context, {required bool divider}) => DecoratedBox(
    decoration: BoxDecoration(
      border: divider ? Border(top: BorderSide(color: context.z.line)) : null,
    ),
    child: ZTap(
      label: 'Open this workout',
      corner: ZSize.iconCorner,
      onTap: () =>
          unawaited(Routes.pastWorkout(context, progress.times[chosen].id)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: ZSize.row),
        child: Row(
          children: [
            const Expanded(child: Text('Open this workout', style: ZText.name)),
            ZGlyph(ZIcon.next, size: 18, color: context.z.inkSoft),
          ],
        ),
      ),
    ),
  );
}

class _Row extends StatelessWidget {
  const _Row(
    this.row, {
    required this.divider,
    required this.gaps,
    required this.axis,
    required this.chosen,
    required this.unit,
    required this.describe,
    required this.onChosen,
    super.key,
  });
  final ExerciseProgress row;
  final bool divider;
  final List<(int, int)> gaps;
  final ProgressAxis axis;
  final int chosen;
  final WeightUnit unit;
  final String Function(int time) describe;
  final ValueChanged<int> onChosen;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.only(top: 4, bottom: 12),
    decoration: BoxDecoration(
      border: divider ? Border(top: BorderSide(color: context.z.line)) : null,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [_head(context), _chart(context)],
    ),
  );

  Widget _head(BuildContext context) {
    final entry = row.entries[chosen]!;
    final value = progressText(row, entry, unit);
    final change = changeText(entry.change, unit);
    // With large text the value moves below the name (TY7).
    final stacked = hasLargeText(context);
    final name = Text(
      row.exercise.name,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: ZText.name,
    );
    final amount = Text(
      value,
      style: ZText.label.copyWith(
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );
    final pill = ZChangePill(
      change,
      better: change.startsWith('+'),
      // A real minus.
      outlined: change.startsWith('−'),
      compact: true,
    );
    return ZTap(
      label: 'Progress of ${row.exercise.name}',
      value: '$value, $change',
      corner: ZSize.iconCorner,
      onTap: () => unawaited(Routes.exerciseInfo(context, row.exercise.id)),
      child: Container(
        constraints: const BoxConstraints(minHeight: ZSize.touch),
        // A name of two lines keeps off the divider.
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: stacked
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 4,
                children: [
                  name,
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [amount, pill],
                  ),
                  const SizedBox(height: 4),
                ],
              )
            : Row(
                spacing: 8,
                children: [
                  Expanded(child: name),
                  amount,
                  pill,
                ],
              ),
      ),
    );
  }

  Widget _chart(BuildContext context) {
    final z = context.z;
    return ChartScrub(
      count: row.entries.length,
      selected: chosen,
      onSelected: (index) {
        if (index != null) onChosen(index);
      },
      describe: describe,
      label: row.exercise.name,
      focusColor: z.ink,
      indexAt: axis.indexAt,
      child: RepaintBoundary(
        child: CustomPaint(
          size: const Size(double.infinity, ProgressLinePainter.height),
          painter: ProgressLinePainter(
            gaps: gaps,
            values: [for (final entry in row.entries) entry?.value],
            weaker: [for (final entry in row.entries) entry?.weaker ?? false],
            axis: axis,
            chosen: chosen,
            line: context.art.chart.bar,
            ground: z.card,
            accent: z.accent,
            marker: ChartPalette.chosenTime,
          ),
        ),
      ),
    );
  }
}
