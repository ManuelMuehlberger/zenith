import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../haptics.dart';
import '../press.dart';

/// Picks one value of a chart: by dragging sideways or tapping, with the arrow
/// keys and by screen reader. Vertical drags stay with the page. Without
/// [onSelected] the chart only reads out all its values.
class ChartScrub extends StatefulWidget {
  const ChartScrub({
    required this.count,
    required this.selected,
    required this.onSelected,
    required this.indexAt,
    required this.describe,
    required this.focusColor,
    this.label,
    required this.child,
    super.key,
  });
  final int count;
  final int? selected;
  final ValueChanged<int?>? onSelected;

  /// The value under a horizontal position, in a chart of the given width.
  final int Function(double dx, double width) indexAt;
  final String Function(int)? describe;
  final Color focusColor;
  final String? label;
  final Widget child;

  @override
  State<ChartScrub> createState() => _ChartScrubState();
}

class _Step extends Intent {
  const _Step(this.by);

  /// Zero takes the selection away.
  final int by;
}

class _ChartScrubState extends State<ChartScrub> {
  var _focused = false;

  /// The last value of this drag, which the parent may not have shown yet.
  int? _dragged;

  int get _current =>
      (widget.selected ?? widget.count - 1).clamp(0, widget.count - 1);

  void _pick(int? index) {
    Haptics.lightImpact();
    widget.onSelected!(index);
  }

  void _step(int by) {
    if (by == 0) {
      if (widget.selected != null) _pick(null);
      return;
    }
    final next = (_current + by).clamp(0, widget.count - 1);
    if (next != _current) _pick(next);
  }

  void _drag(double dx) {
    final width = context.size!.width;
    final index = widget.indexAt(dx, width);
    if (index == _dragged) return;
    final changed = _dragged != null || index != widget.selected;
    _dragged = index;
    if (changed) _pick(index);
  }

  void _tap(double dx) {
    final index = widget.indexAt(dx, context.size!.width);
    _pick(index == widget.selected ? null : index);
  }

  @override
  Widget build(BuildContext context) {
    final describe = widget.describe;
    if (widget.onSelected == null || widget.count == 0) {
      return Semantics(
        container: true,
        label:
            widget.label ??
            [for (var i = 0; i < widget.count; i++) describe!(i)].join(', '),
        child: widget.child,
      );
    }
    final current = _current;
    String say(int index) =>
        describe?.call(index.clamp(0, widget.count - 1)) ?? '${index + 1}';
    return Semantics(
      container: true,
      label: widget.label,
      value: say(current),
      increasedValue: say(current + 1),
      decreasedValue: say(current - 1),
      onIncrease: current >= widget.count - 1 ? null : () => _step(1),
      onDecrease: current <= 0 ? null : () => _step(-1),
      child: _interactive(),
    );
  }

  Widget _interactive() => FocusableActionDetector(
    shortcuts: const {
      SingleActivator(LogicalKeyboardKey.arrowRight): _Step(1),
      SingleActivator(LogicalKeyboardKey.arrowLeft): _Step(-1),
      SingleActivator(LogicalKeyboardKey.escape): _Step(0),
    },
    actions: {
      _Step: CallbackAction<_Step>(
        onInvoke: (step) {
          _step(step.by);
          return null;
        },
      ),
    },
    onShowFocusHighlight: (focused) => setState(() => _focused = focused),
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      onTapUp: (tap) => _tap(tap.localPosition.dx),
      onHorizontalDragStart: (drag) => _drag(drag.localPosition.dx),
      onHorizontalDragUpdate: (drag) => _drag(drag.localPosition.dx),
      onHorizontalDragEnd: (_) => _dragged = null,
      onHorizontalDragCancel: () => _dragged = null,
      child: CustomPaint(
        foregroundPainter: _focused ? ZFocusRing(widget.focusColor, 8) : null,
        child: widget.child,
      ),
    ),
  );
}
