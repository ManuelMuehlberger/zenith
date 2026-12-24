import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/minimise_drag.dart';
import '../../domain/session.dart';
import '../../theme/zenith_tokens.dart';
import 'card_face.dart';
import 'card_shell.dart';
import 'card_sizes.dart';
import 'face_context.dart';
import 'move_order.dart';
import 'notch_drag.dart';
import 'running_controller.dart';
import 'title_overlay.dart';
import 'window_faces.dart';
import 'window_motion.dart';
import 'window_places.dart';
import 'workout_row.dart';

/// Between the card and the bottom of the window.
const _below = 8.0;

/// What a finger on the window does.
enum _Drag { notches, content, minimise }

/// The window: one card that stands still, with the exercises rolling through
/// it, the one before it as a row above and the following ones below.
class WorkoutWindow extends StatefulWidget {
  const WorkoutWindow({
    required this.controller,
    required this.motion,
    required this.workout,
    required this.titles,
    required this.first,
    required this.rest,
    required this.pick,
    required this.onPick,
    required this.onClosePick,
    required this.onOptions,
    required this.onAdd,
    required this.onFinish,
    super.key,
  });
  final RunningController controller;
  final WindowMotion motion;
  final RunningWorkout workout;
  final TitleSizes titles;

  /// The first position: 0 while the large cover can come out, else 1.
  final int first;

  /// The running rest. No set can be logged while there is one.
  final RestTimer? rest;
  final ValuePick? pick;
  final ValueChanged<ValuePick> onPick;
  final VoidCallback onClosePick;
  final ValueChanged<String> onOptions;
  final VoidCallback onAdd;
  final VoidCallback onFinish;

  @override
  State<WorkoutWindow> createState() => _WorkoutWindowState();
}

