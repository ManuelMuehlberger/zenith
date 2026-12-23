import 'package:material_ui/material_ui.dart';

import '../../domain/muscle.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/controls.dart';
import '../../ui/icons.dart';
import 'browser_controller.dart';
import 'equipment_glyph.dart';
import 'equipment_sheet.dart';

/// The search field and the one row of chips, which stay above the list.
class FilterBar extends StatelessWidget {
  const FilterBar({
    required this.controller,
    required this.search,
    required this.onChanged,
    super.key,
  });
  final BrowserController controller;
  final TextEditingController search;

  /// After the list changed, to show its start.
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final equipment = controller.equipment;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: ZSize.margin),
          child: ZTextField(
            label: 'Search exercises',
            hint: 'Search',
            kind: ZFieldKind.search,
            controller: search,
            leading: const ZGlyph(ZIcon.search, size: 22),
            onChanged: (value) {
              controller.text = value;
              onChanged();
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: ZSize.gap),
          child: ZChips<MuscleChip>(
            padding: const EdgeInsets.symmetric(horizontal: ZSize.margin),
            leading: ZChip(
              equipment == null ? 'Equipment' : equipmentName(equipment),
              icon: ZIcon.down,
              selected: equipment == null ? null : true,
              onPressed: () => showEquipmentSheet(
                context,
                selected: equipment,
                onChosen: (chosen) {
                  controller.equipment = chosen;
                  onChanged();
                },
              ),
            ),
            choices: [
              const ZChoice(allChip, 'All'),
              for (final muscle in Muscle.values)
                ZChoice((muscle: muscle, cardio: false), muscle.label),
              const ZChoice(cardioChip, 'Cardio'),
            ],
            selected: controller.chip,
            onChanged: (chip) {
              controller.chip = chip;
              onChanged();
            },
          ),
        ),
      ],
    );
  }
}
