import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../theme/zenith_tokens.dart';
import '../../ui/icons.dart';
import '../../ui/surfaces.dart';

/// What else can be done with a past workout.
void showWorkoutMenu(
  BuildContext context, {
  required String name,
  required VoidCallback onDelete,
}) => unawaited(
  showZSheet<void>(
    context,
    title: name,
    builder: (sheet) => DecoratedBox(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: sheet.z.line)),
      ),
      child: ZRow(
        title: 'Delete workout',
        leading: const ZGlyph(ZIcon.delete, size: 20),
        kind: ZRowKind.menu,
        danger: true,
        divider: false,
        onTap: () {
          Navigator.of(sheet).pop();
          onDelete();
        },
      ),
    ),
  ),
);
