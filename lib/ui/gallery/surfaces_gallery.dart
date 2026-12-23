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
      for (final surface in ZSurface.values)
        ZCard(
          surface: surface,
          onTap: () {},
          semanticLabel: surface.name,
          child: Text(surface.name),
        ),
      const ZSectionTitle('Exercises', note: 'Change since 16 Dec'),
      ZCard(
        child: Column(
          children: [
            ZRow(
              title: 'Bench press',
              subtitle: '4 × 8, 62.5 kg',
              leading: const ZGlyph(ZIcon.workouts),
              arrow: true,
              onTap: () {},
            ),
            ZRow(title: 'Rest', value: '2:00', onTap: () {}),
            ZRow(title: 'Delete', danger: true, divider: false, onTap: () {}),
          ],
        ),
      ),
      const Wrap(
        spacing: 8,
        children: [ZChangePill('+2.5 kg', better: true), ZChangePill('Same')],
      ),
      ZButton(
        'Open a sheet',
        onPressed: () => unawaited(
          showZSheet<void>(
            context,
            title: 'Rest',
            builder: (context) =>
                ZButton('Done', onPressed: () => Navigator.of(context).pop()),
          ),
        ),
      ),
      ZButton(
        'Show a note',
        kind: ZButtonKind.second,
        onPressed: () => showZNote(context, 'Push day deleted', onUndo: () {}),
      ),
      ZProblemCard(text: "Couldn't load your workouts", onRetry: () {}),
    ],
  );
}
