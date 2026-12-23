import 'package:material_ui/material_ui.dart';

import '../../domain/exercise.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/icons.dart';
import '../../ui/press.dart';
import '../../ui/surfaces.dart';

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
    final large = MediaQuery.textScalerOf(context).scale(100) >= 130;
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
        : '${equipment.name[0].toUpperCase()}${equipment.name.substring(1)}';
    return ZTap(
      label: name,
      selected: on,
      onTap: () => onChanged(equipment),
      corner: ZSize.fieldCorner,
      child: Container(
        constraints: const BoxConstraints(minHeight: 76),
        decoration: BoxDecoration(
          color: on ? z.selected : z.page,
          borderRadius: const BorderRadius.all(
            Radius.circular(ZSize.fieldCorner),
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: 6,
          children: [
            _icon(z, equipment, on),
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

  /// [EquipmentIcon] is always dark on a page coloured square. The square has
  /// the colour of an unchosen tile, and the filter turns both around for the
  /// chosen one.
  Widget _icon(ZColors z, Equipment equipment, bool on) {
    final icon = SizedBox.square(
      dimension: 26,
      child: OverflowBox(
        maxWidth: 48,
        maxHeight: 48,
        child: EquipmentIcon(equipment),
      ),
    );
    return ExcludeSemantics(
      child: on ? ColorFiltered(colorFilter: _inverted(z), child: icon) : icon,
    );
  }

  /// Maps the page colour to the chosen fill and the ink to the text on it.
  ColorFilter _inverted(ZColors z) {
    List<double> row(double Function(Color) channel, int index) {
      final slope =
          (channel(z.onSelected) - channel(z.selected)) /
          (channel(z.ink) - channel(z.page));
      final offset = (channel(z.selected) - slope * channel(z.page)) * 255;
      return [for (var i = 0; i < 3; i++) i == index ? slope : 0, 0, offset];
    }

    return ColorFilter.matrix([
      ...row((color) => color.r, 0),
      ...row((color) => color.g, 1),
      ...row((color) => color.b, 2),
      0,
      0,
      0,
      1,
      0,
    ]);
  }
}
