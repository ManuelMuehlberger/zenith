import 'package:material_ui/material_ui.dart';

import '../../domain/cover.dart';
import '../../theme/zenith_tokens.dart';
import '../cover.dart';

/// Every state of the components in cover.dart.
class CoverGallery extends StatelessWidget {
  const CoverGallery({super.key});

  static const _exercises = [
    CoverExercise(family: CoverFamily.chest, sets: 4, firstReps: 8),
    CoverExercise(family: CoverFamily.shoulders, sets: 3, firstReps: 8),
    CoverExercise(family: CoverFamily.arms, sets: 3, firstReps: 12),
  ];

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 10,
    runSpacing: 10,
    children: [
      for (final style in CoverStyle.values)
        for (final color in CoverColor.values)
          WorkoutCover(
            CoverSpec(style: style, color: color, exercises: _exercises),
            size: ZSize.coverOnHome,
            ring: true,
          ),
      const WorkoutCover(
        CoverSpec(style: CoverStyle.mosaic, color: CoverColor.orange),
        size: ZSize.coverOnPlan,
      ),
      const WorkoutCover(
        CoverSpec(
          style: CoverStyle.mosaic,
          color: CoverColor.night,
          exercises: _exercises,
        ),
        size: ZSize.coverOnPlan,
        visibleSets: 3,
      ),
    ],
  );
}
