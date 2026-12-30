import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../app/routes.dart';
import '../../domain/exercise.dart';
import '../../domain/muscle.dart';
import '../../domain/profile.dart';
import '../../domain/set_kind.dart';
import '../../domain/wording.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/controls.dart';
import '../../ui/dashes.dart';
import '../../ui/icons.dart';
import '../../ui/surfaces.dart';
import '../../ui/text_scale.dart';
import 'browser_controller.dart';
import 'exercise_row.dart';
import 'filter_bar.dart';

/// add: several can be chosen. swap: a tap chooses one. library: a tap opens
/// the info.
enum BrowserMode { add, swap, library }

/// Search, filters and the list of all exercises. It has its own scrolling,
/// because hundreds of rows in one card have to be built lazily.
class ExerciseBrowser extends StatefulWidget {
  const ExerciseBrowser({
    required this.mode,
    this.replacing,
    this.unavailable = const {},
    super.key,
  });
  final BrowserMode mode;

  /// The exercise that is switched out in a workout, and what is in the workout
  /// already and cannot be chosen.
  final String? replacing;
  final Set<String> unavailable;

  @override
  State<ExerciseBrowser> createState() => _ExerciseBrowserState();
}

class _ExerciseBrowserState extends State<ExerciseBrowser> {
  BrowserController? _controller;
  final _search = TextEditingController();
  final _scroll = ScrollController();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final store = AppScope.of(context).exercises;
    if (_controller?.store == store) return;
    _controller?.dispose();
    _controller = BrowserController(
      store,
      replacing: widget.replacing,
      unavailable: widget.unavailable,
    );
  }

  @override
  void dispose() {
    _controller?.dispose();
    _search.dispose();
    _scroll.dispose();
    super.dispose();
  }

  BrowserController get _list => _controller!;

  void _toTop() {
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  void _clear() {
    _search.clear();
    _list.clearFilters();
    _toTop();
  }

  void _open(String id) {
    switch (widget.mode) {
      case BrowserMode.add:
        _list.toggle(id);
      case BrowserMode.swap:
        Navigator.of(context).pop([id]);
      case BrowserMode.library:
        unawaited(Routes.exerciseInfo(context, id));
    }
  }

  /// A new exercise is taken right away where exercises are being chosen.
  Future<void> _create() async {
    final text = _list.text.trim();
    final id = await Routes.ownExercise(
      context,
      name: text.isEmpty ? '' : text[0].toUpperCase() + text.substring(1),
    );
    if (id == null || !mounted) return;
    _clear();
    if (widget.mode != BrowserMode.library) _open(id);
  }

  Widget _centred(Widget child) => Align(
    alignment: Alignment.topCenter,
    heightFactor: 1,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: ZSize.maxContentWidth),
      child: child,
    ),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: context.z.page,
    body: SafeArea(
      bottom: false,
      child: ListenableBuilder(
        listenable: _list,
        builder: (context, _) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _centred(
              ZHeader(
                title: switch (widget.mode) {
                  BrowserMode.add => 'Add exercises',
                  BrowserMode.swap when widget.replacing != null =>
                    'Switch out for',
                  BrowserMode.swap => 'Swap exercise',
                  BrowserMode.library => 'Exercises',
                },
              ),
            ),
            _centred(_filters()),
            Expanded(child: _results(context)),
            if (_list.picked.isNotEmpty) _bottom(context),
          ],
        ),
      ),
    ),
  );

  /// Less than this above the keyboard has no room for the pictures.
  static const _roomForParts = 500.0;

  Widget _filters() {
    // Of the page: below the scaffold the keyboard is taken off already.
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    final profile = AppScope.of(context).profile.profile;
    return FilterBar(
      controller: _list,
      search: _search,
      onChanged: _toTop,
      shape: profile?.figure ?? FigureShape.female,
      roomy:
          keyboard == 0 ||
          MediaQuery.sizeOf(context).height - keyboard >= _roomForParts,
    );
  }

  /// Scrolling down the list gives it the room of the pictures.
  bool _scrolled(ScrollUpdateNotification scroll) {
    final at = scroll.metrics;
    // Not by a bounce past the end of a list that does not scroll that far.
    if (scroll.depth == 0 &&
        (scroll.scrollDelta ?? 0) > 0 &&
        math.min(at.pixels, at.maxScrollExtent) > ZSize.margin * 2) {
      _list.closeParts();
    }
    return false;
  }

  Widget _results(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final side = math.max(
        ZSize.margin,
        (constraints.maxWidth - ZSize.maxContentWidth) / 2,
      );
      return NotificationListener<ScrollUpdateNotification>(
        onNotification: _scrolled,
        child: _scroller(context, side),
      );
    },
  );

  Widget _scroller(BuildContext context, double side) => CustomScrollView(
    controller: _scroll,
    keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
    slivers: [
      if (_list.hits.isEmpty)
        _card(side, SliverToBoxAdapter(child: _nothing()))
      else
        ..._sections(side),
      if (widget.mode == BrowserMode.library)
        SliverPadding(
          padding: EdgeInsets.symmetric(horizontal: side),
          sliver: _deleted(),
        ),
      SliverPadding(
        padding: EdgeInsets.fromLTRB(
          side,
          ZSize.gap,
          side,
          16 + MediaQuery.paddingOf(context).bottom,
        ),
        sliver: SliverToBoxAdapter(child: _createButton()),
      ),
    ],
  );

  /// One card of rows.
  Widget _card(double side, Widget rows) => SliverPadding(
    padding: EdgeInsets.symmetric(horizontal: side),
    sliver: DecoratedSliver(
      decoration: BoxDecoration(
        color: context.z.card,
        borderRadius: const BorderRadius.all(Radius.circular(ZSize.cardCorner)),
      ),
      sliver: SliverPadding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        sliver: rows,
      ),
    ),
  );

  /// The list, in what replaces an exercise with a heading over each group.
  List<Widget> _sections(double side) {
    final added = _list.picked.toSet();
    final last = _lastTimes();
    return [
      for (final (index, section) in _list.sections.indexed) ...[
        if (section.title case final title?)
          SliverPadding(
            padding: EdgeInsets.symmetric(horizontal: side),
            sliver: SliverToBoxAdapter(
              child: _heading(title, first: index == 0),
            ),
          ),
        _card(side, _rows(section.exercises, added, last)),
      ],
    ];
  }

  Widget _heading(String title, {required bool first}) => Padding(
    padding: EdgeInsets.fromLTRB(6, first ? 2 : ZSize.gap + 4, 6, 8),
    child: Semantics(header: true, child: Text(title, style: ZText.label)),
  );

  /// `Last time 30 kg × 10` for each exercise done before, when one is being
  /// switched out.
  Map<String, String> _lastTimes() {
    if (widget.replacing == null) return const {};
    final stores = AppScope.of(context);
    final unit = stores.profile.profile?.unit ?? WeightUnit.kg;
    final lines = <String, String>{};
    for (final workout in stores.history.workouts) {
      for (final done in workout.exercises) {
        final normal = measuredSets(done.sets);
        if (normal.isEmpty) continue;
        final set = setText(
          normal.last,
          unit,
          equipment: done.exercise.equipment,
        );
        lines.putIfAbsent(done.exercise.id, () => 'Last time $set');
      }
    }
    return lines;
  }

  Widget _rows(
    List<ExerciseInfo> exercises,
    Set<String> added,
    Map<String, String> last,
  ) => SliverList.builder(
    itemCount: exercises.length,
    itemBuilder: (context, index) {
      final exercise = exercises[index];
      final taken = widget.unavailable.contains(exercise.id);
      return ExerciseRow(
        key: ValueKey(exercise.id),
        exercise: exercise,
        added: widget.mode == BrowserMode.add
            ? added.contains(exercise.id)
            : null,
        onInfo: widget.mode == BrowserMode.library
            ? null
            : () => unawaited(Routes.exerciseInfo(context, exercise.id)),
        detail: taken ? 'In this workout' : last[exercise.id],
        onTap: taken ? null : () => _open(exercise.id),
      );
    },
  );

  /// What was deleted, at the end of the list, to bring it back.
  Widget _deleted() {
    final gone = _list.deleted;
    return SliverList.builder(
      itemCount: gone.length,
      itemBuilder: (context, index) => Padding(
        key: ValueKey('deleted ${gone[index].id}'),
        padding: const EdgeInsets.only(top: ZSize.gap),
        child: _DeletedCard(
          name: gone[index].name,
          onBringBack: () => unawaited(_bringBack(gone[index].id)),
        ),
      ),
    );
  }

  Future<void> _bringBack(String id) async {
    try {
      await _list.store.bringBack(id);
    } catch (_) {
      if (mounted) showZNote(context, "Couldn't bring back the exercise");
    }
  }

  Widget _nothing() => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 22),
    child: SizedBox(
      width: double.infinity,
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 12,
        runSpacing: 12,
        children: [
          const Text('No exercises found', style: ZText.body),
          ZSmallButton('Clear filters', onPressed: _clear),
        ],
      ),
    ),
  );

  Widget _createButton() {
    final text = _list.text.trim();
    return ZButton(
      text.isNotEmpty && _list.hits.isEmpty
          ? 'Create “$text”'
          : 'Create your own',
      kind: ZButtonKind.dashed,
      icon: ZIcon.add,
      onPressed: () => unawaited(_create()),
    );
  }

  Widget _bottom(BuildContext context) => ZNoteFloor(
    child: DecoratedBox(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: context.z.line)),
      ),
      child: _centred(
        Padding(
          padding: EdgeInsets.fromLTRB(
            14,
            11,
            14,
            math.max(18, MediaQuery.paddingOf(context).bottom),
          ),
          child: ZButton(
            'Add ${countText(_list.picked.length, 'exercise')}',
            onPressed: () => Navigator.of(context).pop(_list.picked),
          ),
        ),
      ),
    ),
  );
}

/// A deleted exercise, dashed as it is not there.
class _DeletedCard extends StatelessWidget {
  const _DeletedCard({required this.name, required this.onBringBack});
  final String name;
  final VoidCallback onBringBack;

  @override
  Widget build(BuildContext context) {
    final label = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(name, style: ZText.name),
        Text('Deleted', style: ZText.small.copyWith(color: context.z.inkSoft)),
      ],
    );
    final button = ZSmallButton(
      'Bring back',
      kind: ZSmallKind.raised,
      onPressed: onBringBack,
    );
    return CustomPaint(
      foregroundPainter: ZDashes(context.z.dashed),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 10, 10, 10),
        child: hasLargeText(context)
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 8,
                children: [label, button],
              )
            : Row(
                spacing: 14,
                children: [
                  Expanded(child: label),
                  button,
                ],
              ),
      ),
    );
  }
}
