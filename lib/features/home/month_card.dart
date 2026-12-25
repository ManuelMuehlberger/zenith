import 'package:material_ui/material_ui.dart';

import '../../domain/history.dart';
import '../../domain/wording.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/surfaces.dart';
import 'calendar_days.dart';
import 'home_data.dart';

/// This month, while there is nothing older to show.
class MonthCard extends StatelessWidget {
  const MonthCard({
    required this.today,
    required this.history,
    required this.onWorkout,
    required this.onHistory,
    this.goldDay,
    super.key,
  });
  final DateTime today;
  final List<PastWorkout> history;
  final ValueChanged<String> onWorkout;
  final VoidCallback onHistory;
  final GoldDay? goldDay;

  @override
  Widget build(BuildContext context) {
    final count = workoutsInMonth(history, today);
    return ZCard(
      surface: ZSurface.night,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              spacing: 8,
              children: [
                Semantics(
                  header: true,
                  child: Text(monthName(today), style: ZText.label),
                ),
                Text(
                  count == 0 ? 'No workouts yet' : countText(count, 'workout'),
                  style: ZText.small.copyWith(color: context.z.onNightSoft),
                ),
              ],
            ),
          ),
          MonthDays(
            compact: true,
            month: today,
            today: today,
            history: history,
            goldDay: goldDay,
            onWorkout: onWorkout,
            onHistory: onHistory,
          ),
        ],
      ),
    );
  }
}
