import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../domain/wording.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/controls.dart';
import '../../ui/surfaces.dart';
import 'running_controller.dart';

/// "Finish": goes to the finish page when every set is logged, else asks.
void askToFinish(BuildContext page, RunningController controller) {
  final sets = [
    for (final exercise in controller.workout?.exercises ?? const [])
      ...exercise.sets,
  ];
  final logged = sets.where((set) => set.logged != null).length;
  final left = sets.length - logged;
  if (logged == 0) {
    _ask(
      page,
      title: 'No sets logged yet',
      text: 'There is nothing to save.',
      buttons: (sheet) => [
        ZButton('Keep going', onPressed: () => Navigator.of(sheet).pop()),
        ZButton(
          'Discard workout',
          kind: ZButtonKind.quiet,
          danger: true,
          onPressed: () => _discard(page, sheet, controller),
        ),
      ],
    );
  } else if (left > 0) {
    _askWithSetsLeft(page, controller, left: left, logged: logged);
  } else if (ModalRoute.of(page)?.isCurrent ?? true) {
    // Not a second time when "Finish" is tapped twice.
    unawaited(Routes.finishWorkout(page));
  }
}

void _askWithSetsLeft(
  BuildContext page,
  RunningController controller, {
  required int left,
  required int logged,
}) => _ask(
  page,
  title: '${countText(left, 'set')} left',
  text: 'Only the sets you logged are saved.',
  buttons: (sheet) => [
    ZButton(
      'Finish workout',
      onPressed: () {
        Navigator.of(sheet).pop();
        unawaited(Routes.finishWorkout(page));
      },
    ),
    ZButton(
      'Keep going',
      kind: ZButtonKind.second,
      onPressed: () => Navigator.of(sheet).pop(),
    ),
    ZButton(
      'Discard workout',
      kind: ZButtonKind.quiet,
      danger: true,
      onPressed: () => _askToDiscard(page, controller, logged),
    ),
  ],
);

/// Discarding logged sets asks once more. The sheet replaces the first one.
void _askToDiscard(
  BuildContext page,
  RunningController controller,
  int logged,
) => _ask(
  page,
  title: 'Discard ${countText(logged, 'logged set')}?',
  buttons: (sheet) => [
    ZButton('Keep going', onPressed: () => Navigator.of(sheet).pop()),
    ZButton(
      'Discard workout',
      kind: ZButtonKind.quiet,
      danger: true,
      onPressed: () => _discard(page, sheet, controller),
    ),
  ],
);

Future<void> _discard(
  BuildContext page,
  BuildContext sheet,
  RunningController controller,
) async {
  // Without a workout the page is empty, and [page] gone, before all is stored.
  final goHome = Routes.homeFrom(page);
  Navigator.of(sheet).pop();
  if (await controller.discard()) goHome();
}

void _ask(
  BuildContext page, {
  required String title,
  required List<Widget> Function(BuildContext sheet) buttons,
  String? text,
}) => unawaited(
  showZSheet<void>(
    page,
    title: title,
    builder: (sheet) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        if (text != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(text, style: ZText.body.copyWith(color: sheet.z.ink)),
          ),
        ...buttons(sheet),
      ],
    ),
  ),
);
