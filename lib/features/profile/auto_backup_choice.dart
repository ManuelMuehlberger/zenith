import 'package:material_ui/material_ui.dart';

import '../../domain/auto_backup.dart';
import '../../domain/auto_backup_wording.dart';
import '../../domain/stores.dart';
import '../../ui/controls.dart';
import 'work_sheet.dart';

/// What was chosen, and what is there. [reached] is null for a server, which
/// has to be typed first.
typedef ChosenPlace = ({BackupPlace place, ServerReached? reached});

/// Asks in which of the [places] to save, until one can be used. Null if the
/// person gives up.
Future<ChosenPlace?> showPlaceSheet(
  BuildContext context,
  AutoBackupSetup steps,
  List<BackupPlace> places, {
  ({BackupPlace place, AutoBackupIssue issue})? issue,
}) {
  final problem = ValueNotifier<String?>(
    issue == null ? null : choiceProblem(issue.issue, issue.place),
  );

  Future<ChosenPlace?> choose(BackupPlace place) async {
    problem.value = null;
    if (place == BackupPlace.server) return (place: place, reached: null);
    switch (await steps.choose(place)) {
      case final ServerReached reached:
        return (place: place, reached: reached);
      case ServerFailed(:final issue):
        problem.value = choiceProblem(issue, place);
      case _:
    }
    return null;
  }

  return showWorkSheet<ChosenPlace>(
    context,
    title: 'Where to save?',
    builder: (_) => ListenableBuilder(
      listenable: problem,
      builder: (_, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          const Text('All your phones have to use the same place.'),
          if (places.contains(BackupPlace.folder))
            const Text(
              'For iCloud Drive, make a new folder, or choose the one that '
              'your other phone uses.',
            ),
          if (problem.value case final problem?) WorkProblem(problem),
        ],
      ),
    ),
    choices: () => [
      for (final place in places)
        WorkChoice(
          placeChoice(place),
          () => choose(place),
          kind: ZButtonKind.second,
        ),
      const WorkChoice.close('Cancel'),
    ],
  );
}

/// Asks whether to save in a place where nothing is yet. True if so.
Future<bool?> showEmptySheet(
  BuildContext context, {
  required String text,
  required bool isMove,
}) => showWorkSheet<bool>(
  context,
  title: 'Nothing is saved there yet',
  builder: (_) => Text(text),
  choices: () => [
    WorkChoice.close(
      isMove ? 'Save there' : 'Start here',
      answer: true,
      kind: ZButtonKind.main,
    ),
    const WorkChoice.close('Cancel'),
  ],
);
