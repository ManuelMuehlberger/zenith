import 'package:material_ui/material_ui.dart';

import '../../domain/cover_spec.dart';
import '../../domain/history.dart';
import '../../domain/profile.dart';
import '../../domain/wording.dart';
import '../../theme/palettes.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/cover.dart';
import '../../ui/surfaces.dart';
import 'history_texts.dart';

/// The columns of the design: 1, 0.8 and 1.1 of the width.
const _columns = [10, 8, 11];

/// Name, date, cover and counters in the colour of the cover.
class PastHeaderCard extends StatelessWidget {
  const PastHeaderCard(
    this.workout, {
    required this.today,
    required this.unit,
    super.key,
  });
  final PastWorkout workout;
  final DateTime today;
  final WeightUnit unit;

  @override
  Widget build(BuildContext context) {
    final look = CoverPalette.looks[workout.color.index];
    // With large text the cover moves above the name.
    final stacked = MediaQuery.textScalerOf(context).scale(100) >= 130;
    final title = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 8,
      children: [
        Semantics(
          header: true,
          child: Text(
            workout.name,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: ZText.title.copyWith(color: look.ink),
            textScaler: MediaQuery.textScalerOf(
              context,
            ).clamp(maxScaleFactor: 1.3),
          ),
        ),
        Text(
          '${longDayText(workout.startedAt, today)}\n'
          '${timeOfDayText(workout.startedAt)}',
          style: ZText.small.copyWith(color: look.sub),
        ),
      ],
    );
    final cover = WorkoutCover(workout.cover, size: ZSize.coverOnPlan);
    return ZCard(
      surface: surfaceOf(workout.color),
      padding: const EdgeInsets.fromLTRB(20, 18, 18, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 16,
        children: [
          if (stacked)
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 16,
              children: [cover, title],
            )
          else
            Row(
              spacing: 16,
              children: [
                Expanded(child: title),
                cover,
              ],
            ),
          _stats(context, look, stacked: stacked),
        ],
      ),
    );
  }

  Widget _stats(BuildContext context, CoverLook look, {required bool stacked}) {
    final sets = workout.setCount;
    final stats = [
      _Stat(
        '${workout.minutes}',
        workout.minutes == 1 ? 'minute' : 'minutes',
        look,
      ),
      _Stat('$sets', sets == 1 ? 'set' : 'sets', look),
      // Cardio alone lifts nothing.
      if (workout.totalKg > 0)
        _Stat(
          numberText(weightIn(workout.totalKg, unit).round()),
          '${unit.name} lifted',
          look,
        ),
    ];
    return Container(
      padding: const EdgeInsets.only(top: 14),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: look.line)),
      ),
      child: stacked
          ? Wrap(spacing: 24, runSpacing: 12, children: stats)
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final (index, stat) in stats.indexed)
                  Expanded(flex: _columns[index], child: stat),
              ],
            ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.value, this.word, this.look);
  final String value;
  final String word;
  final CoverLook look;

  /// Numbers and units shrink before they wrap or are cut (TY4).
  Widget _whole(Widget child) => FittedBox(
    fit: BoxFit.scaleDown,
    alignment: Alignment.centerLeft,
    child: child,
  );

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _whole(
          Text(
            value,
            style: ZText.title.copyWith(color: look.ink),
            textScaler: MediaQuery.textScalerOf(
              context,
            ).clamp(maxScaleFactor: 1.3),
          ),
        ),
        _whole(
          Text(
            word,
            style: ZText.small.copyWith(color: look.ink),
            // The design sets the small word on a line of body height.
            strutStyle: StrutStyle.fromTextStyle(
              ZText.body,
              forceStrutHeight: true,
            ),
          ),
        ),
      ],
    ),
  );
}
