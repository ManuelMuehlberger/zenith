import 'package:material_ui/material_ui.dart';

import '../../domain/insights.dart';
import '../../domain/wording.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/icons.dart';
import '../../ui/press.dart';
import '../../ui/surfaces.dart';
import '../../ui/text_scale.dart';

/// The columns of the design: 1, 0.9 and 1.3 of the width.
const _columns = [10, 9, 13];

/// The three numbers on top of the history. It opens the workout time.
class OverviewCard extends StatelessWidget {
  const OverviewCard(this.report, {required this.onTap, super.key});
  final WorkoutTimeReport report;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final figures = [
      (
        numberText(report.totalWorkouts),
        report.totalWorkouts == 1 ? 'workout' : 'workouts',
      ),
      (numberText(report.perWeek), 'a week'),
      ('${report.averageMinutes}', 'min average'),
    ];
    // Large text does not fit side by side.
    final wraps = hasLargeText(context);
    final columns = [for (final (value, word) in figures) _Figure(value, word)];
    return ZTap(
      label: [
        for (final (value, word) in figures) '$value $word',
        'Workout time',
      ].join(', '),
      corner: ZSize.cardCorner,
      onTap: onTap,
      child: ZCard(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            if (wraps)
              Padding(
                padding: const EdgeInsets.only(right: 24),
                child: Wrap(spacing: 24, runSpacing: 8, children: columns),
              )
            else
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final (index, column) in columns.indexed)
                    Expanded(flex: _columns[index], child: column),
                ],
              ),
            // Over the free end of the last column.
            Positioned(
              top: 0,
              right: -4,
              child: ZGlyph(ZIcon.next, size: 18, color: context.z.inkSoft),
            ),
          ],
        ),
      ),
    );
  }
}

class _Figure extends StatelessWidget {
  const _Figure(this.value, this.word);
  final String value;
  final String word;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        value,
        style: ZText.title.copyWith(
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
        textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3),
      ),
      Text(word, style: ZText.small),
    ],
  );
}
