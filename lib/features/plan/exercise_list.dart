import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/plan.dart';
import '../../domain/profile.dart';
import '../../domain/wording.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/icons.dart';
import '../../ui/press.dart';
import '../../ui/surfaces.dart';

/// The exercises in their order. A row opens its exercise. The handle drags it
/// to another place, and screen readers move it with their own actions.
///
/// The dragged row follows the finger and settles into its place. Rows that
/// change places slide there.
class ExerciseList extends StatefulWidget {
  const ExerciseList({
    required this.exercises,
    required this.unit,
    required this.next,
    required this.onOpen,
    required this.onMove,
    super.key,
  });
  final List<PlannedExercise> exercises;
  final WeightUnit unit;

  /// The sets of an exercise with the weight of next time.
  final List<SetEntry> Function(PlannedExercise planned) next;
  final ValueChanged<String> onOpen;
  final void Function(int from, int to) onMove;

  @override
  State<ExerciseList> createState() => _ExerciseListState();
}

class _ExerciseListState extends State<ExerciseList> {
  /// How fast the page follows a row dragged to its edge.
  static const _scrollSpeed = 20.0;

  final _rows = <String, GlobalKey<_SlotState>>{};
  String? _held;

  /// The row painted over the others: the one that was moved last.
  String? _top;
  var _pointer = Offset.zero;
  ScrollPosition? _page;
  EdgeDraggingAutoScroller? _scroller;

  /// How far the held row is from its place.
  var _lift = 0.0;

  /// Where the held row was and the finger and the page were when it was
  /// grabbed, and where its place in the list is now. All from the top of the
  /// list.
  var _grabbed = 0.0;
  var _grabbedPointer = 0.0;
  var _grabbedScroll = 0.0;
  var _place = 0.0;

  /// The rows have moved and are not laid out yet.
  var _moving = false;

  GlobalKey<_SlotState> _keyOf(String id) =>
      _rows.putIfAbsent(id, GlobalKey<_SlotState>.new);

  double _heightOf(String id) {
    final box = _keyOf(id).currentContext?.findRenderObject();
    return box is RenderBox && box.hasSize ? box.size.height : 0;
  }

  /// Where each row of [exercises] starts.
  Map<String, double> _tops(List<PlannedExercise> exercises) {
    final tops = <String, double>{};
    var top = 0.0;
    for (final planned in exercises) {
      tops[planned.id] = top;
      top += _heightOf(planned.id);
    }
    return tops;
  }

  /// Keeps the held row under the finger and inside the list.
  void _hold() {
    final held = _held;
    if (held == null) return;
    final moved =
        _pointer.dy - _grabbedPointer + (_page?.pixels ?? 0) - _grabbedScroll;
    final whole = widget.exercises.fold(0.0, (sum, e) => sum + _heightOf(e.id));
    final end = whole - _heightOf(held);
    setState(() {
      _lift = (_grabbed + moved).clamp(0, end < 0 ? 0 : end) - _place;
    });
  }

  void _grab(String id, Offset at) {
    unawaited(HapticFeedback.lightImpact());
    final scrollable = Scrollable.maybeOf(context);
    if (scrollable != null) {
      _page = scrollable.position..addListener(_hold);
      _scroller = EdgeDraggingAutoScroller(
        scrollable,
        velocityScalar: _scrollSpeed,
        onScrollViewScrolled: () => _drag(_pointer),
      );
    }
    _place = _tops(widget.exercises)[id] ?? 0;
    // A row that is still settling is caught where it is.
    _lift = _keyOf(id).currentState?.catchSlide() ?? 0;
    _grabbed = _place + _lift;
    _grabbedPointer = at.dy;
    _grabbedScroll = _page?.pixels ?? 0;
    setState(() {
      _held = _top = id;
      _pointer = at;
    });
  }

  /// Also called after each step of the page scrolling, to keep it going.
  void _drag(Offset to) {
    if (!mounted || _held == null) return;
    _pointer = to;
    _hold();
    _scroller?.startAutoScrollIfNecessary(
      Rect.fromCenter(center: to, width: 1, height: ZSize.rowWithPicture),
    );
    _follow();
  }

