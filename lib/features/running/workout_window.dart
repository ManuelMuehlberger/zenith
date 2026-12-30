import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/cover.dart';
import '../../domain/exercise.dart';
import '../../domain/session.dart';
import '../../domain/set_kind.dart';
import '../../domain/wording.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/close_layer.dart';
import 'break_face.dart';
import 'card_face.dart';
import 'card_shell.dart';
import 'card_sizes.dart';
import 'face_context.dart';
import 'menu_sheets.dart';
import 'move_order.dart';
import 'new_best.dart';
import 'page_tint.dart';
import 'row_mover.dart';
import 'running_controller.dart';
import 'title_overlay.dart';
import 'window_faces.dart';
import 'window_gestures.dart';
import 'window_motion.dart';
import 'window_places.dart';
import 'workout_row.dart';

/// Between the card and the bottom of the window.
// policy: allow-public-api the large cover leaves this free too
const cardBelow = 8.0;

/// The room a sheet wants below the card. A low window moves the card up over
/// the row above it to give that room.
const _sheetRoom = 300.0;

/// What a weight sheet wants, so that all of its controls are in view.
const _weightRoom = 480.0;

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
    required this.onOpen,
    required this.onAdd,
    required this.onFinish,
    this.sheet,
    super.key,
  });
  final RunningController controller;
  final WindowMotion motion;
  final RunningWorkout workout;
  final TitleSizes titles;

  /// The first position: 0 while the large cover can come out, else 1.
  final int first;

  /// The running break. It stays on one card, see [exerciseOfRest].
  final RestTimer? rest;
  final ValuePick? pick;
  final ValueChanged<ValuePick> onPick;
  final VoidCallback onClosePick;
  final ValueChanged<String> onOptions;
  final ValueChanged<String> onOpen;
  final VoidCallback onAdd;
  final VoidCallback onFinish;

  /// The sheet of a value. It gets the room below the card. Everything else,
  /// the header too, lies behind a barrier that calls [onClosePick], and all
  /// but the card is darkened.
  final Widget? sheet;

  @override
  State<WorkoutWindow> createState() => _WorkoutWindowState();
}

