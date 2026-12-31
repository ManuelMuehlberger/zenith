import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/auto_backup.dart';
import '../../domain/auto_backup_wording.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/controls.dart';
import '../../ui/surfaces.dart';
import 'work_sheet.dart';

Widget _texts(List<String> texts) => Column(
  crossAxisAlignment: CrossAxisAlignment.stretch,
  spacing: 12,
  children: [for (final text in texts) Text(text)],
);

/// Says something that the person only has to know.
Future<void> showMessageSheet(
  BuildContext context, {
  required String title,
  required String text,
}) => showWorkSheet<void>(
  context,
  title: title,
  builder: (_) => Text(text),
  choices: () => const [WorkChoice.close('Done', kind: ZButtonKind.main)],
);

/// Does [work] at once and shows [title] meanwhile.
Future<T?> showProgressSheet<T>(
  BuildContext context, {
  required String title,
  required String text,
  required Future<T?> Function() work,
}) => showWorkSheet<T>(
  context,
  title: title,
  builder: (_) => Text(text),
  choices: () => [WorkChoice('One moment', work)],
  starts: true,
);

/// Whether new data gets a password. Neither is suggested. Null if the person
/// gives up.
Future<bool?> showProtectSheet(BuildContext context) => showWorkSheet<bool>(
  context,
  title: 'Protect your data?',
  builder: (_) => _texts(const [
    'With a password of its own, nobody who can open the folder can read your '
        'data.',
    'If you lose the password and the recovery key, nobody can open it any '
        'more, and nobody can help. What is on your phones stays.',
  ]),
  choices: () => const [
    WorkChoice.close(
      'Choose a password',
      answer: true,
      kind: ZButtonKind.second,
    ),
    WorkChoice.close(
      'Without a password',
      answer: false,
      kind: ZButtonKind.second,
    ),
    WorkChoice.close('Cancel'),
  ],
);

/// Shows the recovery key, which is the only time. True once it is written down.
Future<bool?> showRecoverySheet(BuildContext context, String recovery) =>
    showWorkSheet<bool>(
      context,
      title: 'Write down this recovery key',
      builder: (_) => _Recovery(recovery),
      choices: () => const [
        WorkChoice.close(
          'I wrote it down',
          answer: true,
          kind: ZButtonKind.main,
        ),
        WorkChoice.close('Cancel'),
      ],
    );

class _Recovery extends StatefulWidget {
  const _Recovery(this.recovery);
  final String recovery;

  @override
  State<_Recovery> createState() => _RecoveryState();
}

class _RecoveryState extends State<_Recovery> {
  var _isCopied = false;

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: widget.recovery));
    if (mounted) setState(() => _isCopied = true);
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 14,
    children: [
      const Text(
        'It opens your data if you forget the password. It is shown only now. '
        'Keep it somewhere else than on this phone.',
      ),
      DecoratedBox(
        decoration: ShapeDecoration(
          color: context.z.fill,
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(ZSize.fieldCorner)),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Text(
            widget.recovery,
            textAlign: TextAlign.center,
            style: ZText.heading,
          ),
        ),
      ),
      Align(
        child: ZSmallButton(_isCopied ? 'Copied' : 'Copy', onPressed: _copy),
      ),
    ],
  );
}

/// Which data to join, if there is more than one.
Future<FoundData?> showFoundSheet(
  BuildContext context,
  List<FoundData> data,
  DateTime now,
) => showZSheet<FoundData>(
  context,
  title: 'Which data is yours?',
  builder: (sheet) => Column(
    children: [
      for (final (index, one) in data.indexed)
        ZRow(
          title: 'Data ${index + 1}',
          subtitle: foundText(one, now),
          kind: ZRowKind.menu,
          divider: index < data.length - 1,
          onTap: () => Navigator.of(sheet).pop(one),
        ),
    ],
  ),
  bottom: (sheet) => ZButton(
    'Cancel',
    kind: ZButtonKind.quiet,
    onPressed: () => Navigator.of(sheet).pop(),
  ),
);

/// What joining would do, and the button that does it. With [isNew] the phone
/// changed while the sheet was open.
Future<JoinEnd?> showJoinSheet(
  BuildContext context,
  JoinPreview preview, {
  required BackupPlace place,
  required bool phoneCounts,
  required bool isNew,
  required Future<JoinEnd> Function() join,
}) => showWorkSheet<JoinEnd>(
  context,
  above: isNew
      ? 'Something changed on this phone meanwhile'
      : preview.phones.isEmpty
      ? null
      : 'From ${preview.phones.toSet().join(', ')}',
  title: joinTitle(preview, phoneCounts: phoneCounts),
  builder: (_) => _texts(joinNotes(preview, place, phoneCounts: phoneCounts)),
  choices: () => [
    if (phoneCounts)
      WorkChoice(
        'Use it everywhere',
        join,
        kind: ZButtonKind.second,
        danger: true,
      )
    else
      WorkChoice(
        preview.contents.isPhoneEmpty ? 'Get it' : 'Put together',
        join,
      ),
    const WorkChoice.close('Cancel'),
  ],
);

/// Asks whether so much may be deleted.
Future<JoinEnd?> showDeletedSheet(
  BuildContext context,
  MuchDeleted deleted, {
  required BackupPlace place,
  required Future<JoinEnd> Function({required bool deletes}) answer,
}) => showWorkSheet<JoinEnd>(
  context,
  title: deletedTitle(deleted),
  builder: (_) => Text(deletedText(deleted, place)),
  choices: () => [
    WorkChoice('Keep them', () => answer(deletes: false)),
    WorkChoice(
      'Delete them',
      () => answer(deletes: true),
      kind: ZButtonKind.quiet,
      danger: true,
    ),
  ],
);

/// Asks whether the phone goes back to before it joined. With [mayLose]
/// something is nowhere else and would be gone.
Future<GoBackEnd?> showGoBackSheet(
  BuildContext context, {
  required bool mayLose,
  required Future<GoBackEnd> Function() goBack,
}) => showWorkSheet<GoBackEnd>(
  context,
  title: mayLose ? 'Not everything is saved' : 'Go back to before joining?',
  builder: (_) => Text(
    mayLose
        ? 'Not all of what you did here since is saved. That would be lost.'
        : 'This phone gets what it had before it joined. What you did here '
              'since is saved first. The automatic backup is turned off.',
  ),
  choices: () => [
    WorkChoice(
      mayLose ? 'Go back anyway' : 'Go back',
      goBack,
      kind: ZButtonKind.second,
      danger: true,
    ),
    const WorkChoice.close('Cancel'),
  ],
);
