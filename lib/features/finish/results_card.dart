import 'package:material_ui/material_ui.dart';

import '../../domain/insights.dart';
import '../../domain/wording.dart';
import '../../ui/icons.dart';
import '../../ui/surfaces.dart';
import '../../ui/text_scale.dart';
import 'finish_data.dart';

/// Every exercise with what was lifted and how that changed.
class ResultsCard extends StatelessWidget {
  const ResultsCard({required this.data, super.key});
  final FinishData data;

  @override
  Widget build(BuildContext context) {
    final changes = data.summary.changes;
    return ZCard(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ZSectionTitle('Exercises', note: data.since, line: true),
          for (final (index, change) in changes.indexed)
            _row(context, change, last: index == changes.length - 1),
        ],
      ),
    );
  }

  Widget _row(
    BuildContext context,
    ExerciseChange change, {
    required bool last,
  }) {
    final exercise = change.exercise.exercise;
    // The first workout has nothing to compare with.
    // Nor do only warm-ups and wind-downs.
    final text = data.isFirst || !change.isCompared
        ? null
        : changeText(change, data.unit);
    // With large text the change moves below the name (TY7).
    final below = hasLargeText(context);
    return MergeSemantics(
      child: ZRow(
        title: exercise.name,
        subtitle: setsText(
          change.sets,
          data.unit,
          equipment: exercise.equipment,
        ),
        leading: ExcludeSemantics(child: EquipmentIcon(exercise.equipment)),
        value: below ? text : null,
        trailing: below || text == null
            ? null
            : ZChangePill(text, better: text.startsWith('+')),
        divider: !last,
      ),
    );
  }
}
