import 'package:material_ui/material_ui.dart';

import '../../domain/auto_backup.dart';
import '../../domain/auto_backup_wording.dart';
import '../../domain/stores.dart';
import '../../ui/controls.dart';
import '../../ui/surfaces.dart';
import 'auto_backup_sheets.dart';
import 'backup_actions.dart';
import 'profile_note.dart';

/// Shows what was saved before, and goes on with a chosen day as with a picked
/// backup.
Future<void> openEarlierDays(AppStores stores, NavigatorState navigator) =>
    oneAtATime(stores.backup, () async {
      final backup = stores.autoBackup!;
      final days = await showProgressSheet<List<SavedDay>>(
        navigator.context,
        title: 'Earlier days',
        text: 'One moment, they are looked for.',
        work: () async {
          try {
            return await backup.days();
          } catch (_) {
            noteOn(navigator, "Couldn't reach ${placeWord(backup.place)}");
            return const [];
          }
        },
      );
      if (days == null || days.isEmpty || !navigator.mounted) return;
      if (!navigator.context.mounted) return;
      final day = await showZSheet<SavedDay>(
        navigator.context,
        title: 'Earlier days',
        subtitle: 'What your phones had then. Nothing is changed by looking.',
        builder: (sheet) => Column(
          children: [
            for (final (index, day) in days.indexed)
              ZRow(
                title: earlierDayTitle(day, stores.now()),
                subtitle: earlierDayText(day),
                kind: ZRowKind.menu,
                divider: index < days.length - 1,
                onTap: () => Navigator.of(sheet).pop(day),
              ),
          ],
        ),
        bottom: (sheet) => ZButton(
          'Cancel',
          kind: ZButtonKind.quiet,
          onPressed: () => Navigator.of(sheet).pop(),
        ),
      );
      if (day == null || !navigator.mounted) return;
      await askAboutBackup(
        stores,
        navigator,
        () async =>
            await showProgressSheet(
              navigator.context,
              title: 'Comparing your data',
              text: 'Nothing is changed yet.',
              work: () => backup.openDay(day),
            ) ??
            (result: BackupResult.cancelled, backup: null),
      );
    });
