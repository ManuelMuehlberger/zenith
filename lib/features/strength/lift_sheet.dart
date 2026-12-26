import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../domain/history.dart';
import '../../domain/insights.dart';
import '../../domain/profile.dart';
import '../../domain/wording.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/surfaces.dart';
import '../../ui/text_scale.dart';
import 'strength_texts.dart';

/// The exercises in the order in which they were first trained, which stays
/// the same whatever the gains are. [history] is newest first.
List<ExerciseStrength> inTrainingOrder(
  List<ExerciseStrength> exercises,
  List<PastWorkout> history,
) {
  final order = <String>{
    for (final workout in history.reversed)
      for (final done in workout.exercises) done.exercise.id,
  }.toList();
  return [...exercises]..sort(
    (a, b) =>
        order.indexOf(a.exercise.id).compareTo(order.indexOf(b.exercise.id)),
  );
}

/// "All lifts": every exercise with weight, to switch to another one. Returns
/// its id, or null when closed.
Future<String?> chooseLift(
  BuildContext context, {
  required List<ExerciseStrength> exercises,
  required WeightUnit unit,
}) => showZSheet<String>(
  context,
  title: 'All lifts',
  builder: (context) => _Lifts(exercises: exercises, unit: unit),
);

/// The rows below a line that stays, in a list that scrolls by itself so that
/// the sheet does not cover the whole page.
class _Lifts extends StatelessWidget {
  const _Lifts({required this.exercises, required this.unit});
  final List<ExerciseStrength> exercises;
  final WeightUnit unit;

  static const double _listHeight = 560;

  /// What the sheet needs above and below the list.
  static const double _frame = 125;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Container(height: 1, color: context.z.line),
      ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: math.min(
            _listHeight,
            MediaQuery.sizeOf(context).height * 0.9 - _frame,
          ),
        ),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (index, strength) in exercises.indexed)
                _Lift(
                  strength: strength,
                  unit: unit,
                  last: index == exercises.length - 1,
                ),
            ],
          ),
        ),
      ),
    ],
  );
}

class _Lift extends StatelessWidget {
  const _Lift({required this.strength, required this.unit, required this.last});
  final ExerciseStrength strength;
  final WeightUnit unit;
  final bool last;

  /// Wide enough for three digits, so that the gains stand in one column.
  static const double _weightWidth = 108;

  @override
  Widget build(BuildContext context) {
    // Since the first workout, whatever the timeframe is.
    final gain = strength.points.length > 1
        ? estimateChangeText(strength.firstKg, strength.toKg, unit)
        : '';
    final weight = wholeWeightText(strength.toKg, unit);
    // With large text the numbers move below the name (TY7).
    final stacked = hasLargeText(context);
    return ZRow(
      title: strength.exercise.name,
      value: stacked
          ? [
              gain,
              '$maxText $weight',
            ].where((text) => text.isNotEmpty).join(', ')
          : null,
      trailing: stacked
          ? null
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  gain,
                  style: ZText.small.copyWith(color: context.z.inkSoft),
                ),
                ConstrainedBox(
                  constraints: const BoxConstraints(minWidth: _weightWidth),
                  child: Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: '$maxText  ',
                          style: ZText.small.copyWith(color: context.z.inkSoft),
                        ),
                        TextSpan(text: weight, style: ZText.label),
                      ],
                    ),
                    textAlign: TextAlign.right,
                  ),
                ),
              ],
            ),
      divider: !last,
      onTap: () => Navigator.of(context).pop(strength.exercise.id),
    );
  }
}
