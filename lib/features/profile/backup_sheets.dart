import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../domain/backup_contents.dart';
import '../../domain/backup_wording.dart';
import '../../domain/wording.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/controls.dart';
import '../../ui/surfaces.dart';

// policy: allow-public-api the answer to the sheet of a picked backup.
enum BackupChoice { add, replace }

/// Shows what [backup] would bring. Null if the person wants neither.
Future<BackupChoice?> showBackupSheet(
  BuildContext context,
  BackupContents backup, {
  required DateTime today,
}) => showZSheet<BackupChoice>(
  context,
  above: backupDateText(backup, today),
  title: backupTitle(backup),
  builder: (_) => _Comparison(backup),
  bottom: (sheet) {
    void answer(BackupChoice? choice) => Navigator.of(sheet).pop(choice);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 4,
      children: [
        // Nothing can be lost on an empty phone, and its settings come too.
        if (backup.isPhoneEmpty)
          ZButton('Restore', onPressed: () => answer(BackupChoice.replace))
        else ...[
          if (!backup.hasNothingNew)
            ZButton('Add them', onPressed: () => answer(BackupChoice.add)),
          ZButton(
            'Replace everything instead',
            kind: ZButtonKind.quiet,
            onPressed: () => answer(BackupChoice.replace),
          ),
        ],
        ZButton(
          'Cancel',
          kind: ZButtonKind.quiet,
          onPressed: () => answer(null),
        ),
      ],
    );
  },
);

/// Asks once more and says what is lost, and with [stopsSaving] that the
/// automatic backup stops. True only for a clear yes.
Future<bool> showReplaceSheet(
  BuildContext context,
  BackupContents backup, {
  bool stopsSaving = false,
}) async =>
    await showZSheet<bool>(
      context,
      title: 'Replace everything?',
      builder: (_) => Padding(
        padding: const EdgeInsets.only(bottom: 20),
        child: Text(
          [
            replaceText(backup),
            if (stopsSaving)
              'The automatic backup stops until you say what counts.',
          ].join(' '),
        ),
      ),
      bottom: (sheet) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 4,
        children: [
          ZButton(
            'Replace everything',
            kind: ZButtonKind.second,
            danger: true,
            onPressed: () => Navigator.of(sheet).pop(true),
          ),
          ZButton(
            'Back',
            kind: ZButtonKind.quiet,
            onPressed: () => Navigator.of(sheet).pop(false),
          ),
        ],
      ),
    ) ??
    false;

class _Comparison extends StatelessWidget {
  const _Comparison(this.backup);
  final BackupContents backup;

  @override
  Widget build(BuildContext context) {
    final z = context.z;
    final parts = [
      ('Only in the backup', backup.onlyInBackup, z.accent),
      ('In both', backup.inBoth, z.ink),
      ('Only on this phone', backup.onlyOnPhone, z.dashed),
    ].where((part) => part.$2 > 0).toList();
    return Padding(
      padding: const EdgeInsets.only(top: 6, bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (parts.isNotEmpty && !backup.isPhoneEmpty) ...[
            _Bar([for (final (_, count, color) in parts) (count, color)]),
            const SizedBox(height: 10),
            for (final (label, count, color) in parts)
              _Key(label, count: count, color: color),
            const SizedBox(height: 10),
          ],
          for (final note in backupNotes(backup))
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text(note, style: ZText.small),
            ),
        ],
      ),
    );
  }
}

/// How the workouts share out. The rows below say the same in words.
class _Bar extends StatelessWidget {
  const _Bar(this.parts);
  final List<(int, Color)> parts;

  static const _height = 44.0;
  static const _gap = 4.0;

  /// So that one workout beside hundreds is still seen.
  static const _least = 16.0;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: _height,
    child: LayoutBuilder(
      builder: (context, box) {
        final total = parts.fold(0, (sum, part) => sum + part.$1);
        final free =
            box.maxWidth - _gap * (parts.length - 1) - _least * parts.length;
        return ClipPath(
          clipper: const ShapeBorderClipper(shape: StadiumBorder()),
          child: Row(
            spacing: _gap,
            children: [
              for (final (count, color) in parts)
                SizedBox(
                  width: _least + math.max(0, free) * count / total,
                  child: ColoredBox(
                    color: color,
                    child: const SizedBox.expand(),
                  ),
                ),
            ],
          ),
        );
      },
    ),
  );
}

class _Key extends StatelessWidget {
  const _Key(this.label, {required this.count, required this.color});
  final String label;
  final int count;
  final Color color;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        spacing: 10,
        children: [
          SizedBox.square(
            dimension: 14,
            child: DecoratedBox(
              decoration: ShapeDecoration(
                color: color,
                shape: const CircleBorder(),
              ),
            ),
          ),
          Expanded(child: Text(label)),
          Text(numberText(count), style: ZText.label),
        ],
      ),
    ),
  );
}
