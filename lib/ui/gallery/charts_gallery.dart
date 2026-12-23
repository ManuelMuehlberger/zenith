import 'package:material_ui/material_ui.dart';

import '../../domain/insights.dart';
import '../../theme/zenith_tokens.dart';
import '../charts.dart';

/// Every state of the components in charts.dart.
class ChartsGallery extends StatefulWidget {
  const ChartsGallery({super.key});

  @override
  State<ChartsGallery> createState() => _ChartsGalleryState();
}

class _ChartsGalleryState extends State<ChartsGallery> {
  int? _selected;

  static final _today = DateTime(2026, 12, 22);

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 10,
    children: [
      ZBars(
        values: const [8, 12, 0, 20, 16, 24],
        selected: _selected,
        highlighted: const {5},
        usual: const UsualRange(12, 18),
        onSelected: (index) => setState(() => _selected = index),
        describe: (index) => 'Week ${index + 1}',
      ),
      ZLine(
        points: [
          StrengthPoint(date: DateTime(2026, 11), percent: 0),
          StrengthPoint(date: _today, percent: 8),
        ],
        highlightFrom: DateTime(2026, 12),
        semanticLabel: 'Strength, up 8 percent',
      ),
      const UsualGauge(value: 12, max: 20, usual: UsualRange(8, 14)),
      ZCalendar(
        from: DateTime(2026, 12),
        to: _today,
        today: _today,
        days: [
          ZCalendarDay(
            date: DateTime(2026, 12, 16),
            cover: ColoredBox(
              color: context.z.accent,
              child: const SizedBox.square(dimension: 40),
            ),
            label: 'Push day, Wed 16 Dec',
          ),
        ],
        onTap: (_) {},
      ),
      Container(
        color: context.z.training,
        padding: const EdgeInsets.all(12),
        child: DotMonths(
          today: _today,
          workoutDays: {DateTime(2026, 11, 3), DateTime(2026, 12, 16)},
        ),
      ),
      const GoalDiscs(done: 2, goal: 3),
      const GoalDiscs(done: 4, goal: 3, landing: 3),
      const Wrap(
        spacing: 10,
        runSpacing: 10,
        children: [
          Medal(value: '70', unit: 'kg', kind: MedalKind.record, size: 104),
          Medal(value: '3', unit: 'weeks', kind: MedalKind.weeks, size: 104),
          Medal(
            value: '50',
            unit: 'workouts',
            kind: MedalKind.workouts,
            size: 104,
          ),
          Medal(
            value: '100',
            unit: 'workouts',
            kind: MedalKind.workouts,
            size: 104,
            progress: 0.5,
          ),
        ],
      ),
    ],
  );
}