class _WorkoutWindowState extends State<WorkoutWindow>
    with TickerProviderStateMixin {
  final _unfolded = <String>{};

  /// One row at a time, forgotten once its set is logged, removed or another
  /// one is up.
  OpenRow? _open;
  final _window = LayerLink();

  /// Stays bright while a sheet darkens the page.
  final _lit = GlobalKey();
  final _scrolls = <ScrollController>[];

  /// What the scroll position of each card was last set for.
  final _revealed = <int, (double, double)>{};

  late final RowMover _mover = RowMover(
    vsync: this,
    controller: widget.controller,
    motion: _motion,
    onChanged: () {
      _followClocks();
      setState(() {});
    },
  );

  /// Rows with a cardio clock grow and shrink with this.
  late final _growing = AnimationController(
    vsync: this,
    duration: ZMotion.sheet,
    value: 1,
  )..addListener(() => setState(() {}));

  /// The exercises whose rows are tall, and how tall each row was when that
  /// last changed, 0 to 1.
  var _tall = <String>{};
  var _from = <String, double>{};

  /// Of the last build.
  var _taller = <double>[];

  /// Of the last build.
  late WindowShape _shape;
  var _height = 0.0;

  MoveOrder? get _move => _mover.move;

  /// The exercise that has the break on its card, whichever is in the window.
  String? get _restId => widget.rest == null
      ? null
      : exerciseOfRest(widget.workout, widget.controller.session.restSetId);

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
    _tall = _clockRows();
  }

  @override
  void didUpdateWidget(WorkoutWindow old) {
    super.didUpdateWidget(old);
    _followClocks();
  }

  /// The exercises with a cardio clock. While one is moved all rows are short,
  /// as the list has one height for each.
  Set<String> _clockRows() => {
    if (_move == null)
      for (final e in _exercises)
        if (!e.isDone && widget.controller.session.cardioOf(e.id) != null) e.id,
  };

  double _tallness(String id) {
    final to = _tall.contains(id) ? 1.0 : 0.0;
    final from = _from[id] ?? to;
    return from + (to - from) * ZMotion.settle.transform(_growing.value);
  }

  void _followClocks() {
    final tall = _clockRows();
    if (setEquals(tall, _tall)) return;
    _from = {for (final e in _exercises) e.id: _tallness(e.id)};
    _tall = tall;
    if (ZMotion.calm(context)) {
      _growing.value = 1;
    } else {
      unawaited(_growing.forward(from: 0));
    }
  }

  /// Another exercise is in the window: the button and the sizes are its own.
  void _aimed() => setState(() {});

  @override
  void dispose() {
    _motion.target.removeListener(_aimed);
    _mover.dispose();
    _growing.dispose();
    for (final scroll in _scrolls) {
      scroll.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final width = box.maxWidth;
      _height = _mover.height = box.maxHeight;
      final rowSlot = rowSlotHeight(context, _exercises);
      final taller = [
        for (final e in _exercises) _tallness(e.id) * clockRowRoom,
      ];
      // Rows that grow move the card with them, which then does not jump.
      final growing = !listEquals(taller, _taller);
      _taller = taller;
      final faces = _faces(context, width, rowSlot);
      final raised = [
        for (final (i, face) in faces.indexed) _raise(i, rowSlot, face.least),
      ];
      final cards = [
        for (final (i, face) in faces.indexed)
          face.height.clamp(0.0, _room(i, rowSlot) + raised[i]).toDouble(),
      ];
      final addSlot = _addSlot(context);
      WindowShape shape({double lift = 0}) => WindowShape(
        cards: cards,
        raised: raised,
        rowSlot: rowSlot,
        addSlot: addSlot,
        coverSpace: widget.titles.coverSpace,
        lift: lift,
        taller: taller,
      );
      _shape = shape(lift: _liftFor(shape()));
      _followHeight(still: growing);
      _revealAfterFrame(faces);
      return CloseLayerPortal(
        open: widget.sheet != null,
        onClose: widget.onClosePick,
        builder: (context) => _sheetBelow(width),
        dim: CloseLayerDim(
          lit: _lit,
          corners: const BorderRadius.all(Radius.circular(cardCorner)),
          moves: _motion.moves,
        ),
        child: CompositedTransformTarget(
          link: _window,
          child: WindowGestures(
            motion: _motion,
            first: widget.first,
            last: _last,
            contentAt: _contentAt,
            enabled: _move == null,
            child: _stack(context, faces, width),
          ),
        ),
      );
    },
  );

  /// How far the card moves up while a sheet is open.
  double _liftFor(WindowShape shape) {
    if (widget.sheet == null) return 0;
    final places = WindowPlaces.at(shape, _motion.aim.toDouble());
    final wanted = widget.pick?.kind == ValueKind.weight
        ? _weightRoom
        : _sheetRoom;
    final missing = wanted - (_height - places.cardTop - places.cardHeight);
    return missing.clamp(0, max(0, places.cardTop - firstTop)).toDouble();
  }

  /// The sheet in the room below the card.
  Widget _sheetBelow(double width) {
    final places = WindowPlaces.at(_shape, _motion.aim.toDouble());
    final below = _height - places.cardTop - places.cardHeight;
    return Positioned(
      left: 0,
      top: 0,
      width: width,
      height: below.clamp(0, _height),
      child: CompositedTransformFollower(
        link: _window,
        showWhenUnlinked: false,
        targetAnchor: Alignment.bottomCenter,
        followerAnchor: Alignment.bottomCenter,
        child: Align(
          alignment: Alignment.bottomCenter,
          child: widget.sheet ?? const SizedBox.shrink(),
        ),
      ),
    );
  }

  double _addSlot(BuildContext context) =>
      (MediaQuery.textScalerOf(context).scale(17) * 1.25 + 24).clamp(
        addRowHeight,
        double.infinity,
      );

  /// The height the card may have at the exercise [index].
  double _room(int index, double rowSlot) =>
      _height -
      _above(index, rowSlot) -
      cardBelow -
      MediaQuery.paddingOf(context).bottom;

  /// Where the card stands at the exercise [index].
  double _above(int index, double rowSlot) {
    final over = index > 0 && index <= _taller.length ? _taller[index - 1] : 0;
    return index > 0
        ? restTop(rowSlot + over)
        : firstTop + (_motion.aim == 0 ? widget.titles.coverSpace : 0);
  }

  /// How far the card moves over the row above it to reach [least] high.
  double _raise(int index, double rowSlot, double least) => index == 0
      ? 0
      : (least - _room(index, rowSlot))
            .clamp(0, max(0, _above(index, rowSlot) - firstTop))
            .toDouble();

  FaceContext _face(CardSizes sizes, double room, String? open) => FaceContext(
    controller: widget.controller,
    sizes: sizes,
    room: room,
    pick: widget.pick,
    onPick: widget.onPick,
    onOptions: widget.onOptions,
    onOpen: widget.onOpen,
    unfolded: _unfolded,
    onUnfold: (id) => setState(() => _unfolded.add(id)),
    open: open,
    onToggle: (exercise, set) => _toggle(sizes, exercise, set),
    onClose: () => setState(() => _open = null),
    onRemove: _removeSet,
    onAddSet: (id) => unawaited(_addSet(id)),
    best: breakBest(widget.controller, widget.rest),
  );

  /// The open row, as long as its set is as it was.
  String? _openSet(FaceContext face) {
    for (final exercise in _exercises) {
      for (final set in exercise.sets) {
        if (face.rowOf(exercise, set) == _open) return set.id;
      }
    }
    _open = null;
    return null;
  }

  void _toggle(CardSizes sizes, SessionExercise exercise, SessionSet set) {
    final row = _face(sizes, 0, null).rowOf(exercise, set);
    setState(() => _open = _open?.setId == set.id ? null : row);
  }

  /// The new set opens, unless it is the one that is up.
  Future<void> _addSet(String exerciseId) async {
    final controller = widget.controller;
    Set<String> ids() => {
      for (final set in controller.exercise(exerciseId)?.sets ?? const [])
        set.id,
    };
    final before = ids();
    await controller.addSet(exerciseId);
    final added = ids().difference(before).firstOrNull;
    if (!mounted || added == null) return;
    final exercise = controller.exercise(exerciseId)!;
    if (controller.activeSet(exercise)?.id == added) return;
    setState(() => _open = (setId: added, up: false, logged: false));
  }

  void _removeSet(String exerciseId, String setId) {
    final exercise = widget.controller.exercise(exerciseId);
    final at = exercise?.sets.indexWhere((s) => s.id == setId) ?? -1;
    if (at < 0) return;
    final name = setName(exercise!.kinds, at);
    unawaited(
      removeSetNoted(
        context,
        widget.controller,
        exerciseId,
        name,
        setId: setId,
      ),
    );
  }

  List<CardFace> _faces(BuildContext context, double width, double rowSlot) {
    final sizes = CardSizes(context, cardWidth: width - 2 * ZSize.margin);
    final room = _room(_shown, rowSlot);
    final open = _openSet(_face(sizes, room, null));
    final faces = windowFaces(
      _face(sizes, room, open),
      _exercises,
      rest: widget.rest,
      restId: _restId,
      onAdd: widget.onAdd,
      onFinish: widget.onFinish,
    );
    while (_scrolls.length < faces.length) {
      _scrolls.add(ScrollController());
    }
    return faces;
  }

  /// A card that changes its height where it stands does not jump.
  void _followHeight({required bool still}) {
    final aim = _motion.aim;
    final places = WindowPlaces.at(_shape, aim.toDouble());
    final before = _standing;
    _standing = (aim, places.cardHeight, places.cardTop);
    if (still || before == null || before.$1 != aim) return;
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
    final restId = _restId;
    final rows = _rows(restId);
    // Under the card the row of the break is as any other.
    final plain = _exercises.indexWhere((e) => e.id == restId);
    final under = plain < 0 ? null : _row(plain, resting: false);
    final add = AddExerciseRow(onTap: widget.onAdd);
    final fill = widget.rest == null || plain < 0
        ? null
        : (
            face: plain,
            child: RestFill(
              rest: widget.rest!,
              now: widget.controller.stores.now,
            ),
          );
    final current = _currentRow();
    return ClipRect(
      child: AnimatedBuilder(
        animation: Listenable.merge([_motion.moves, _mover.moved]),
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
                _placed(
                  places,
                  i,
                  i == plain && (places.index - i).abs() < 0.001 ? under! : row,
                  moving: false,
                ),
              // Without exercises the card has this button.
              if (rows.isNotEmpty)
                _placed(places, rows.length, add, moving: false),
              _Fade(windowHeight: _height, color: widget.workout.color),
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
    final height = isRow ? places.slots[i] : _shape.addSlot;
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
            child: ExcludeFocus(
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
      ),
    );
  }

  List<Widget> _rows(String? restId) => [
    for (final (i, exercise) in _exercises.indexed)
      _row(i, resting: exercise.id == restId),
  ];

  Widget _row(int i, {required bool resting}) {
    final exercise = _exercises[i];
    final session = widget.controller.session;
    final now = widget.controller.stores.now;
    final clock = session.cardioOf(exercise.id);
    final dark = resting || (clock != null && !exercise.isDone);
    return WorkoutRow(
      exercise: exercise,
      unit: widget.controller.unit,
      height: _shape.rowSlot - 2 * rowInset,
      cardio: clock == null ? null : (clock: clock, now: now),
      rest: resting
          ? (rest: widget.rest!, now: now, next: _nextText(exercise))
          : null,
      lifted: _move?.from == i && (_move?.held ?? false),
      onTap: () => _go(i),
      timer: resting
          ? RestClock(
              rest: widget.rest!,
              controller: widget.controller,
              small: true,
            )
          : null,
      handle: exercise.isDone
          ? null
          : MoveHandle(
              name: exercise.exercise.name,
              onDark: dark,
              onLift: (y) => _lift(exercise.id, y),
              onDrag: _mover.haul,
              onDrop: _mover.letGo,
              onStep: (step) => _mover.step(exercise.id, step),
            ),
    );
  }

  /// "Set 3 of 3, 40 kg × 7", null for cardio.
  String? _nextText(SessionExercise exercise) {
    final set = widget.controller.activeSet(exercise);
    if (set == null || exercise.exercise.kind == ExerciseKind.cardio) {
      return null;
    }
    final text = setText(
      widget.controller.entryOf(set),
      widget.controller.unit,
      equipment: exercise.exercise.equipment,
    );
    return '${setPlace(exercise.kinds, exercise.sets.indexOf(set))}, $text';
  }

  Widget _currentRow() {
    final shown = _shown;
    if (shown >= _exercises.length) return const SizedBox.shrink();
    final exercise = _exercises[shown];
    final open = widget.controller.activeSet(exercise);
    final second = exercise.sets.length == 1
        ? amountText(exercise, widget.controller.unit)
        : open == null
        ? 'All sets done'
        : setPlace(exercise.kinds, exercise.sets.indexOf(open));
    return CurrentRow(exercise: exercise, second: second);
  }

  Widget _card(
    WindowPlaces places,
    List<CardFace> faces,
    Widget row,
    ({int face, Widget child})? fill,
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
          // On the way the card is a picture that gets smaller. Otherwise the
          // engine would draw every letter in it again for each size.
          filterQuality: places.scale == 1 ? null : FilterQuality.medium,
          child: Semantics(
            sortKey: OrdinalSortKey(_shown * 2),
            child: CardShell(
              key: _lit,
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
    _motion.glideTo(index + 1);
  }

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

  int _indexOf(String exerciseId) =>
      _exercises.indexWhere((e) => e.id == exerciseId);

  void _lift(String exerciseId, double globalY) {
    if (_move != null) return;
    final places = WindowPlaces.at(_shape, _motion.position.value);
    _mover.lift(
      exerciseId,
      rowTop: places.rows[_indexOf(exerciseId)],
      rowSlot: _shape.rowSlot,
      calm: ZMotion.calm(context),
    );
  }
}

/// The list fades out where it leaves the window at the top, into the ground of
/// the page at that height.
class _Fade extends StatelessWidget {
  const _Fade({required this.windowHeight, required this.color});

  /// The window ends at the bottom of the page, which says where it starts.
  final double windowHeight;
  final CoverColor color;

  static const _length = 14.0;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.sizeOf(context).height - windowHeight;
    return Positioned(
      left: 0,
      right: 0,
      top: 0,
      height: _length,
      child: IgnorePointer(
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                pageGround(context, color, top),
                pageGround(context, color, top + _length).withValues(alpha: 0),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
