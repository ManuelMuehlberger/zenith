import 'package:material_ui/material_ui.dart';

import '../../domain/wording.dart';
import '../../ui/surfaces.dart';
import 'history_data.dart';
import 'month_title.dart';
import 'workout_row.dart';

/// The workouts of a month as rows.
class ListMonthCard extends StatelessWidget {
  const ListMonthCard(
    this.month, {
    required this.today,
    required this.onWorkout,
    super.key,
  });
  final HistoryMonth month;
  final DateTime today;
  final ValueChanged<String> onWorkout;

  @override
  Widget build(BuildContext context) => ZCard(
    padding: const EdgeInsets.fromLTRB(18, 14, 18, 4),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MonthTitle(month, today: today),
        const SizedBox(height: 9),
        for (final workout in month.workouts)
          WorkoutRow(
            workout,
            subtitle: dayText(workout.startedAt, today),
            onTap: () => onWorkout(workout.id),
          ),
      ],
    ),
  );
}
