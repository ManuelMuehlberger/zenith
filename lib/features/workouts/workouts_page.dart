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
import 'carry.dart';
import 'folder_stack.dart';
import 'page_cards.dart';
import 'pile.dart';
import 'sheets.dart';
import 'shelves.dart';
import 'workout_card.dart';
import 'workouts_selection.dart';

/// The Workouts tab: the stack of workouts, the folders, and below them an
/// empty workout and the exercise library.
class WorkoutsPage extends StatefulWidget {
  const WorkoutsPage({super.key});

  @override
  State<WorkoutsPage> createState() => _WorkoutsPageState();
}

class _WorkoutsPageState extends State<WorkoutsPage>
    with TickerProviderStateMixin {
  final _selection = WorkoutsSelection();
  late final _carry = Carry(
    vsync: this,
    selection: _selection,
    onMove: (move) => unawaited(_store(move)),
    onNewFolder: _folderFor,
  );
  var _starting = false;

  PlanStore get _plans => AppScope.of(context).plans;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Another tab or page came up below the finger.
    final shows =
        Visibility.of(context) && TickerMode.valuesOf(context).enabled;
    if (!shows) _endCarry();
  }

  void _endCarry() {
    if (_carry.held == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _carry.end();
    });
  }

  @override
  void dispose() {
    _carry.dispose();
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

  /// Stores the new place of a workout or folder and says what happened.
  Future<void> _store(Move move) async {
    final (:text, :failed) = _wordsFor(move);
    try {
      final undo = await switch (move) {
        PlanMove(:final id, :final folderId, :final before) => _plans.movePlan(
          id,
          folderId: folderId,
          before: before,
        ),
        FolderMove(:final id, :final before) => _plans.moveFolder(
          id,
          before: before,
        ),
      };
      if (mounted) showZNote(context, text, onUndo: () => _undo(undo));
    } catch (_) {
      if (mounted) showZNote(context, failed);
    } finally {
      if (mounted) _carry.stored();
    }
  }

  ({String text, String failed}) _wordsFor(Move move) {
    String folder(String? id) =>
        _plans.folders.firstWhere((folder) => folder.id == id).name;
    switch (move) {
      case FolderMove(:final id):
        final name = folder(id);
        return (text: '$name moved', failed: "Couldn't move $name");
      case PlanMove(:final id, :final folderId):
        final plan = _plans.plans.firstWhere((plan) => plan.id == id);
        final known = _plans.folders.any((f) => f.id == plan.folderId);
        final from = known ? plan.folderId : null;
        final where = from == folderId
            ? ''
            : folderId == null
            ? ' out of ${folder(from)}'
            : ' to ${folder(folderId)}';
        return (
          text: '${plan.name} moved$where',
          failed: "Couldn't move ${plan.name}",
        );
    }
  }

  void _undo(Undo undo) {
    if (!mounted) return;
    _carry.slideNext();
    unawaited(takeBack(context, undo));
  }

  /// Names a folder for the workout [id], which then moves into it.
  void _folderFor(String id) => showFolderSheet(
    context,
    _plans,
    onCreated: (folder) => unawaited(_moveInto(folder, id)),
  );

  Future<void> _moveInto(PlanFolder folder, String id) async {
    final name = _plans.plans.where((plan) => plan.id == id).firstOrNull?.name;
    if (name == null) return;
    _carry.slideNext();
    try {
      final undo = await _plans.movePlan(id, folderId: folder.id);
      if (!mounted) return;
      showZNote(
        context,
        '$name moved to ${folder.name}',
        onUndo: () => _undo(() async {
          await undo();
          await _plans.removeFolder(folder.id);
        }),
      );
    } catch (_) {
      if (mounted) showZNote(context, "Couldn't move $name");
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
      listenable: Listenable.merge([stores.plans, stores.profile, _carry]),
      builder: (context, _) => PopScope(
        // Back puts down what is carried.
        canPop: _carry.held == null,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _carry.giveUp();
        },
        child: ZPage(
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
      ),
    );
  }

  Widget _stack(AppStores stores) {
    final plans = stores.plans.plans;
    final shelves = shelvesOf(plans, stores.plans.folders, _carry.pending);
    final (:loose, :folders) = _carry.shelves = shelves;
    final held = _carry.held;
    if (held != null && !_has(shelves, held)) _endCarry();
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
      carry: _carry,
    );

    final children = <Widget>[];
    final leads = <double>[];
    void add(Widget child, double lead) {
      leads.add(lead);
      children.add(child);
    }

    final lowest = loose.where((plan) => plan.id != held?.id).lastOrNull;
    for (final plan in loose) {
      final last = plan == lowest;
      add(
        _LooseCard(key: ValueKey(plan.id), plan, cards, last: last),
        -ZSize.cardCorner,
      );
    }
    const gap = 14.0;
    for (final (:folder, plans: inside) in folders) {
      add(
        FolderStack(
          key: ValueKey('folder ${folder.id}'),
          folder: folder,
          plans: inside,
          cards: cards,
          hint: plans.isNotEmpty,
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
    if (held != null && !held.isFolder) {
      add(
        NewFolderSpot(
          key: const ValueKey('new folder'),
          aimed: _carry.target?.kind == PlaceKind.newFolder,
        ),
        gap,
      );
    }
    add(
      AnimatedOpacity(
        key: const ValueKey('tiles'),
        opacity: held == null ? 1 : 0.35,
        duration: ZMotion.calm(context) ? Duration.zero : ZMotion.sheet,
        child: BottomTiles(
          onEmpty: () => unawaited(_start()),
          onExercises: () => unawaited(Routes.exerciseLibrary(context)),
        ),
      ),
      gap,
    );
    return IgnorePointer(
      ignoring: held != null,
      child: PileColumn(
        key: _carry.page,
        leads: leads,
        // The cards pushed together at the top come apart.
        piled: held == null ? loose.length : 0,
        hidden: held == null ? null : _hiddenOf(shelves, held),
        slot: held == null ? null : _slotOf(shelves, held),
        turn: _carry.turn,
        children: children,
      ),
    );
  }

  bool _has(Shelves shelves, Held held) => held.isFolder
      ? shelves.folders.any((shelf) => shelf.folder.id == held.id)
      : [
          shelves.loose,
          for (final shelf in shelves.folders) shelf.plans,
        ].any((plans) => plans.any((plan) => plan.id == held.id));

  int? _hiddenOf(Shelves shelves, Held held) {
    final ids = [
      for (final plan in shelves.loose) plan.id,
      if (held.isFolder)
        for (final shelf in shelves.folders) shelf.folder.id,
    ];
    final at = ids.indexOf(held.id);
    return at < 0 ? null : at;
  }

  /// The room for what is carried, among the folders or the workouts outside
  /// of them. Only the lowest of those has no card that reaches over it.
  PileSlot? _slotOf(Shelves shelves, Held held) {
    if (held.isFolder) {
      final ids = [for (final shelf in shelves.folders) shelf.folder.id];
      return (
        index: shelves.loose.length + _carry.childAt(ids, folders: true),
        lead: 14,
        height: held.size.height,
      );
    }
    if (!_carry.looseOpen) return null;
    final ids = [for (final plan in shelves.loose) plan.id];
    final at = _carry.childAt(ids);
    return at == ids.length
        ? (index: at, lead: 0, height: held.size.height)
        : (
            index: at,
            lead: -ZSize.cardCorner,
            height: held.size.height + ZSize.cardCorner,
          );
  }
}

/// A card outside of the folders, which lies in the pile.
class _LooseCard extends StatelessWidget {
  const _LooseCard(this.plan, this.cards, {required this.last, super.key});
  final WorkoutPlan plan;
  final CardContext cards;

  /// Nothing covers its end.
  final bool last;

  @override
  Widget build(BuildContext context) {
    // Built once, so that opening a card does not build it again from here.
    final card = WorkoutCard(
      plan: plan,
      cards: cards,
      tail: last ? 0 : ZSize.cardCorner,
      foot: last ? 16 : 44,
    );
    return SelectionBuilder<bool>(
      selection: cards.selection,
      select: () => cards.selection.openPlan == plan.id,
      builder: (context, open) => PileKeepEnd(whole: open, child: card),
    );
  }
}
