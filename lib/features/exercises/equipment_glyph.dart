import 'package:material_ui/material_ui.dart';

import '../../domain/exercise.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/icons.dart';

/// `Barbell`, `Bodyweight`.
String equipmentName(Equipment equipment) =>
    '${equipment.name[0].toUpperCase()}${equipment.name.substring(1)}';

/// The icon of an [EquipmentIcon] without its square, for the sheet. The
/// component has no such form, so its square is coloured away.
class EquipmentGlyph extends StatelessWidget {
  const EquipmentGlyph(this.equipment, {super.key});
  final Equipment equipment;

  static const double _size = 26;

  /// The square in which the icon component draws an icon of [_size].
  static const double _square = 48;

  @override
  Widget build(BuildContext context) {
    final z = context.z;
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: _size,
        child: OverflowBox(
          maxWidth: _square,
          maxHeight: _square,
          child: Theme(
            data: Theme.of(
              context,
            ).copyWith(extensions: [_bare(z, z.card.withValues(alpha: 0))]),
            child: EquipmentIcon(equipment),
          ),
        ),
      ),
    );
  }

  ZColors _bare(ZColors z, Color square) => ZColors(
    page: square,
    card: z.card,
    ink: z.ink,
    inkSoft: z.inkSoft,
    line: z.line,
    accent: z.accent,
    onAccent: z.onAccent,
    peach: z.peach,
    onPeachSoft: z.onPeachSoft,
    steel: z.steel,
    onSteelSoft: z.onSteelSoft,
    night: z.night,
    onNight: z.onNight,
    onNightSoft: z.onNightSoft,
    training: z.training,
    trainingRaised: z.trainingRaised,
    nightRaised: z.nightRaised,
    noteButton: z.noteButton,
    folder: z.folder,
    switchOff: z.switchOff,
    grabber: z.grabber,
    dashed: z.dashed,
    danger: z.danger,
    backdrop: z.backdrop,
    selected: z.selected,
    onSelected: z.onSelected,
  );
}
