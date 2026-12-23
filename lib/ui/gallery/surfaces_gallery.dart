import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../controls.dart';
import '../icons.dart';
import '../surfaces.dart';

/// Every state of the components in surfaces.dart.
class SurfacesGallery extends StatelessWidget {
  const SurfacesGallery({super.key});

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 10,
    children: [
      const ZHeader(title: 'Header with a long title'),
      const ZHeader(title: 'Tab page', back: false),
      for (final surface in ZSurface.values)
        ZCard(
          surface: surface,
          onTap: () {},
          semanticLabel: surface.name,
          child: const Column(
            children: [
              ZSectionTitle('Exercises', note: 'Change since 16 Dec'),
              ZRow(
                title: 'Bench press',
                subtitle: '4 × 8, 62.5 kg',
                divider: false,
              ),
            ],
          ),
        ),
      const ZSectionTitle('Training'),
      ZRow(
        title: 'Rest between sets',
        value: '2:00',
        arrow: true,
        kind: ZRowKind.setting,
        onTap: () {},
      ),
      ZCard(
        child: Column(
          children: [
            const ZSectionTitle('Exercises', line: true),
            ZRow(
              title: 'Bench press with a name that needs two lines',
              subtitle: '4 × 8, 62.5 kg',
              leading: const ZGlyph(ZIcon.workouts),
              trailing: const ZChangePill('+2.5 kg', better: true),
              onTap: () {},
            ),
            ZRow(title: 'Barbell row', value: '1,920 kg', onTap: () {}),
            ZRow(
              title: 'Cover',
              value: 'Mosaic',
              arrow: true,
              leading: const ZGlyph(ZIcon.cover, size: 20),
              kind: ZRowKind.menu,
              onTap: () {},
            ),
            ZRow(
              title: 'Delete workout',
              leading: const ZGlyph(ZIcon.delete, size: 20),
              kind: ZRowKind.menu,
              danger: true,
              divider: false,
              onTap: () {},
            ),
          ],
        ),
      ),
      const Wrap(
        spacing: 8,
        children: [ZChangePill('+2 reps', better: true), ZChangePill('Same')],
      ),
      ZButton('Open a sheet', onPressed: () => _openSheet(context)),
      ZButton(
        'Show a note',
        kind: ZButtonKind.second,
        onPressed: () => showZNote(context, 'Push day deleted', onUndo: () {}),
      ),
      ZButton(
        'Show a short note',
        kind: ZButtonKind.second,
        onPressed: () =>
            showZNote(context, 'Backup file saved', icon: ZIcon.check),
      ),
      ZProblemCard(text: "Couldn't load your workouts", onRetry: () {}),
    ],
  );

  void _openSheet(BuildContext context) => unawaited(
    showZSheet<void>(
      context,
      title: 'Edit profile',
      builder: (_) => const Padding(
        padding: EdgeInsets.only(bottom: 20),
        child: TextField(decoration: InputDecoration(labelText: 'Name')),
      ),
      bottom: (context) =>
          ZButton('Done', onPressed: () => Navigator.of(context).pop()),
    ),
  );
}
