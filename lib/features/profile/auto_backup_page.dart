import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../app/quiet_place.dart';
import '../../domain/auto_backup.dart';
import '../../domain/auto_backup_wording.dart';
import '../../domain/stores.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/controls.dart';
import '../../ui/icons.dart';
import '../../ui/surfaces.dart';
import 'auto_backup_days.dart';
import 'auto_backup_set_up.dart';
import 'auto_backup_sheets.dart';
import 'backup_actions.dart';
import 'profile_note.dart';
import 'settings_section.dart';

/// Turns the automatic backup on and off, and says how it is going.
class AutoBackupPage extends StatefulWidget {
  const AutoBackupPage({super.key});

  @override
  State<AutoBackupPage> createState() => _AutoBackupPageState();
}

class _AutoBackupPageState extends State<AutoBackupPage> {
  late AppStores _stores;
  AutoBackupStore? _backup;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _stores = AppScope.of(context);
    final backup = _stores.autoBackup!;
    if (backup == _backup) return;
    _backup = backup;
    unawaited(backup.look());
  }

  void _setUp({
    bool isAgain = false,
    bool phoneCounts = false,
    BackupPlace? only,
  }) => unawaited(
    setUpAutoBackup(
      _stores,
      Navigator.of(context),
      isAgain: isAgain,
      phoneCounts: phoneCounts,
      only: only,
    ),
  );

  Future<void> _turnOff() async {
    final navigator = Navigator.of(context);
    await oneAtATime(_stores.backup, _backup!.turnOff);
    noteOn(navigator, 'Automatic backup is off');
  }

  Future<void> _goBack() => oneAtATime(_stores.backup, () async {
    final navigator = Navigator.of(context);
    var mayLose = false;
    while (navigator.mounted && navigator.context.mounted) {
      final end = await showGoBackSheet(
        navigator.context,
        mayLose: mayLose,
        goBack: () => _backup!.goBack(mayLose: mayLose),
      );
      if (end == GoBackEnd.notSaved && !mayLose) {
        mayLose = true;
        continue;
      }
      return switch (end) {
        null => null,
        GoBackEnd.done => noteOn(
          navigator,
          'This phone is as it was before',
          icon: ZIcon.check,
        ),
        GoBackEnd.running => noteOn(navigator, 'Finish your workout first'),
        GoBackEnd.noCopy => noteOn(navigator, 'There is no copy any more'),
        _ => noteOn(navigator, "Couldn't go back"),
      };
    }
  });

  List<Widget> _off(AutoBackupStore backup) => [
    _Card(
      title: 'Your workouts, saved by themselves',
      texts: [
        'Zenith saves them after each workout in a place that you choose. '
            'Your other phones that use the same place get them too.',
        if (backup.remembers)
          'It was on before. In the same place it goes on from there.',
      ],
      buttons: [ZButton('Set up', onPressed: _setUp)],
    ),
    if (backup.remembers)
      SettingsSection(
        'More',
        rows: [
          ZRow(
            title: 'Forget where it was',
            subtitle: 'Turning it on is a new start then.',
            kind: ZRowKind.setting,
            divider: false,
            onTap: () => unawaited(backup.forget()),
          ),
        ],
      ),
  ];

  List<Widget> _replaced(AutoBackupStore backup) => [
    _Card(
      title: 'What counts now?',
      texts: [
        'You restored a backup, so nothing is saved by itself any more. The '
            'data ${whereSaved(backup.place, backup.placeName)} is as it was before.',
      ],
      buttons: [
        ZButton('Put both together', onPressed: () => _setUp(isAgain: true)),
        ZButton(
          'Use the backup everywhere',
          kind: ZButtonKind.second,
          onPressed: () => _setUp(isAgain: true, phoneCounts: true),
        ),
        ZButton(
          'Turn off',
          kind: ZButtonKind.quiet,
          onPressed: () => unawaited(_turnOff()),
        ),
      ],
    ),
  ];

  Widget _question(MuchDeleted question, AutoBackupStore backup) => _Card(
    title: deletedTitle(question),
    texts: [deletedText(question, backup.place)],
    buttons: [
      ZButton(
        'Keep them',
        onPressed: backup.isBusy
            ? null
            : () => unawaited(backup.answer(deletes: false)),
      ),
      ZButton(
        'Delete them',
        kind: ZButtonKind.quiet,
        danger: true,
        onPressed: backup.isBusy
            ? null
            : () => unawaited(backup.answer(deletes: true)),
      ),
    ],
  );

  Widget _status(AutoBackupStore backup) {
    final issue = backup.issue;
    // Another try does not bring back a folder.
    final needsPerson =
        (issue?.needsPerson ?? false) ||
        issue == AutoBackupIssue.gone && backup.place != BackupPlace.server;
    return _Card(
      title: switch (issue) {
        final issue? => issueTitle(issue, backup.place),
        null when backup.hasUnsaved => 'Not all saved yet',
        null => savedText(backup.savedAt, _stores.now()),
      },
      isLive: true,
      texts: [
        if (issue != null) issueText(issue, backup.place),
        if (issue != null && backup.savedAt != null)
          '${savedText(backup.savedAt, _stores.now())}.',
        if (backup.needsUpdate)
          'Another phone has a newer version. Update Zenith on this one to see '
              'everything.',
        if (backup.damaged > 0)
          "Some files ${inPlace(backup.place)} can't be read. What they held "
              'is saved again with the next change of the phone that wrote them.',
      ],
      buttons: [
        if (needsPerson)
          ZButton(
            againLabel(issue!, backup.place),
            onPressed: () => _setUp(
              only: backup.place,
              // Only the password of the data is missing.
              isAgain: issue == AutoBackupIssue.locked,
            ),
          )
        else
          ZButton(
            backup.isBusy ? 'Saving' : 'Save now',
            // A question is the one main button then.
            kind: backup.question == null
                ? ZButtonKind.main
                : ZButtonKind.second,
            onPressed: backup.isBusy ? null : () => unawaited(backup.saveNow()),
          ),
      ],
    );
  }

  List<Widget> _on(AutoBackupStore backup) => [
    if (backup.question case final question?) _question(question, backup),
    _status(backup),
    SettingsSection(
      'Phones',
      rows: [
        for (final (index, phone) in backup.phones.indexed)
          ZRow(
            title: phone.isThis ? 'This phone' : phone.name,
            subtitle: savedText(phone.savedAt, _stores.now()),
            kind: ZRowKind.setting,
            divider: index < backup.phones.length - 1,
          ),
      ],
    ),
    SettingsSection(
      'More',
      rows: [
        ZRow(
          title: 'Earlier days',
          kind: ZRowKind.setting,
          arrow: true,
          onTap: () =>
              unawaited(openEarlierDays(_stores, Navigator.of(context))),
        ),
        ZRow(
          title: placeLabel(backup.place),
          value: backup.placeName,
          kind: ZRowKind.setting,
          arrow: true,
          onTap: _setUp,
        ),
        if (backup.canGoBack)
          ZRow(
            title: 'Go back to before joining',
            kind: ZRowKind.setting,
            arrow: true,
            onTap: () => unawaited(_goBack()),
          ),
        ZRow(
          title: 'Turn off',
          kind: ZRowKind.setting,
          divider: false,
          onTap: () => unawaited(_turnOff()),
        ),
      ],
    ),
  ];

  List<String> _notes(AutoBackupStore backup) => [
    if (backup.state == AutoBackupState.on) ...[
      backup.hasPassword
          ? 'Your data has a password. Only that or the recovery key opens it.'
          : 'Your data has no password. Whoever can open the folder can read '
                'it.',
      if (backup.isOpen)
        'The way to the server is not encrypted. Others in your network could '
            'read along.',
      if (backup.isOnlyHere)
        'The folder seems to be on this phone only. Then it is lost with the '
            'phone.',
      if (backup.hasOtherData)
        'There is also other data in the folder, which stays as it is.',
    ],
    'This is a trial. Save a backup yourself now and then.',
  ];

  @override
  Widget build(BuildContext context) {
    final backup = _backup!;
    return QuietPlace(
      child: ListenableBuilder(
        listenable: backup,
        builder: (context, _) => ZPage(
          header: const ZHeader(title: 'Automatic backup'),
          children: [
            ...switch (backup.state) {
              AutoBackupState.off => _off(backup),
              AutoBackupState.replaced => _replaced(backup),
              AutoBackupState.on => _on(backup),
            },
            Padding(
              padding: const EdgeInsets.all(8),
              child: Text(
                _notes(backup).join(' '),
                style: ZText.small.copyWith(color: context.z.inkSoft),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({
    required this.title,
    required this.texts,
    required this.buttons,
    this.isLive = false,
  });
  final String title;
  final List<String> texts;
  final List<Widget> buttons;

  /// Read out when it changes.
  final bool isLive;

  @override
  Widget build(BuildContext context) => ZCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          liveRegion: isLive,
          child: Text(title, style: ZText.heading),
        ),
        for (final text in texts) ...[const SizedBox(height: 8), Text(text)],
        const SizedBox(height: 16),
        ...[
          for (final (index, button) in buttons.indexed) ...[
            if (index > 0) const SizedBox(height: 4),
            button,
          ],
        ],
      ],
    ),
  );
}
