import 'dart:async';

import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:logging/logging.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../app/open_workout.dart';
import '../../app/routes.dart';
import '../../domain/history.dart';
import '../../domain/insights.dart';
import '../../domain/stores.dart';
import '../../domain/wording.dart';
import '../../theme/palettes.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/amounts.dart';
import '../../ui/awards.dart';
import '../../ui/controls.dart';
import '../../ui/cover.dart';
import '../../ui/haptics.dart';
import '../../ui/icons.dart';
import '../../ui/surfaces.dart';
import 'finish_data.dart';
import 'finish_draft.dart';
import 'finish_opening.dart';
import 'highlight_cards.dart';
import 'keep_card.dart';
import 'keep_plan.dart';
import 'mood_card.dart';
import 'new_medal_view.dart';
import 'results_card.dart';
import 'reveal.dart';
import 'summary_card.dart';
import 'weight_card.dart';

/// What the sheet behind "Back" offers.
enum _Leave { save, train, discard }

/// The end of a workout: what was done, how it felt, and "Done", which saves.
class FinishPage extends StatefulWidget {
  const FinishPage({this.minutes, super.key});

  /// The time of a workout that was over before now. It can be changed here.
  final int? minutes;

  @override
  State<FinishPage> createState() => _FinishPageState();
}

