import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../theme/zenith_tokens.dart';
import '../../ui/controls.dart';
import '../../ui/icons.dart';
import '../../ui/surfaces.dart';

/// What can be done with a workout whose card on Home is held, under the
/// names screen readers get them by.
typedef PlanActions = ({VoidCallback edit, VoidCallback delete});

const editPlanLabel = 'Edit workout';
const deletePlanLabel = 'Delete workout';

/// The sheet of a held card.
// policy: allow-public-api the cards of the deck open it
void showPlanHoldSheet(
  BuildContext context, {
  required String name,
  required PlanActions actions,
}) => unawaited(
  showZSheet<void>(
    context,
    title: name,
    builder: (sheet) {
      void close(VoidCallback then) {
        Navigator.of(sheet).pop();
        then();
      }

      return Column(
        children: [
          ZRow(
            kind: ZRowKind.menu,
            title: editPlanLabel,
            arrow: true,
            leading: ZGlyph(ZIcon.edit, size: 20, color: sheet.z.ink),
            onTap: () => close(actions.edit),
          ),
          ZRow(
            kind: ZRowKind.menu,
            title: deletePlanLabel,
            danger: true,
            divider: false,
            leading: ZGlyph(ZIcon.delete, size: 20, color: sheet.z.danger),
            onTap: () => close(actions.delete),
          ),
          const SizedBox(height: 8),
        ],
      );
    },
    bottom: (sheet) =>
        ZButton('Done', onPressed: () => Navigator.of(sheet).pop()),
  ),
);