  /// Moves the held row once the finger passes the middle of another one.
  void _follow() {
    if (!mounted || _moving) return;
    final from = widget.exercises.indexWhere((e) => e.id == _held);
    if (from < 0) return;
    var to = from;
    for (final (index, planned) in widget.exercises.indexed) {
      final box = _keyOf(planned.id).currentContext?.findRenderObject();
      if (box is! RenderBox) continue;
      final middle = box.localToGlobal(box.size.center(Offset.zero)).dy;
      if (index > to && _pointer.dy > middle) to = index;
      if (index < from && _pointer.dy < middle) {
        to = index;
        break;
      }
    }
    if (to == from) return;
    unawaited(HapticFeedback.lightImpact());
    // The next event may come before the list shows the new order.
    _awaitRows();
    widget.onMove(from, to);
  }

  /// Holds [_follow] back until the moved rows are laid out.
  void _awaitRows() {
    _moving = true;
    WidgetsBinding.instance.addPostFrameCallback((_) => _moving = false);
  }

  /// Lets the rows that changed places slide there from where they were.
  @override
  void didUpdateWidget(ExerciseList old) {
    super.didUpdateWidget(old);
    final before = [for (final e in old.exercises) e.id];
    final after = [for (final e in widget.exercises) e.id];
    // Only a new order slides, not a row that came or went.
    if (listEquals(before, after) ||
        !setEquals(before.toSet(), after.toSet())) {
      return;
    }
    // Still laid out in the old order.
    final from = _tops(old.exercises);
    final to = _tops(widget.exercises);
    for (final id in after) {
      final shift = from[id]! - to[id]!;
      if (id == _held) {
        _lift += shift;
        _place = to[id]!;
      } else if (shift != 0) {
        _keyOf(id).currentState?.slide(shift);
      }
    }
    _awaitRows();
  }

  void _drop() {
    final held = _held;
    _letGo();
    if (!mounted || held == null) return;
    _keyOf(held).currentState?.slide(_lift);
    setState(() => _held = null);
  }

  void _letGo() {
    _page?.removeListener(_hold);
    _page = null;
    _scroller?.stopAutoScroll();
    _scroller = null;
  }

  @override
  void dispose() {
    _letGo();
    super.dispose();
  }

  /// A move that was asked for by name, not dragged.
  void _move(int from, int to) {
    setState(() => _top = widget.exercises[from].id);
    widget.onMove(from, to);
  }

  Map<CustomSemanticsAction, VoidCallback> _moves(int index) => {
    if (index > 0)
      const CustomSemanticsAction(label: 'Move up'): () =>
          _move(index, index - 1),
    if (index < widget.exercises.length - 1)
      const CustomSemanticsAction(label: 'Move down'): () =>
          _move(index, index + 1),
  };

  @override
  Widget build(BuildContext context) => ZCard(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: _Rows(
      top: widget.exercises.indexWhere((e) => e.id == _top),
      children: [
        for (final (index, planned) in widget.exercises.indexed)
          _Slot(
            key: _keyOf(planned.id),
            lift: planned.id == _held ? _lift : null,
            child: _Row(
              planned: planned,
              sets: setsText(
                widget.next(planned),
                widget.unit,
                planned: true,
                topReps: planned.range,
              ),
              held: planned.id == _held,
              moves: _moves(index),
              onOpen: () => widget.onOpen(planned.id),
              onGrab: (at) => _grab(planned.id, at),
              onDrag: _drag,
              onDrop: _drop,
            ),
          ),
      ],
    ),
  );
}

/// The place of a row in the list. The row is drawn away from it while it is
/// held, by [lift], and while it slides there.
class _Slot extends StatefulWidget {
  const _Slot({required this.lift, required this.child, required super.key});
  final double? lift;
  final Widget child;

  @override
  State<_Slot> createState() => _SlotState();
}

class _SlotState extends State<_Slot> with SingleTickerProviderStateMixin {
  /// At 1 the row is in its place.
  late final _way = AnimationController(
    vsync: this,
    duration: ZMotion.sheet,
    value: 1,
  );
  var _from = 0.0;

  double get _offset => _from * (1 - ZMotion.settle.transform(_way.value));