class _FinishPageState extends State<FinishPage>
    with SingleTickerProviderStateMixin {
  final _logger = Logger('FinishPage');
  final OpeningKeys _keys = (
    card: GlobalKey(),
    cover: GlobalKey(),
    title: GlobalKey(),
    stats: GlobalKey(),
  );
  late final _reveal = AnimationController(vsync: this, duration: revealTime)
    ..addListener(_followDisc);
  final _disc = ValueNotifier(DiscPhase.landed);
  late final AppStores _stores;
  FinishData? _data;
  FinishDraft? _draft;
  var _read = false;
  var _opening = false;
  var _saving = false;

  /// The medal the saved workout reached, shown before Home.
  Award? _reached;

  /// What became of the plan, told on Home.
  KeptNote? _note;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_read) _open();
    // Less motion can be asked for while the opening plays.
    if (_opening && ZMotion.calm(context)) _showEnd();
  }

  void _open() {
    _read = true;
    _stores = AppScope.of(context);
    final data = _data = FinishData.read(_stores, minutes: widget.minutes);
    if (data == null) return;
    final draft = _draft = FinishDraft.of(_stores.session, data.workout.id);
    // A time typed before the workout was left does not count anymore.
    if (widget.minutes != null) draft.minutes.value = null;
    final first = !draft.opened;
    draft.opened = true;
    if (first && data.jump != null) _announce(data.jump!);
    _opening = first && !ZMotion.calm(context);
    if (_opening) {
      _disc.value = DiscPhase.waiting;
    } else {
      _reveal.value = 1;
      if (first) unawaited(Haptics.heavyImpact());
    }
  }

  void _announce(FinishJump jump) =>
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final gain = jumpText(jump.percent).replaceFirst('+', 'plus ');
        SemanticsService.sendAnnouncement(
          View.of(context),
          '${jump.exercise}, $gain',
          Directionality.of(context),
        );
      });

  void _followDisc() {
    if (_disc.value == DiscPhase.landed) return;
    _disc.value = _reveal.isCompleted
        ? DiscPhase.landed
        : revealed(_reveal.value, ZMotion.folder, ZMotion.drop) > 0
        ? DiscPhase.dropping
        : DiscPhase.waiting;
  }

  /// Everything in place at once.
  void _showEnd() {
    _reveal.value = 1;
    _disc.value = DiscPhase.landed;
    _opening = false;
  }

  /// "Back" does not leave on its own: an open keyboard closes first, else a
  /// sheet asks whether the workout is done.
  Future<void> _askLeave() async {
    if (_saving || !(ModalRoute.of(context)?.isCurrent ?? true)) return;
    final focused = FocusManager.instance.primaryFocus;
    if (focused?.context?.findAncestorWidgetOfExactType<EditableText>() !=
        null) {
      // Android hides the keyboard on Back and leaves the field focused. Then
      // there is nothing to close. The page's scaffold consumes the insets.
      final shown = View.of(context).viewInsets.bottom > 0;
      focused!.unfocus();
      if (shown) return;
    }
    final workout = _data!.workout;
    final minutes = _draft!.minutes.value ?? workout.minutes;
    final choice = await showZSheet<_Leave>(
      context,
      title: 'Is ${workout.name} done?',
      builder: (sheet) => _leaveChoices(
        sheet,
        '${countText(minutes, 'minute')}, '
        '${countText(workout.setCount, 'set')}',
      ),
    );
    if (!mounted) return;
    switch (choice) {
      case null:
        break;
      case _Leave.save:
        await _save();
      case _Leave.train:
        Navigator.of(context).pop();
      case _Leave.discard:
        await _discard();
    }
  }

  Widget _leaveChoices(BuildContext sheet, String done) {
    void close(_Leave choice) => Navigator.of(sheet).pop(choice);
    return sheetButtons([
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Text(done, style: ZText.small.copyWith(color: sheet.z.inkSoft)),
      ),
      ZButton('Save and close', onPressed: () => close(_Leave.save)),
      ZButton(
        'Keep training',
        kind: ZButtonKind.second,
        onPressed: () => close(_Leave.train),
      ),
      ZButton(
        'Discard workout',
        kind: ZButtonKind.quiet,
        danger: true,
        onPressed: () => close(_Leave.discard),
      ),
    ]);
  }

  /// Asks once more for logged sets, as the running workout does.
  Future<void> _discard() async {
    final running = _stores.session.current;
    final logged = running == null ? 0 : loggedSetCount(running);
    if (logged > 0 && await askToDiscardSets(context, logged) == null) return;
    if (!mounted || _saving) return;
    _saving = true;
    final goHome = Routes.homeFrom(context);
    try {
      await _stores.session.discard();
    } catch (error, stackTrace) {
      const failure = "Couldn't discard the workout";
      _logger.severe(failure, error, stackTrace);
      _saving = false;
      if (mounted) showZNote(context, failure);
      return;
    }
    goHome();
  }

  Future<void> _save() async {
    // Saves once, also when "Done" is tapped twice.
    if (_saving) return;
    _saving = true;
    final PastWorkout saved;
    final kept = Set.of(_draft!.kept.value);
    try {
      saved = await _stores.session.finish(
        _draft!.details(_data!.workout.minutes),
      );
    } catch (error, stackTrace) {
      _logger.severe("Couldn't save the workout", error, stackTrace);
      _saving = false;
      if (mounted) showZNote(context, "Couldn't save the workout");
      return;
    }
    if (_data!.keep case final keep?) {
      _note = await keepInPlan(_stores.plans, keep, kept);
    }
    if (!mounted) return;
    final reached = _rarestOf(saved);
    if (reached == null) return _leave();
    setState(() => _reached = reached);
  }

  void _leave() {
    final overlay = Overlay.of(context, rootOverlay: true);
    Routes.home(context);
    _note?.call(overlay);
  }

  /// The rarest medal of [saved] that gets a screen of its own. New bests and
  /// the first workout already stand on this page.
  Award? _rarestOf(PastWorkout saved) {
    // Asked after saving, so that a body weight entered here counts.
    final reached = _stores.insights.summary(saved).milestones;
    return AchievementData.reachedBy(
      _stores,
      reached,
    ).where((a) => a.kind != AwardKind.workouts || a.value != '1').firstOrNull;
  }

  /// The medal of the tile. Nothing is saved for it.
  Award _medalOf(FinishData data) {
    if (!data.isFirst) {
      return AchievementData.recordOf(_stores, data.summary.newBests.first);
    }
    final day = data.workout.startedAt;
    return AchievementData.reachedBy(
      _stores,
      WorkoutMilestones(
        workouts: [Milestone(target: 1, current: 1, reachedOn: day)],
        first: day,
      ),
    ).single;
  }

  Future<void> _changeMinutes() async {
    final draft = _draft!;
    final minutes = await showWorkoutTimeSheet(
      context,
      draft.minutes.value ?? _data!.workout.minutes,
    );
    if (minutes != null) draft.minutes.value = minutes;
  }

  @override
  void dispose() {
    _reveal.dispose();
    _disc.dispose();
    super.dispose();
  }

  Widget _header() => Container(
    constraints: const BoxConstraints(minHeight: ZSize.header),
    padding: const EdgeInsets.fromLTRB(6, 10, ZSize.margin, 10),
    alignment: Alignment.centerLeft,
    child: ZIconButton(
      ZIcon.back,
      label: 'Back',
      onPressed: () => unawaited(Navigator.of(context).maybePop()),
    ),
  );

  @override
  Widget build(BuildContext context) {
    if (_reached case final reached?) {
      return NewMedalView(award: reached, onContinue: _leave);
    }
    final data = _data;
    if (data == null) {
      return ZPage(
        header: _header(),
        children: const [Center(child: Text('No workout is running'))],
      );
    }
    return _asking(
      Stack(
        fit: StackFit.expand,
        children: [
          ExcludeSemantics(
            excluding: _opening,
            child: _dismissing(_page(data)),
          ),
          if (_opening) _openingOf(data),
        ],
      ),
    );
  }

  /// The back gesture and Escape ask as the arrow does.
  Widget _asking(Widget page) => PopScope(
    canPop: false,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) unawaited(_askLeave());
    },
    child: CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): () =>
            unawaited(_askLeave()),
      },
      // A scope, so that Escape still arrives after the note field.
      child: FocusScope(autofocus: true, child: _swipeable(page)),
    ),
  );

  /// The iPhone has no swipe back from a page that must not be popped, so its
  /// left edge is watched here.
  Widget _swipeable(Widget page) {
    if (Theme.of(context).platform != TargetPlatform.iOS) return page;
    return Stack(
      fit: StackFit.expand,
      children: [
        page,
        Positioned(
          left: 0,
          top: 0,
          bottom: 0,
          width: 20,
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            excludeFromSemantics: true,
            onHorizontalDragEnd: (drag) {
              if ((drag.primaryVelocity ?? 0) > 0) unawaited(_askLeave());
            },
          ),
        ),
      ],
    );
  }

  /// A tap beside the note field or a drag of the page puts the keyboard away.
  Widget _dismissing(Widget page) {
    void unfocus() => FocusManager.instance.primaryFocus?.unfocus();
    return NotificationListener<ScrollStartNotification>(
      onNotification: (scroll) {
        if (scroll.dragDetails != null) unfocus();
        return false;
      },
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        excludeFromSemantics: true,
        onTap: unfocus,
        child: page,
      ),
    );
  }

  Widget _page(FinishData data) {
    final draft = _draft!;
    // Above the keyboard "Done" would look as if it ends typing, but it saves.
    final typing = MediaQuery.viewInsetsOf(context).bottom > 0;
    return ZPage(
      header: _header(),
      bottom: typing
          ? null
          : SlideUp(
              reveal: _reveal,
              child: ZButton('Done', onPressed: () => unawaited(_save())),
            ),
      children: [
        _summary(data, draft),
        ValueListenableBuilder(
          valueListenable: _disc,
          builder: (context, disc, _) => Highlights(
            data: data,
            reveal: _reveal,
            disc: disc,
            onMedal: () => showMedalSheet(context, _medalOf(data)),
          ),
        ),
        if (data.summary.changes.isNotEmpty)
          Rise(
            reveal: _reveal,
            order: 2,
            child: ResultsCard(data: data),
          ),
        if (data.keep case final keep?)
          Rise(
            reveal: _reveal,
            order: 3,
            child: KeepCard(keep: keep, draft: draft),
          ),
        Rise(
          reveal: _reveal,
          order: 3,
          child: MoodCard(draft: draft),
        ),
        Rise(
          reveal: _reveal,
          order: 4,
          child: WeightCard(data: data, draft: draft),
        ),
      ],
    );
  }

  CoverLook _look(FinishData data) =>
      context.art.covers.looks[data.workout.color.index];

  /// Kept in place but not drawn while the opening shows its own.
  Widget _later(Key key, Widget child) => Visibility(
    visible: !_opening,
    maintainSize: true,
    maintainAnimation: true,
    maintainState: true,
    child: KeyedSubtree(key: key, child: child),
  );

  Widget _summary(FinishData data, FinishDraft draft) => KeyedSubtree(
    key: _keys.card,
    child: SummaryCard(
      name: data.workout.name,
      look: _look(data),
      title: _later(
        _keys.title,
        SummaryTitle(
          name: data.workout.name,
          date: data.date,
          look: _look(data),
        ),
      ),
      cover: _later(
        _keys.cover,
        WorkoutCover(data.cover, size: ZSize.coverOnPlan),
      ),
      stats: _later(
        _keys.stats,
        ValueListenableBuilder(
          valueListenable: draft.minutes,
          builder: (context, minutes, _) => SummaryStats(
            minutes: minutes ?? data.workout.minutes,
            sets: data.workout.setCount,
            lifted: data.liftedAfter(data.workout.setCount),
            unit: data.unit.name,
            look: _look(data),
            onEditMinutes: () => unawaited(_changeMinutes()),
          ),
        ),
      ),
    ),
  );

  Widget _openingOf(FinishData data) {
    final total = data.workout.setCount;
    final minutes = _draft!.minutes.value ?? data.workout.minutes;
    // The name is set larger under the large cover.
    final large = ZText.number.copyWith(height: ZText.title.height);
    return FinishOpening(
      spec: data.cover,
      gold: data.jump?.piece,
      jump: data.jump == null
          ? null
          : JumpWords(
              exercise: data.jump!.exercise,
              gain: jumpText(data.jump!.percent),
              look: _look(data),
            ),
      sets: total,
      keys: _keys,
      title: (shrink) => SummaryTitle(
        name: data.workout.name,
        date: data.date,
        look: _look(data),
        style: TextStyle.lerp(large, ZText.title, shrink)!,
      ),
      stats: (sets, {required moving}) => SummaryStats(
        minutes: total == 0 ? minutes : (minutes * sets / total).round(),
        sets: sets,
        lifted: data.liftedAfter(sets),
        unit: data.unit.name,
        look: _look(data),
        editable: moving,
        inColumns: !moving,
      ),
      onReveal: () => unawaited(_reveal.forward()),
      onDone: ({required skipped}) => setState(() {
        if (skipped) {
          _showEnd();
        } else {
          _opening = false;
        }
      }),
    );
  }
}
