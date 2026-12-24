import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../theme/zenith_tokens.dart';
import '../../ui/controls.dart';
import '../../ui/icons.dart';
import '../../ui/surfaces.dart';
import 'cover_sheet.dart';
import 'plan_controller.dart';

/// Cover, folder, duplicate and delete. Only a stored workout can be
/// duplicated.
void showPlanMenu(
  BuildContext page,
  PlanController controller, {
  required VoidCallback onDuplicate,
  required VoidCallback onDelete,
}) => unawaited(
  showZSheet<void>(
    page,
    title: 'Workout',
    builder: (sheet) {
      void close(VoidCallback then) {
        Navigator.of(sheet).pop();
        then();
      }

      return Column(
        children: [
          _Action(
            ZIcon.cover,
            'Cover',
            value: styleName(controller.plan.style),
            arrow: true,
            onTap: () => showCoverSheet(page, controller),
          ),
          _Action(
            ZIcon.folder,
            'Folder',
            value: controller.folderName ?? 'None',
            arrow: true,
            onTap: () => _showFolders(page, controller),
          ),
          if (controller.stored)
            _Action(
              ZIcon.duplicate,
              'Duplicate',
              onTap: () => close(onDuplicate),
            ),
          _Action(
            ZIcon.delete,
            'Delete workout',
            danger: true,
            divider: false,
            onTap: () => close(onDelete),
          ),
          const SizedBox(height: 8),
        ],
      );
    },
    bottom: (sheet) =>
        ZButton('Done', onPressed: () => Navigator.of(sheet).pop()),
  ),
);

/// A row of a sheet with its icon.
class _Action extends StatelessWidget {
  const _Action(
    this.icon,
    this.title, {
    required this.onTap,
    this.value,
    this.arrow = false,
    this.danger = false,
    this.divider = true,
  });
  final ZIcon icon;
  final String title;
  final String? value;
  final bool arrow;
  final bool danger;
  final bool divider;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ZRow(
    kind: ZRowKind.menu,
    title: title,
    value: value,
    arrow: arrow,
    danger: danger,
    divider: divider,
    leading: ZGlyph(
      icon,
      size: 20,
      color: danger ? context.z.danger : context.z.ink,
    ),
    onTap: onTap,
  );
}

/// The folder the workout is in, to choose another one or a new one.
void _showFolders(BuildContext page, PlanController controller) => unawaited(
  showZSheet<void>(
    page,
    title: 'Folder',
    builder: (sheet) {
      final current = controller.plan.folderId;
      final places = <(String?, String)>[
        (null, 'No folder'),
        for (final folder in controller.store.folders) (folder.id, folder.name),
      ];
      return DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: sheet.z.line)),
        ),
        child: Column(
          children: [
            for (final (id, name) in places)
              Semantics(
                selected: id == current,
                child: ZRow(
                  kind: ZRowKind.menu,
                  title: name,
                  trailing: id == current
                      ? ZGlyph(
                          ZIcon.check,
                          size: 20,
                          stroke: 2.8,
                          color: sheet.z.ink,
                        )
                      : null,
                  onTap: () {
                    Navigator.of(sheet).pop();
                    unawaited(controller.setFolder(id));
                  },
                ),
              ),
            _Action(
              ZIcon.add,
              'New folder',
              divider: false,
              onTap: () => _showNewFolder(page, controller),
            ),
          ],
        ),
      );
    },
  ),
);

void _showNewFolder(BuildContext page, PlanController controller) {
  final name = TextEditingController();
  var saving = false;

  Future<void> save(BuildContext sheet) async {
    if (saving) return;
    saving = true;
    final saved = await controller.createFolder(name.text);
    saving = false;
    if (!sheet.mounted) return;
    if (saved) {
      Navigator.of(sheet).pop();
    } else {
      showZNote(sheet, "Couldn't save the folder");
    }
  }

  unawaited(
    showZSheet<void>(
      page,
      title: 'New folder',
      builder: (_) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: ZTextField(
          label: 'Folder name',
          hint: 'Name',
          controller: name,
          bold: true,
        ),
      ),
      bottom: (sheet) => ListenableBuilder(
        listenable: name,
        builder: (_, _) => ZButton(
          'Save',
          onPressed: name.text.trim().isEmpty
              ? null
              : () => unawaited(save(sheet)),
        ),
      ),
    ),
  );
}
