import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../app/routes.dart';
import '../../app/start_workout.dart';
import '../../domain/plan.dart';
import '../../domain/profile.dart';
import '../../domain/set_start.dart';
import '../../domain/stores.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/controls.dart';
import '../../ui/first_workout.dart';
import '../../ui/icons.dart';
import '../../ui/surfaces.dart';
import 'folder_stack.dart';
import 'page_cards.dart';
import 'pile.dart';
import 'sheets.dart';
import 'workout_card.dart';
import 'workouts_selection.dart';

/// The Workouts tab: the stack of workouts, the folders, and below them an
/// empty workout and the exercise library.
class WorkoutsPage extends StatefulWidget {
  const WorkoutsPage({super.key});

  @override
  State<WorkoutsPage> createState() => _WorkoutsPageState();
}

class _WorkoutsPageState extends State<WorkoutsPage> {
  final _selection = WorkoutsSelection();
  var _starting = false;

  @override
  void dispose() {
    _selection.dispose();
    super.dispose();
  }

  Future<void> _start([WorkoutPlan? plan]) async {
    if (_starting) return;
    _starting = true;
    try {
      await startWorkout(context, plan: plan);
    } catch (_) {
      if (mounted) showZNote(context, "Couldn't start the workout");
    } finally {
      _starting = false;
    }
  }

  void _create() => unawaited(Routes.plan(context, null));

  void _newFolder(PlanStore store) => showFolderSheet(
    context,
    store,
    onCreated: (folder) {
      if (mounted) _selection.showFolder(folder.id);
    },
  );

  @override
  Widget build(BuildContext context) {
    final stores = AppScope.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge([stores.plans, stores.profile]),
      builder: (context, _) => ZPage(
        inTab: true,
        header: ZHeader(
          title: 'Workouts',
          back: false,
          trailing: ZIconButton(
            ZIcon.add,
            label: 'New workout or folder',
            filled: true,
            onPressed: () => showCreateSheet(
              context,
              onWorkout: _create,
              onFolder: () => _newFolder(stores.plans),
            ),
          ),
        ),
        children: [_stack(stores)],
      ),
    );
  }

  Widget _stack(AppStores stores) {
    final plans = stores.plans.plans;
    final folders = stores.plans.folders;
    final known = {for (final folder in folders) folder.id};
    final loose = [
      for (final plan in plans)
        if (!known.contains(plan.folderId)) plan,
    ];
    _selection.first = loose.firstOrNull?.id;
    final unit = stores.profile.profile?.unit ?? WeightUnit.kg;
    final CardContext cards = (
      selection: _selection,
      unit: unit,
      next: nextSetsOf(
        stores.history.workouts,
        unit,
        dumbbells: stores.profile.profile?.dumbbells,
      ),
      today: stores.now(),
      onStart: (plan) => unawaited(_start(plan)),
      onEdit: (plan) => unawaited(Routes.plan(context, plan.id)),
    );

    final children = <Widget>[];
    final leads = <double>[];
    void add(Widget child, double lead) {
      leads.add(children.isEmpty ? 0 : lead);
      children.add(child);
    }

    for (final (i, plan) in loose.indexed) {
      final last = i == loose.length - 1;
      add(
        WorkoutCard(
          key: ValueKey(plan.id),
          plan: plan,
          cards: cards,
          tail: last ? 0 : ZSize.cardCorner,
          foot: last ? 16 : 44,
        ),
        -ZSize.cardCorner,
      );
    }
    const gap = 14.0;
    for (final folder in folders) {
      add(
        FolderStack(
          key: ValueKey('folder ${folder.id}'),
          folder: folder,
          plans: [
            for (final plan in plans)
              if (plan.folderId == folder.id) plan,
          ],
          cards: cards,
          onEdit: () => showFolderSheet(context, stores.plans, folder: folder),
        ),
        gap,
      );
    }
    if (plans.isEmpty) {
      add(
        FirstWorkoutCard(
          key: const ValueKey('first'),
          plans: stores.plans,
          onCreate: _create,
        ),
        gap,
      );
    }
    add(
      BottomTiles(
        key: const ValueKey('tiles'),
        onEmpty: () => unawaited(_start()),
        onExercises: () => unawaited(Routes.exerciseLibrary(context)),
      ),
      gap,
    );
    return PileColumn(leads: leads, piled: loose.length, children: children);
  }
}
