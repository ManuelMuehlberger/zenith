import 'package:material_ui/material_ui.dart';

import '../../domain/profile.dart';
import '../../domain/strength_rings.dart';
import '../../domain/wording.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/lift_row.dart';
import '../../ui/surfaces.dart';
import 'strength_texts.dart';

/// The exercises of the last 7 days, each with its estimate against the last 8
/// weeks. A tap opens it.
class RingsList extends StatelessWidget {
  const RingsList({
    required this.exercises,
    required this.unit,
    required this.onTap,
    super.key,
  });

  /// Largest gain first and not empty.
  final List<RingExercise> exercises;
  final WeightUnit unit;
  final ValueChanged<String> onTap;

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
        for (final (index, e) in exercises.indexed) _row(e, index > 0),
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

  /// Two estimates that are written the same are no change.
  Widget _row(RingExercise e, bool line) {
    final from = e.fromKg;
    final same =
        from != null &&
        shownEstimate(from, unit) == shownEstimate(e.toKg, unit);
    return LiftRow(
      name: e.exercise.name,
      detail: from == null ? '' : spanText(from, e.toKg, unit),
      value: from == null
          ? wholeWeightText(e.toKg, unit)
          : percentText(same ? 0 : e.gainPercent),
      arrow: false,
      line: line,
      onTap: () => onTap(e.exercise.id),
    );
  }
}
