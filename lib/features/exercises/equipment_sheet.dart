import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../domain/exercise.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/icons.dart';
import '../../ui/surfaces.dart';
import 'equipment_glyph.dart';

/// Picks the equipment filter. Null stands for any equipment.
void showEquipmentSheet(
  BuildContext context, {
  required Equipment? selected,
  required ValueChanged<Equipment?> onChosen,
}) {
  const choices = [null, ...Equipment.values];
  unawaited(
    showZSheet<void>(
      context,
      title: 'Equipment',
      builder: (sheet) => DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: sheet.z.line)),
        ),
        child: Column(
          children: [
            for (final (index, choice) in choices.indexed)
              MergeSemantics(
                child: Semantics(
                  selected: choice == selected,
                  child: ZRow(
                    kind: ZRowKind.menu,
                    title: choice == null
                        ? 'Any equipment'
                        : equipmentName(choice),
                    // 2 more than the row leaves, for a gap of 14.
                    leading: SizedBox(
                      width: 28,
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: choice == null
                            ? const SizedBox.square(dimension: 26)
                            : EquipmentGlyph(choice),
                      ),
                    ),
                    trailing: choice == selected
                        ? ZGlyph(
                            ZIcon.check,
                            size: 20,
                            stroke: 2.8,
                            color: sheet.z.ink,
                          )
                        : null,
                    divider: index < choices.length - 1,
                    onTap: () {
                      Navigator.of(sheet).pop();
                      onChosen(choice);
                    },
                  ),
                ),
              ),
          ],
        ),
      ),
    ),
  );
}
