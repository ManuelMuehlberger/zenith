import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../domain/lifted_report.dart';
import '../../domain/profile.dart';
import '../../domain/wording.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/surfaces.dart';

/// The exercises behind the blocks and their names, the most weight first.
class LiftedList extends StatelessWidget {
  const LiftedList({required this.exercises, required this.unit, super.key});
  final List<LiftedExercise> exercises;
  final WeightUnit unit;

  @override
  Widget build(BuildContext context) => ZCard(
    padding: const EdgeInsets.fromLTRB(
      ZSize.cardPadding,
      0,
      ZSize.cardPadding,
      4,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          constraints: const BoxConstraints(minHeight: ZSize.row - 1),
          alignment: Alignment.centerLeft,
          child: Semantics(
            header: true,
            child: const Text('Exercises', style: ZText.label),
          ),
        ),
        Container(height: 1, color: context.z.line),
        for (final (index, one) in exercises.indexed)
          ZRow(
            title: one.exercise.name,
            value: '${numberText(weightIn(one.kg, unit).round())} ${unit.name}',
            divider: index < exercises.length - 1,
            onTap: () =>
                unawaited(Routes.exerciseInfo(context, one.exercise.id)),
          ),
      ],
    ),
  );
}
