import 'package:material_ui/material_ui.dart';

import '../../domain/exercise.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/icons.dart';
import '../../ui/press.dart';
import '../../ui/surfaces.dart';
import '../../ui/text_scale.dart';

/// One tile for each equipment there is to choose.
class EquipmentPicker extends StatelessWidget {
  const EquipmentPicker({
    required this.choices,
    required this.selected,
    required this.onChanged,
    super.key,
  });
  final List<Equipment> choices;
  final Equipment? selected;
  final ValueChanged<Equipment> onChanged;

  static const double _gap = 6;

  @override
  Widget build(BuildContext context) => ZCard(
    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        Semantics(
          header: true,
          child: const Text('Equipment', style: ZText.label),
        ),
        LayoutBuilder(builder: _tiles),
      ],
    ),
  );

  /// All in one row, two to a row for large text.
  Widget _tiles(BuildContext context, BoxConstraints constraints) {
    final large = hasLargeText(context);
    final columns = large ? 2 : choices.length;
    final width = (constraints.maxWidth - _gap * (columns - 1)) / columns;
    return Wrap(
      spacing: _gap,
      runSpacing: _gap,
      children: [
        for (final equipment in choices)
          SizedBox(width: width, child: _tile(context, equipment)),
      ],
    );
  }

  Widget _tile(BuildContext context, Equipment equipment) {
    final z = context.z;
    final on = equipment == selected;
    // What is stored as bodyweight is called "None" in this form (MU2).
    final name = equipment == Equipment.bodyweight
        ? 'None'
        : equipmentName(equipment);
    return ZTap(
      label: name,
      selected: on,
      onTap: () => onChanged(equipment),
      corner: ZSize.fieldCorner,
      child: Container(
        constraints: const BoxConstraints(minHeight: 76),
        decoration: BoxDecoration(
          color: on ? z.selected : z.fill,
          borderRadius: const BorderRadius.all(
            Radius.circular(ZSize.fieldCorner),
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: 6,
          children: [
            EquipmentGlyph(equipment, color: on ? z.onSelected : z.ink),
            Text(
              name,
              maxLines: 1,
              softWrap: false,
              style: ZText.tiny.copyWith(
                fontVariations: ZText.name.fontVariations,
                color: on ? z.onSelected : z.ink,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
