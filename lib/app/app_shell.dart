import 'dart:async';

import 'package:logging/logging.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/session.dart';
import '../domain/stores.dart';
import '../features/home/home_page.dart';
import '../features/insights/insights_page.dart';
import '../features/workouts/workouts_page.dart';
import '../theme/zenith_tokens.dart';
import '../ui/navigation.dart';
import '../ui/surfaces.dart';
import 'app_scope.dart';
import 'app_state.dart';
import 'live_running_bar.dart';
import 'open_workout.dart';
import 'routes.dart';
import 'running_pull.dart';
import 'running_route.dart';

/// The three tabs with the running bar and the tab bar below them.
class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  /// Each page takes its own as primary, so that it can be sent to the top.
  final _scrolls = [for (final _ in ZTab.values) ScrollController()];
  final _tabs = [for (final _ in ZTab.values) GlobalKey()];
  final _logger = Logger('AppShell');
  late final AppLifecycleListener _lifecycle;
  AppStores? _stores;

  /// The stored workout may arrive after the first frame. It is looked at once.
  var _waiting = true;

  /// The open workout is being looked at, or asked about.
  var _looking = false;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onResume: () {
        _lookAtOpenWorkout();
        // A scale may have written a weight meanwhile.
        unawaited(_stores!.health?.sync());
      },
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final stores = AppScope.of(context);
    if (stores == _stores) return;
    _stores?.session.removeListener(_firstWorkout);
    _stores?.liveTarget?.removeListener(_openedFromCard);
    _stores = stores;
    stores.session.addListener(_firstWorkout);
    stores.liveTarget?.addListener(_openedFromCard);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _firstWorkout();
      if (mounted) _openedFromCard();
    });
  }

  void _firstWorkout() {
    if (!_waiting || !mounted || _stores!.session.current == null) return;
    _waiting = false;
    _lookAtOpenWorkout();
  }

  void _openedFromCard() {
    final target = _stores!.liveTarget;
    if (target?.value == null) return;
    if (_stores!.session.current == null) {
      target!.value = null;
    } else if (!_waiting) {
      // The first look comes by itself.
      _lookAtOpenWorkout();
    }
  }

  void _lookAtOpenWorkout() => unawaited(_look());

  Future<void> _look() async {
    if (_looking) return;
    _looking = true;
    try {
      // What was logged on the lock screen counts before anything is decided.
      final isComplete = await _catchUp();
      if (!mounted) return;
      final asked = isComplete && await _askIfAbandoned();
      if (!mounted) return;
      if (asked || _stores!.session.current == null) {
        _stores!.liveTarget?.value = null;
      } else {
        _followCard();
      }
    } finally {
      _looking = false;
    }
  }

  /// False if a set from the live card is still missing in the workout.
  Future<bool> _catchUp() async {
    try {
      await _stores!.session.catchUp();
      return true;
    } catch (error, stackTrace) {
      const failure = "Couldn't save the last sets";
      _logger.severe(failure, error, stackTrace);
      if (mounted) showZNote(context, failure);
      return false;
    }
  }

  /// Goes where a tap on the live card leads.
  void _followCard() {
    final target = _stores!.liveTarget;
    final to = target?.value;
    if (to == null) return;
    // The page of the workout opens its sheet itself and takes the target back.
    if (to != LiveTarget.addExercise) target!.value = null;
    if (!RunningWorkoutRoute.isOpen) {
      unawaited(Routes.runningWorkout(context, toTabs: true));
    } else if (to != LiveTarget.workout) {
      Navigator.of(context).popUntil((route) => route is RunningWorkoutRoute);
    }
    if (to == LiveTarget.finish) unawaited(Routes.finishWorkout(context));
  }

  /// Long after the last set the workout is not simply shown as running. False
  /// when it is not that long ago.
  Future<bool> _askIfAbandoned() async {
    final stores = _stores!;
    final withSets = abandonedWithSets(stores.session, stores.now());
    if (withSets == null) return false;
    var failure = "Couldn't discard the workout";
    try {
      if (!withSets) {
        // Its page would stay behind empty.
        if (!ModalRoute.of(context)!.isCurrent) Routes.home(context);
        await stores.session.discard();
        return true;
      }
      final choice = await askAboutAbandoned(
        context,
        stores.session.current!,
        stores.now(),
      );
      if (!mounted || stores.session.current == null) return true;
      switch (choice) {
        case null:
          break;
        case OpenWorkoutChoice.resume:
          unawaited(Routes.runningWorkout(context, toTabs: true));
        case OpenWorkoutChoice.finish:
          failure = "Couldn't save the workout";
          await finishOpenWorkout(stores);
        case OpenWorkoutChoice.discard:
          await stores.session.discard();
      }
    } catch (error, stackTrace) {
      _logger.severe(failure, error, stackTrace);
      if (mounted) showZNote(context, failure);
    }
    return true;
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _stores?.session.removeListener(_firstWorkout);
    _stores?.liveTarget?.removeListener(_openedFromCard);
    for (final scroll in _scrolls) {
      scroll.dispose();
    }
    super.dispose();
  }

  void _select(ZTab tab) {
    final selected = AppState.of(context).tab;
    if (tab != selected.value) {
      selected.value = tab;
      return;
    }
    final scroll = _scrolls[tab.index];
    if (!scroll.hasClients) return;
    if (ZMotion.calm(context)) {
      scroll.jumpTo(0);
    } else {
      unawaited(
        scroll.animateTo(0, duration: ZMotion.card, curve: ZMotion.settle),
      );
    }
  }

  /// Whether something open on the page of [tab], like the timeframe choice,
  /// takes this back gesture for itself.
  bool _takenByPage(ZTab tab) {
    var taken = false;
    void look(Element element) {
      if (element.widget case final PopScope<Object?> scope) {
        if (!scope.canPop) taken = true;
      }
      if (!taken) element.visitChildren(look);
    }

    _tabs[tab.index].currentContext?.visitChildElements(look);
    return taken;
  }

  @override
  Widget build(BuildContext context) {
    final state = AppState.of(context);
    final session = _stores!.session;
    return ListenableBuilder(
      listenable: Listenable.merge([state.tab, session]),
      builder: (context, _) => PopScope(
        // Back leads to Home first, and from there out of the app.
        canPop: state.tab.value == ZTab.home,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop && !_takenByPage(state.tab.value)) {
            state.tab.value = ZTab.home;
          }
        },
        child: RunningPull(
          session: session,
          child: Scaffold(
            backgroundColor: context.z.page,
            body: Column(
              children: [
                Expanded(
                  // The bars below already keep clear of the bottom edge.
                  child: MediaQuery.removePadding(
                    context: context,
                    removeBottom: true,
                    child: _pagesUnderBar(state.tab.value, session.current),
                  ),
                ),
                ZNoteFloor(
                  child: ZTabBar(
                    selected: state.tab.value,
                    onSelected: _select,
                    joined: session.current != null,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// The pages reach down under the running bar, so that they show beside its
  /// round corners. Their bottom padding is what the bar covers.
  Widget _pagesUnderBar(ZTab tab, RunningWorkout? workout) => Scaffold(
    backgroundColor: context.z.page,
    extendBody: true,
    body: Builder(builder: (context) => _pages(context, tab)),
    bottomNavigationBar: workout == null
        ? null
        : ZNoteFloor(
            child: RunningBarAnchor(
              child: RunningPullHandle(
                builder: (open) => LiveRunningBar(
                  workout: workout,
                  session: _stores!.session,
                  now: _stores!.now,
                  onTap: open,
                ),
              ),
            ),
          ),
  );

  Widget _pages(BuildContext context, ZTab tab) {
    const pages = [HomePage(), WorkoutsPage(), InsightsPage()];
    return IndexedStack(
      index: tab.index,
      children: [
        for (final (index, page) in pages.indexed)
          PrimaryScrollController(
            key: _tabs[index],
            controller: _scrolls[index],
            child: page,
          ),
      ],
    );
  }
}