  /// Slides to its place from [by] further away. With less motion it is just
  /// there.
  void slide(double by) {
    if (ZMotion.calm(context)) return;
    _from = _offset + by;
    unawaited(_way.forward(from: 0));
  }

  /// Ends the slide and says how far from its place the row was.
  double catchSlide() {
    final offset = _offset;
    _way.value = 1;
    return offset;
  }

  @override
  void dispose() {
    _way.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _way,
    child: widget.child,
    builder: (context, child) => Transform.translate(
      offset: Offset(0, widget.lift ?? _offset),
      child: child,
    ),
  );
}

/// A column that paints the child at [top] over the others.
class _Rows extends Column {
  const _Rows({required this.top, required super.children});
  final int top;

  @override
  RenderFlex createRenderObject(BuildContext context) =>
      _RenderRows(top: top, textDirection: Directionality.of(context));

  @override
  void updateRenderObject(BuildContext context, _RenderRows renderObject) {
    super.updateRenderObject(context, renderObject);
    renderObject.top = top;
  }
}

class _RenderRows extends RenderFlex {
  _RenderRows({required int top, required super.textDirection})
    : _top = top,
      super(direction: Axis.vertical);

  int _top;
  set top(int value) {
    if (value == _top) return;
    _top = value;
    markNeedsPaint();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final children = getChildrenAsList();
    if (_top >= 0 && _top < children.length) {
      children.add(children.removeAt(_top));
    }
    for (final child in children) {
      final data = child.parentData! as FlexParentData;
      context.paintChild(child, data.offset + offset);
    }
  }
}

/// Takes the finger as soon as it touches the handle. A page that scrolls
/// would otherwise wait with it, and the first pixels of the drag were lost.
class _HandleDrag extends VerticalDragGestureRecognizer {
  @override
  void addAllowedPointer(PointerDownEvent event) {
    super.addAllowedPointer(event);
    resolve(GestureDisposition.accepted);
  }
}

class _Row extends StatelessWidget {
  const _Row({
    required this.planned,
    required this.sets,
    required this.held,
    required this.moves,
    required this.onOpen,
    required this.onGrab,
    required this.onDrag,
    required this.onDrop,
  });
  final PlannedExercise planned;

  /// What is below the name.
  final String sets;
  final bool held;
  final Map<CustomSemanticsAction, VoidCallback> moves;
  final VoidCallback onOpen;
  final ValueChanged<Offset> onGrab;
  final ValueChanged<Offset> onDrag;
  final VoidCallback onDrop;

  /// 72 high with its picture, more with large text.
  static const _height = 72.0;

  @override
  Widget build(BuildContext context) {
    final z = context.z;
    final name = planned.exercise.name;
    final open = Padding(
      padding: const EdgeInsets.fromLTRB(14, 8, 0, 8),
      child: Row(
        spacing: 12,
        children: [
          EquipmentIcon(planned.exercise.equipment),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: ZText.name,
                ),
                Text(sets, style: ZText.small.copyWith(color: z.inkSoft)),
              ],
            ),
          ),
        ],
      ),
    );
    return ColoredBox(
      color: held ? z.fill : z.card,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: _height),
        child: Row(
          children: [
            Expanded(
              child: Semantics(
                container: true,
                customSemanticsActions: moves,
                child: ZTap(
                  label: '$name, $sets',
                  corner: ZSize.iconCorner,
                  onTap: onOpen,
                  child: open,
                ),
              ),
            ),
            Semantics(
              container: true,
              button: true,
              label: 'Drag to move $name',
              customSemanticsActions: moves,
              child: RawGestureDetector(
                behavior: HitTestBehavior.opaque,
                excludeFromSemantics: true,
                gestures: {
                  _HandleDrag:
                      GestureRecognizerFactoryWithHandlers<_HandleDrag>(
                        _HandleDrag.new,
                        (drag) => drag
                          ..onStart = ((d) => onGrab(d.globalPosition))
                          ..onUpdate = ((d) => onDrag(d.globalPosition))
                          ..onEnd = ((_) => onDrop())
                          ..onCancel = onDrop,
                      ),
                },
                child: SizedBox(
                  width: 56,
                  height: _height,
                  child: Center(
                    child: ZGlyph(ZIcon.drag, size: 22, color: z.inkSoft),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