class _WorkoutWindowState extends State<WorkoutWindow>
    with SingleTickerProviderStateMixin {
  final _unfolded = <String>{};
  final _scrolls = <ScrollController>[];

  /// What the scroll position of each card was last set for.
  final _revealed = <int, (double, double)>{};

  MoveOrder? _move;

  /// Changes when the moved row does.
  final _moved = ValueNotifier(0);
  late final Ticker _scroller = createTicker(_autoScroll);
  Timer? _drop;
  var _way = 0.0;

  _Drag? _drag;
  double? _downY;
  var _lastY = 0.0;
  ScrollController? _content;
  MinimiseDrag? _page;

  /// Of the last build.
  late WindowShape _shape;
  var _height = 0.0;

  /// The card at rest, to see when its height changes.
  (int, double, double)? _standing;

  WindowMotion get _motion => widget.motion;
  List<SessionExercise> get _exercises => widget.workout.exercises;

  /// The last position: the card after the last exercise only once all sets
  /// are logged.
  int get _last {
    final count = _exercises.length;
    final done = count > 0 && _exercises.every((e) => e.isDone);
    return done ? count + 1 : count;
  }

  /// The exercise in the window.
  int get _shown => (_motion.aim - 1).clamp(0, _exercises.length);

  @override
  void initState() {
    super.initState();
    _motion.target.addListener(_aimed);
  }

  /// Another exercise is in the window: the button and the sizes are its own.
  void _aimed() => setState(() {});

  @override
  void dispose() {
    _motion.target.removeListener(_aimed);
    _drop?.cancel();
    _scroller.dispose();
    _moved.dispose();
    for (final scroll in _scrolls) {
      scroll.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final width = box.maxWidth;
      _height = box.maxHeight;
      final rowSlot = rowSlotHeight(context, _exercises);
      final faces = _faces(context, width, rowSlot);
      _shape = WindowShape(
        cards: [
          for (final (i, face) in faces.indexed)
            face.height.clamp(0, _room(i, rowSlot)),
        ],
        rowSlot: rowSlot,
        addSlot: _addSlot(context),
        coverSpace: widget.titles.coverSpace,
      );
      _followHeight();
      _revealAfterFrame(faces);
      return _gestures(context, _stack(context, faces, width));
    },
  );

  double _addSlot(BuildContext context) =>
      (MediaQuery.textScalerOf(context).scale(17) * 1.25 + 24).clamp(
        addRowHeight,
        double.infinity,
      );

  /// The height the card may have at the exercise [index].
  double _room(int index, double rowSlot) {
    final above = index > 0
        ? restTop(rowSlot)
        : firstTop + (_motion.aim == 0 ? widget.titles.coverSpace : 0);
    return _height - above - _below - MediaQuery.paddingOf(context).bottom;
  }

  List<CardFace> _faces(BuildContext context, double width, double rowSlot) {
    final sizes = CardSizes(context, cardWidth: width - 2 * ZSize.margin);
    final faces = windowFaces(
      FaceContext(
        controller: widget.controller,
        sizes: sizes,
        room: _room(_shown, rowSlot),
        pick: widget.pick,
        onPick: widget.onPick,
        onClosePick: widget.onClosePick,
        onOptions: widget.onOptions,
        unfolded: _unfolded,
        onUnfold: (id) => setState(() => _unfolded.add(id)),
      ),
      _exercises,
      rest: widget.rest,
      onAdd: widget.onAdd,
      onFinish: widget.onFinish,
    );
    while (_scrolls.length < faces.length) {
      _scrolls.add(ScrollController());
    }
    return faces;
  }

  /// A card that changes its height where it stands does not jump.
  void _followHeight() {
    final aim = _motion.aim;
    final places = WindowPlaces.at(_shape, aim.toDouble());
    final before = _standing;
    _standing = (aim, places.cardHeight, places.cardTop);
    if (before == null || before.$1 != aim) return;
    final height = places.cardHeight - before.$2;
    final top = places.cardTop - before.$3;
    if (height != 0 || top != 0) _motion.grow(height: height, top: top);
  }

  /// A card lower than its content shows the active set.
  void _revealAfterFrame(List<CardFace> faces) {
    final shown = _shown;
    final face = faces[shown];
    final view = _shape.cards[shown] - face.head - face.foot;
    final key = (face.reveal, view);
    if (_revealed[shown] == key) return;
    _revealed[shown] = key;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrolls[shown].hasClients) return;
      final position = _scrolls[shown].position;
      position.jumpTo(
        (face.reveal - view).clamp(0, position.maxScrollExtent).toDouble(),
      );
    });
  }

  Widget _stack(BuildContext context, List<CardFace> faces, double width) {
    final rows = _rows(context);
    final add = AddExerciseRow(onTap: widget.onAdd);
    final fill = widget.rest == null || _shown >= _exercises.length
        ? null
        : RestFill(rest: widget.rest!, now: widget.controller.stores.now);
    final current = _currentRow();
    return ClipRect(
      child: AnimatedBuilder(
        animation: Listenable.merge([_motion.moves, _moved]),
        builder: (context, _) {
          final places = WindowPlaces.at(
            _shape,
            _motion.position.value,
            heightShift: _motion.heightShift,
            topShift: _motion.topShift,
          );
          return Stack(
            fit: StackFit.expand,
            children: [
              for (final (i, row) in rows.indexed)
                _placed(places, i, row, moving: false),
              // Without exercises the card has this button.
              if (rows.isNotEmpty)
                _placed(places, rows.length, add, moving: false),
              const _Fade(),
              if (widget.pick != null) _barrier(),
              _card(places, faces, current, fill),
              if (_move case final move?)
                if (move.from < rows.length)
                  _placed(places, move.from, rows[move.from], moving: true),
            ],
          );
        },
      ),
    );
  }

  /// The row of exercise [i], or "Add exercise". While it is moved it is drawn
  /// above the card, so that the other copy stays hidden below.
  Widget _placed(
    WindowPlaces places,
    int i,
    Widget row, {
    required bool moving,
  }) {
    final move = _move;
    final folded = _motion.fold.value;
    final isRow = i < _exercises.length;
    final height = isRow ? _shape.rowSlot : _shape.addSlot;
    var top = places.rows[i];
    if (move != null) top += (move.topOf(i) - top) * folded;
    final lifted = isRow && move != null && move.from == i;
    // While held, only the copy above the card shows.
    final hidden = !moving && lifted && move.held;
    // The row under the card is neither read nor touched.
    final covered = isRow && !moving && i == _shown && folded == 0;
    final slides =
        move != null && folded == 1 && !lifted && !ZMotion.calm(context);
    return Positioned(
      key: ValueKey((isRow ? _exercises[i].id : 'add', moving)),
      left: 0,
      right: 0,
      top: 0,
      height: height,
      child: TweenAnimationBuilder(
        tween: Tween<double>(end: top),
        duration: slides ? ZMotion.sheet : Duration.zero,
        curve: ZMotion.settle,
        builder: (context, y, child) =>
            Transform.translate(offset: Offset(0, y), child: child),
        child: Semantics(
          sortKey: OrdinalSortKey(i * 2),
          child: ExcludeSemantics(
            excluding: covered,
            child: IgnorePointer(
              ignoring: covered,
              child: Visibility(
                visible: !hidden,
                maintainSize: true,
                maintainAnimation: true,
                maintainState: true,
                child: row,
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _rows(BuildContext context) => [
    for (final (i, exercise) in _exercises.indexed)
      WorkoutRow(
        exercise: exercise,
        unit: widget.controller.unit,
        lifted: _move?.from == i && (_move?.held ?? false),
        onTap: () => _go(i),
        handle: exercise.isDone
            ? null
            : MoveHandle(
                name: exercise.exercise.name,
                onLift: (y) => _lift(exercise.id, y),
                onDrag: _haul,
                onDrop: _letGo,
                onStep: (step) => _step(exercise.id, step),
              ),
      ),
  ];

  /// Closes the sheet with a tap beside the card.
  Widget _barrier() => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: widget.onClosePick,
    excludeFromSemantics: true,
  );

  Widget _currentRow() {
    final shown = _shown;
    if (shown >= _exercises.length) return const SizedBox.shrink();
    final exercise = _exercises[shown];
    final open = widget.controller.activeSet(exercise);
    final second = exercise.sets.length == 1
        ? amountText(exercise, widget.controller.unit)
        : open == null
        ? 'All sets done'
        : 'Set ${exercise.sets.indexOf(open) + 1} of ${exercise.sets.length}';
    return CurrentRow(exercise: exercise, second: second);
  }

  Widget _card(
    WindowPlaces places,
    List<CardFace> faces,
    Widget row,
    Widget? fill,
  ) {
    final folded = _motion.fold.value;
    var top = places.cardTop;
    var height = places.cardHeight;
    if (_move case final move?) {
      top += (move.topOf(_shown) + rowInset - top) * folded;
      height += (_shape.rowSlot - 2 * rowInset - height) * folded;
    }
    return Positioned(
      key: const ValueKey('card'),
      left: ZSize.margin,
      right: ZSize.margin,
      top: 0,
      height: height.clamp(0, double.infinity),
      child: Transform.translate(
        offset: Offset(0, top),
        child: Transform.scale(
          scale: places.scale,
          child: Semantics(
            sortKey: OrdinalSortKey(_shown * 2),
            child: CardShell(
              places: places,
              height: height,
              folded: folded,
              faces: faces,
              scrolls: _scrolls,
              shown: _shown,
              row: row,
              fill: fill,
            ),
          ),
        ),
      ),
    );
  }

  /// Rolls the exercise [index] into the card.
  void _go(int index) {
    if (_move != null) return;
    widget.onClosePick();
    _motion.glideTo(index + 1);
  }

  Widget _gestures(BuildContext context, Widget child) => Semantics(
    container: true,
    explicitChildNodes: true,
    onScrollUp: _motion.aim < _last
        ? () => _motion.glideTo(_motion.aim + 1)
        : null,
    onScrollDown: _motion.aim > widget.first
        ? () => _motion.glideTo(_motion.aim - 1)
        : null,
    child: MediaQuery(
      data: MediaQuery.of(context).copyWith(
        gestureSettings: const DeviceGestureSettings(touchSlop: notchSlop),
      ),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        dragStartBehavior: DragStartBehavior.down,
        onVerticalDragStart: _start,
        onVerticalDragUpdate: _update,
        onVerticalDragEnd: (details) =>
            _end(details.velocity.pixelsPerSecond.dy),
        onVerticalDragCancel: () => _end(0),
        child: child,
      ),
    ),
  );

  void _start(DragStartDetails details) {
    if (_move != null) return;
    _downY = _lastY = details.globalPosition.dy;
    _drag = null;
    _content = _contentAt(details.localPosition.dy);
    _touch(details.sourceTimeStamp);
  }

  /// The notches count from here.
  void _touch(Duration? time) => _motion.touch(
    _lastY,
    time ?? Duration.zero,
    first: widget.first,
    last: _last,
  );

  /// The content of the card when the finger is on it and it can scroll.
  ScrollController? _contentAt(double y) {
    final places = WindowPlaces.at(_shape, _motion.position.value);
    final inside =
        y >= places.cardTop && y <= places.cardTop + places.cardHeight;
    final scroll = _scrolls[_shown];
    return inside && scroll.hasClients && scroll.position.maxScrollExtent > 0
        ? scroll
        : null;
  }

  void _update(DragUpdateDetails details) {
    final down = _downY;
    if (down == null) return;
    _lastY = details.globalPosition.dy;
    var delta = details.delta.dy;
    if (_drag == null) {
      if ((_lastY - down).abs() < notchSlop) return;
      delta = _lastY - down;
      _drag = _decide(delta);
    }
    switch (_drag!) {
      case _Drag.notches:
        final moved = _motion.move(
          _lastY,
          details.sourceTimeStamp ?? Duration.zero,
        );
        if (moved && widget.pick != null) widget.onClosePick();
      case _Drag.content:
        final position = _content!.position;
        position.jumpTo(
          (position.pixels - delta).clamp(0, position.maxScrollExtent),
        );
      case _Drag.minimise:
        if (_page case final page? when !page.updateDrag(delta)) {
          _page = null;
          page.endDrag(0);
          // Pushed back up, the finger moves the window again.
          _drag = _Drag.notches;
          _touch(details.sourceTimeStamp);
        }
    }
  }

  /// The content of the card scrolls first. A pull down at the very top takes
  /// the page along.
  _Drag _decide(double delta) {
    if (_content case final content?) {
      final position = content.position;
      final can = delta > 0
          ? position.pixels > 0.5
          : position.pixels < position.maxScrollExtent - 0.5;
      if (can) {
        _motion.release(_downY!);
        return _Drag.content;
      }
    }
    if (delta > 0 && _motion.position.value <= widget.first + 0.01) {
      final page = MinimiseDrag.of(context);
      if (page != null && page.startDrag()) {
        _motion.release(_downY!);
        _page = page;
        return _Drag.minimise;
      }
    }
    return _Drag.notches;
  }

  /// [velocity] in pixels per second, down when positive.
  void _end(double velocity) {
    if (_downY == null) return;
    _downY = null;
    switch (_drag) {
      case _Drag.minimise:
        _page?.endDrag(velocity);
        _page = null;
      case _Drag.content:
        break;
      case _Drag.notches || null:
        _motion.release(_lastY);
    }
    _drag = null;
  }

  int _indexOf(String exerciseId) =>
      _exercises.indexWhere((e) => e.id == exerciseId);

  /// The first place an unfinished exercise can go to.
  int get _lowest => _exercises.indexWhere((e) => !e.isDone);

  void _lift(String exerciseId, double globalY) {
    if (_move != null) return;
    final i = _indexOf(exerciseId);
    final places = WindowPlaces.at(_shape, _motion.position.value);
    widget.onClosePick();
    unawaited(HapticFeedback.mediumImpact());
    setState(
      () => _move = MoveOrder(
        from: i,
        rowTop: places.rows[i],
        rowSlot: _shape.rowSlot,
        count: _exercises.length,
        lowest: _lowest,
      ),
    );
    _way = 0;
    _fold(1);
  }

  void _fold(double to) {
    if (ZMotion.calm(context)) {
      _motion.fold.value = to;
    } else {
      unawaited(
        _motion.fold.animateTo(to, curve: Curves.easeOutCubic).then((_) {
          if (to == 0 && mounted) setState(() => _move = null);
        }),
      );
      return;
    }
    if (to == 0) setState(() => _move = null);
  }

  void _haul(double delta) {
    final move = _move;
    if (move == null || !move.held) return;
    _way = delta;
    _changed(move.drag(delta));
    if (!_scroller.isActive) unawaited(_scroller.start());
  }

  void _autoScroll(Duration elapsed) {
    final move = _move;
    if (move == null || !move.held) return;
    final before = move.topOf(_exercises.length);
    final placed = move.scroll(_height, _way);
    // It runs only while the list scrolls.
    if (move.topOf(_exercises.length) == before) return _scroller.stop();
    _changed(placed);
  }

  void _changed(bool placed) {
    if (placed) unawaited(HapticFeedback.lightImpact());
    _moved.value++;
  }

  void _letGo() {
    final move = _move;
    if (move == null || !move.held) return;
    _scroller.stop();
    setState(move.letGo);
    _moved.value++;
    final wait = ZMotion.calm(context) ? Duration.zero : ZMotion.page;
    _drop = Timer(wait, () => unawaited(_settle(move)));
  }

  /// The row lies in its place: the store takes the order and the card opens.
  Future<void> _settle(MoveOrder move) async {
    if (move.to != move.from) {
      await widget.controller.move(
        _exercises[move.from].id,
        _place(move.from, move.to),
      );
      if (!mounted) return;
      // A move that failed leaves the order as it was.
      move.stored();
    }
    _fold(0);
  }

  /// The place the store counts, with all finished exercises above, for the
  /// row at [from] that was let go at [to].
  int _place(int from, int to) {
    final order = [..._exercises];
    order.insert(to, order.removeAt(from));
    final done = order.where((e) => e.isDone).length;
    return done + order.take(to).where((e) => !e.isDone).length;
  }

  /// Arrow keys and screen reader actions move it one place.
  void _step(String exerciseId, int step) {
    final open = [
      for (final e in _exercises)
        if (!e.isDone) e.id,
    ];
    final to = open.indexOf(exerciseId) + step;
    if (_move != null || to < 0 || to >= open.length) return;
    unawaited(HapticFeedback.lightImpact());
    final done = _exercises.length - open.length;
    unawaited(widget.controller.move(exerciseId, done + to));
  }
}

/// The list fades out where it leaves the window at the top.
class _Fade extends StatelessWidget {
  const _Fade();

  @override
  Widget build(BuildContext context) => Positioned(
    left: 0,
    right: 0,
    top: 0,
    height: 14,
    child: IgnorePointer(
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [context.z.page, context.z.page.withValues(alpha: 0)],
          ),
        ),
      ),
    ),
  );
}
