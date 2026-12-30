import 'package:material_ui/material_ui.dart';

import '../../domain/calendar.dart';
import '../../domain/insights.dart';
import '../../domain/profile.dart';
import '../../domain/wording.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/lift_row.dart';
import '../../ui/surfaces.dart';
import 'strength_texts.dart';

/// Every exercise with its estimate from the start of the timeframe to today
/// and how much it changed. A tap shows its wave.
class StrengthList extends StatelessWidget {
  const StrengthList({
    required this.exercises,
    required this.unit,
    required this.frame,
    required this.today,
    required this.picked,
    required this.onTap,
    super.key,
  });

  /// Largest gain first and not empty.
  final List<ExerciseStrength> exercises;
  final WeightUnit unit;
  final Timeframe frame;
  final DateTime today;
  final String? picked;
  final ValueChanged<String> onTap;

  /// The day of an exercise that was not done in the timeframe, null for one
  /// that was or that has no change to stand in for.
  DateTime? _idle(ExerciseStrength e) {
    final last = e.points.last.date;
    return e.gainPercent != null && daysBetween(last, today) >= daysBack(frame)
        ? last
        : null;
  }

  @override
  Widget build(BuildContext context) => ZCard(
    padding: const EdgeInsets.fromLTRB(
      ZSize.cardPadding,
      4,
      ZSize.cardPadding,
      14,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (index, e) in exercises.indexed)
          LiftRow(
            name: e.exercise.name,
            detail: spanText(e.fromKg, e.toKg, unit),
            value: e.gainPercent == null
                ? startText
                : switch (_idle(e)) {
                    final day? => dateText(day, today),
                    null => estimateChangeText(e.fromKg, e.toKg, unit),
                  },
            spoken: switch (_idle(e)) {
              final day? => 'last on ${monthDayText(day, today)}',
              null => null,
            },
            arrow: false,
            highlighted: e.exercise.id == picked,
            // No line at the peach of the chosen row.
            line:
                index > 0 &&
                e.exercise.id != picked &&
                exercises[index - 1].exercise.id != picked,
            onTap: () => onTap(e.exercise.id),
          ),
        const SizedBox(height: 12),
        Text(
          exercises.any((e) => e.withBody)
              ? '$strengthMeasureText. $withBodyWeightText'
              : strengthMeasureText,
          style: ZText.tiny.copyWith(color: context.z.inkSoft),
        ),
      ],
    ),
  );
}
