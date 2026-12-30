import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../domain/insights.dart';
import '../../domain/profile.dart';
import '../../domain/wording.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/controls.dart';
import '../../ui/surfaces.dart';
import '../../ui/text_scale.dart';
import 'volume_texts.dart';

/// The exercises behind the numbers, all of them or those of one muscle.
class VolumeExercises extends StatelessWidget {
  const VolumeExercises({
    required this.report,
    required this.frame,
    required this.oneWeek,
    required this.weightUnit,
    required this.onShowAll,
    super.key,
  });
  final VolumeReport report;
  final Timeframe frame;
  final bool oneWeek;
  final WeightUnit weightUnit;
  final VoidCallback onShowAll;

  /// The values of all rows line up.
  static const double _weightWidth = 88;

  /// "Show all" reaches this far into the padding of the card.
  static const double _inset = 8;

  bool get _all => frame == Timeframe.all;

  bool get _average => _all || (!oneWeek && frame.blocks > 1);

  @override
  Widget build(BuildContext context) {
    final exercises = report.exercises;
    return ZCard(
      padding: const EdgeInsets.fromLTRB(
        ZSize.cardPadding,
        0,
        ZSize.cardPadding - _inset,
        4,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _head(context),
          Padding(
            padding: const EdgeInsets.only(right: _inset),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Below the head, as wide as the lines between the rows.
                Container(height: 1, color: context.z.line),
                for (final (index, exercise) in exercises.indexed)
                  _row(context, exercise, last: index == exercises.length - 1),
                if (exercises.isEmpty) _none(context),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _head(BuildContext context) => Container(
    constraints: const BoxConstraints(minHeight: ZSize.row - 1),
    child: Row(
      spacing: 8,
      children: [
        Expanded(
          child: Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            children: [
              Semantics(
                header: true,
                child: Text(
                  report.part?.label ?? report.muscle?.label ?? 'Exercises',
                  style: ZText.label,
                ),
              ),
              if (_average)
                Text(
                  'a week',
                  style: ZText.small.copyWith(color: context.z.inkSoft),
                ),
            ],
          ),
        ),
        if (report.muscle != null)
          ZSmallButton('Show all', onPressed: onShowAll),
      ],
    ),
  );

  Widget _row(BuildContext context, ExerciseVolume done, {required bool last}) {
    final reps = repsCountText(done.reps);
    // Without weight there is none to name (UN4).
    final weight = done.kg > 0
        ? VolumeTexts(
            unit: VolumeUnit.kg,
            weightUnit: weightUnit,
          ).amount(done.kg)
        : null;
    // With large text the numbers move below the name (TY7).
    final stacked = hasLargeText(context);
    return ZRow(
      title: done.exercise.name,
      subtitle: done.helps ? helpsText : null,
      // A line breaks between the two, never before a unit.
      value: stacked
          ? [reps, ?weight].map((n) => n.replaceAll(' ', '\u00a0')).join(', ')
          : null,
      trailing: stacked ? null : _numbers(context, reps, weight),
      divider: !last,
      onTap: () => unawaited(Routes.exerciseInfo(context, done.exercise.id)),
    );
  }

  Widget _numbers(BuildContext context, String reps, String? weight) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(reps, style: ZText.small.copyWith(color: context.z.inkSoft)),
      SizedBox(
        width: _weightWidth,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerRight,
          child: Text(
            weight ?? '',
            style: ZText.label.copyWith(
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ),
    ],
  );

  Widget _none(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(minHeight: ZSize.row),
    child: Align(
      alignment: Alignment.centerLeft,
      heightFactor: 1,
      child: Text(
        _all
            ? (oneWeek ? 'Not trained in this time' : 'Not trained yet')
            : 'Not trained in these '
                  '${oneWeek ? Timeframe.days7.label : frame.label}',
        style: ZText.body.copyWith(color: context.z.inkSoft),
      ),
    ),
  );
}
