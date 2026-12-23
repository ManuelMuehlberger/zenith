import 'package:material_ui/material_ui.dart';

import '../domain/exercise.dart';
import '../theme/zenith_tokens.dart';

// Shells from F2 with the final sizes and labels. C7 draws the icons.

/// The icons of docs/design/data/icons.json. No other icon set is used.
enum ZIcon {
  back,
  next,
  down,
  add,
  less,
  close,
  check,
  minimise,
  moreHorizontal,
  moreVertical,
  home,
  workouts,
  insights,
  search,
  info,
  edit,
  delete,
  folder,
  swap,
  drag,
  duplicate,
  cover,
  picture,
  turn,
  expand,
}

/// Draws an icon in the current text colour.
class ZGlyph extends StatelessWidget {
  const ZGlyph(this.icon, {this.size = 24, this.color, super.key});
  final ZIcon icon;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final ink = color ?? DefaultTextStyle.of(context).style.color;
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: size,
        child: Center(
          child: Container(
            width: size / 2,
            height: size / 2,
            decoration: BoxDecoration(color: ink, shape: BoxShape.circle),
          ),
        ),
      ),
    );
  }
}

/// Icon in a filled square, corner 12.
class EquipmentIcon extends StatelessWidget {
  const EquipmentIcon(this.equipment, {this.size = 48, super.key});
  final Equipment equipment;
  final double size;

  static const _labels = {
    Equipment.barbell: 'Barbell',
    Equipment.dumbbell: 'Dumbbell',
    Equipment.machine: 'Machine',
    Equipment.cable: 'Cable',
    Equipment.bodyweight: 'Bodyweight',
  };

  @override
  Widget build(BuildContext context) => Semantics(
    label: _labels[equipment],
    child: Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: context.z.page,
        borderRadius: BorderRadius.circular(ZSize.iconCorner),
      ),
      alignment: Alignment.center,
      child: ZGlyph(ZIcon.workouts, color: context.z.ink),
    ),
  );
}

/// 1 (Bad) to 5 (Great).
class MoodFace extends StatelessWidget {
  const MoodFace(this.mood, {this.size = 38, super.key});
  final int mood;
  final double size;

  static const _labels = ['Bad', 'Not great', 'Okay', 'Good', 'Great'];

  @override
  Widget build(BuildContext context) => Semantics(
    label: _labels[(mood - 1).clamp(0, 4)],
    child: Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          width: 2,
          color: DefaultTextStyle.of(context).style.color ?? context.z.ink,
        ),
      ),
      child: ExcludeSemantics(child: Text('$mood', style: ZText.smallStrong)),
    ),
  );
}
