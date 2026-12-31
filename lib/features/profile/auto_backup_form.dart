import 'package:material_ui/material_ui.dart';

import '../../domain/auto_backup.dart';
import '../../domain/auto_backup_wording.dart';
import '../../domain/stores.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/controls.dart';
import 'work_sheet.dart';

/// What is typed into the fields of a sheet, and what is wrong with it.
class _Typed extends ChangeNotifier {
  _Typed(this.texts);
  final List<String> texts;
  String? problem;

  /// The address leads through an open network, which has to be fine first.
  var isOpen = false;

  void type(int field, String text) {
    texts[field] = text;
    problem = null;
    isOpen = false;
    notifyListeners();
  }

  void say(String? problem, {bool isOpen = false}) {
    this.problem = problem;
    this.isOpen = isOpen;
    notifyListeners();
  }
}

typedef _Field = ({String label, String? hint, ZFieldInput input});

class _Fields extends StatefulWidget {
  const _Fields(this.typed, this.fields, {required this.text});
  final _Typed typed;
  final List<_Field> fields;
  final String text;

  @override
  State<_Fields> createState() => _FieldsState();
}

class _FieldsState extends State<_Fields> {
  late final _texts = [
    for (final text in widget.typed.texts) TextEditingController(text: text),
  ];

  @override
  void dispose() {
    for (final text in _texts) {
      text.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final soft = ZText.small.copyWith(color: context.z.inkSoft);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(widget.text),
        for (final (index, field) in widget.fields.indexed) ...[
          const SizedBox(height: 14),
          ExcludeSemantics(child: Text(field.label, style: soft)),
          const SizedBox(height: 6),
          ZTextField(
            label: field.label,
            hint: field.hint ?? '',
            input: field.input,
            controller: _texts[index],
            onChanged: (text) => widget.typed.type(index, text),
          ),
        ],
        ListenableBuilder(
          listenable: widget.typed,
          builder: (_, _) => switch (widget.typed.problem) {
            null => const SizedBox.shrink(),
            final problem => Padding(
              padding: const EdgeInsets.only(top: 14),
              child: WorkProblem(problem),
            ),
          },
        ),
      ],
    );
  }
}

/// Asks for the server until it can be reached. Null if the person gives up.
Future<ServerReached?> showServerSheet(
  BuildContext context,
  AutoBackupSetup steps, {
  AutoBackupIssue? issue,
}) {
  final before = steps.before;
  final typed = _Typed([before?.address ?? '', before?.name ?? '', '']);
  if (issue != null) typed.problem = _problem(issue);

  Future<ServerReached?> connect({bool isNearFine = false}) async {
    final [address, name, password] = typed.texts;
    final answer = await steps.connect(
      address: address,
      name: name,
      password: password,
      isNearFine: isNearFine,
    );
    switch (answer) {
      case ServerReached():
        return answer;
      case ServerFailed(:final issue):
        typed.say(_problem(issue));
      case AddressUnreadable():
        typed.say('This is not the address of a folder.');
      case AddressNotSafe():
        typed.say('The address has to begin with https.');
      case AddressIsOpen():
        typed.say(
          'The way to this server is not encrypted. Others in your network '
          'could read your password and your data.',
          isOpen: true,
        );
    }
    return null;
  }

  final missing = ['Enter the address', 'Enter the name', 'Enter the password'];
  return showWorkSheet<ServerReached>(
    context,
    title: 'Your server',
    builder: (_) => _Fields(
      typed,
      text:
          'The address of a WebDAV folder, such as on Nextcloud or on a NAS. '
          'Zenith keeps its files there in a folder of its own.',
      const [
        (
          label: 'Address',
          hint: 'https://cloud.example/dav',
          input: ZFieldInput.address,
        ),
        (label: 'Name', hint: null, input: ZFieldInput.code),
        (label: 'Password', hint: null, input: ZFieldInput.secret),
      ],
    ),
    changes: typed,
    choices: () => [
      switch (typed.texts.indexWhere((text) => text.trim().isEmpty)) {
        -1 when typed.isOpen => WorkChoice(
          'Connect anyway',
          () => connect(isNearFine: true),
          kind: ZButtonKind.second,
          danger: true,
        ),
        -1 => WorkChoice('Connect', connect),
        final field => WorkChoice(missing[field], null),
      },
      const WorkChoice.close('Cancel'),
    ],
  );
}

String _problem(AutoBackupIssue issue) => switch (issue) {
  // What it says elsewhere is about data that was saved before.
  AutoBackupIssue.strange ||
  AutoBackupIssue.notSafe ||
  AutoBackupIssue.unsupported => '${issueTitle(issue)}. ${issueText(issue)}',
  _ => '${issueTitle(issue)}.',
};

/// Asks for a new password twice, and locks the data with it. Returns the
/// recovery key, or null if the person gives up.
Future<String?> showNewPasswordSheet(
  BuildContext context,
  AutoBackupSetup steps,
) {
  const least = 8;
  final typed = _Typed(['', '']);
  return showWorkSheet<String>(
    context,
    title: 'A password for your data',
    builder: (_) => _Fields(
      typed,
      text:
          'Not the one of the server. You need it on every new phone. It can '
          'not be changed for now.',
      const [
        (label: 'New password', hint: null, input: ZFieldInput.secret),
        (label: 'The same again', hint: null, input: ZFieldInput.secret),
      ],
    ),
    changes: typed,
    choices: () => [
      switch (typed.texts) {
        [final first, _] when first.length < least => const WorkChoice(
          'At least 8 characters',
          null,
        ),
        [final first, final again] when first != again => const WorkChoice(
          'Enter it twice',
          null,
        ),
        [final password, _] => WorkChoice(
          'Go on',
          () => steps.protect(password),
        ),
        _ => throw StateError('two fields'),
      },
      const WorkChoice.close('Cancel'),
    ],
  );
}

/// Opens [data] with a password. Null if the person gives up.
Future<bool?> showUnlockSheet(
  BuildContext context,
  AutoBackupSetup steps,
  FoundData data,
) {
  final typed = _Typed(['']);
  Future<bool?> open() async {
    final end = await steps.unlock(data, typed.texts.single);
    if (end == UnlockEnd.open) return true;
    typed.say(unlockText(end, steps.issue));
    return null;
  }

  return showWorkSheet<bool>(
    context,
    title: 'Your data has a password',
    builder: (_) => _Fields(
      typed,
      text: 'The one you chose for your data, or the recovery key.',
      const [
        (
          label: 'Password or recovery key',
          hint: null,
          input: ZFieldInput.secret,
        ),
      ],
    ),
    changes: typed,
    choices: () => [
      if (typed.texts.single.isEmpty)
        const WorkChoice('Enter the password', null)
      else
        WorkChoice('Open', open),
      const WorkChoice.close('Cancel'),
    ],
  );
}
