import 'dart:async';

import 'package:flutter/semantics.dart';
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
class ExerciseList extends StatefulWidget {
  const ExerciseList({
    required this.exercises,
    required this.unit,
    required this.onOpen,
    required this.onMove,
    super.key,
  });
  final List<PlannedExercise> exercises;
  final WeightUnit unit;
  final ValueChanged<String> onOpen;
  final void Function(int from, int to) onMove;

  @override
  State<ExerciseList> createState() => _ExerciseListState();
}

class _ExerciseListState extends State<ExerciseList> {
  /// How fast the page follows a row dragged to its edge.
  static const _scrollSpeed = 20.0;

  final _rows = <String, GlobalKey>{};
  String? _held;
  var _pointer = Offset.zero;
  EdgeDraggingAutoScroller? _scroller;

  GlobalKey _keyOf(String id) => _rows.putIfAbsent(id, GlobalKey.new);

  void _grab(String id, Offset at) {
    unawaited(HapticFeedback.lightImpact());
    final scrollable = Scrollable.maybeOf(context);
    if (scrollable != null) {
      _scroller = EdgeDraggingAutoScroller(
        scrollable,
        velocityScalar: _scrollSpeed,
        onScrollViewScrolled: () => _drag(_pointer),
      );
    }
    setState(() => _held = id);
    _pointer = at;
  }

  /// Also called after each step of the page scrolling, to keep it going.
  void _drag(Offset to) {
    if (!mounted || _held == null) return;
    _pointer = to;
    _scroller?.startAutoScrollIfNecessary(
      Rect.fromCenter(center: to, width: 1, height: ZSize.rowWithPicture),
    );
    _follow();
  }

  /// Moves the held row once the finger passes the middle of another one.
  void _follow() {
    if (!mounted) return;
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
    widget.onMove(from, to);
  }

  void _drop() {
    _scroller?.stopAutoScroll();
    _scroller = null;
    if (mounted) setState(() => _held = null);
  }

  @override
  void dispose() {
    _scroller?.stopAutoScroll();
    super.dispose();
  }

  Map<CustomSemanticsAction, VoidCallback> _moves(int index) => {
    if (index > 0)
      const CustomSemanticsAction(label: 'Move up'): () =>
          widget.onMove(index, index - 1),
    if (index < widget.exercises.length - 1)
      const CustomSemanticsAction(label: 'Move down'): () =>
          widget.onMove(index, index + 1),
  };

  @override
  Widget build(BuildContext context) => ZCard(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Column(
      children: [
        for (final (index, planned) in widget.exercises.indexed)
          _Row(
            key: _keyOf(planned.id),
            planned: planned,
            unit: widget.unit,
            held: planned.id == _held,
            moves: _moves(index),
            onOpen: () => widget.onOpen(planned.id),
            onGrab: (at) => _grab(planned.id, at),
            onDrag: _drag,
            onDrop: _drop,
          ),
      ],
    ),
  );
}

class _Row extends StatelessWidget {
  const _Row({
    required this.planned,
    required this.unit,
    required this.held,
    required this.moves,
    required this.onOpen,
    required this.onGrab,
    required this.onDrag,
    required this.onDrop,
    super.key,
  });
  final PlannedExercise planned;
  final WeightUnit unit;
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
    final sets = setsText(planned.sets, unit, planned: true);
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
      color: held ? z.page : z.card,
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
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                excludeFromSemantics: true,
                onVerticalDragStart: (d) => onGrab(d.globalPosition),
                onVerticalDragUpdate: (d) => onDrag(d.globalPosition),
                onVerticalDragEnd: (_) => onDrop(),
                onVerticalDragCancel: onDrop,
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
