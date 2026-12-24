import 'package:material_ui/material_ui.dart';

import '../../domain/cover.dart';
import '../../theme/zenith_tokens.dart';
import '../controls.dart';
import '../cover.dart';

const _exercises = [
  CoverExercise(family: CoverFamily.chest, sets: 4, firstReps: 8),
  CoverExercise(family: CoverFamily.shoulders, sets: 3, firstReps: 8),
  CoverExercise(family: CoverFamily.arms, sets: 3, firstReps: 12),
];

/// Every state of the components in cover.dart.
class CoverGallery extends StatelessWidget {
  const CoverGallery({super.key});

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
      for (final size in [ZSize.coverInRow, ZSize.coverOnPlan])
        WorkoutCover(
          const CoverSpec(style: CoverStyle.mosaic, color: CoverColor.peach),
          size: size,
        ),
      for (final style in CoverStyle.values)
        WorkoutCover(
          CoverSpec(
            style: style,
            color: CoverColor.night,
            exercises: _exercises,
          ),
          size: ZSize.coverOnPlan,
          visibleSets: 5,
        ),
      for (final style in CoverStyle.values) _Replay(style),
    ],
  );
}

/// The finish animation in a box, with a button that plays it again.
class _Replay extends StatefulWidget {
  const _Replay(this.style);
  final CoverStyle style;

  @override
  State<_Replay> createState() => _ReplayState();
}

class _ReplayState extends State<_Replay> {
  var _run = 0;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      SizedBox(
        width: 300,
        height: 360,
        child: ClipRect(
          child: CoverBuildAnimation(
            key: ValueKey(_run),
            spec: CoverSpec(
              style: widget.style,
              color: CoverColor.orange,
              exercises: _exercises,
            ),
            target: const Rect.fromLTWH(168, 16, 116, 116),
            card: const Rect.fromLTWH(0, 0, 300, 148),
            onDone: () {},
          ),
        ),
      ),
      ZButton(
        'Play ${widget.style.name} again',
        kind: ZButtonKind.quiet,
        onPressed: () => setState(() => _run++),
      ),
    ],
  );
}
