import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/minimise_drag.dart';
import 'notch_drag.dart';
import 'window_motion.dart';

/// How far above and below the fields that turn a finger rolls nothing: it was
/// meant for them.
const turnMargin = 12.0;

/// The row of the fields that turn. A vertical drag that starts on it, between
/// its fields or within [turnMargin] of it never rolls the exercises.
// policy: allow-public-api marks the rows the window keeps still on
class TurnRow extends StatelessWidget {
  const TurnRow({required this.child, super.key});
  final Widget child;

  @override
  Widget build(BuildContext context) => MetaData(
    metaData: TurnRow,
    behavior: HitTestBehavior.opaque,
    child: child,
  );
}

/// What a finger on the window does. With [still] it does nothing.
enum _Drag { notches, content, minimise, still }

/// A vertical drag on the window: it rolls the exercises, scrolls the content
/// of a card that is too low, or pulls the page down at the very top.
class WindowGestures extends StatefulWidget {
  const WindowGestures({
    required this.motion,
    required this.first,
    required this.last,
    required this.contentAt,
    required this.child,
    this.enabled = true,
    super.key,
  });
  final WindowMotion motion;

  /// The ends of the window.
  final int first;
  final int last;

  /// The content of the card when the height [contentAt] is on it and it can
  /// scroll.
  final ScrollController? Function(double y) contentAt;

  /// False while a row is moved.
  final bool enabled;
  final Widget child;

  @override
  State<WindowGestures> createState() => _WindowGesturesState();
}

class _WindowGesturesState extends State<WindowGestures> {
  _Drag? _drag;
  double? _downY;
  var _downX = 0.0;

  /// The finger came down on or near a [TurnRow].
  var _onTurnRow = false;
  var _lastY = 0.0;
  ScrollController? _content;
  MinimiseDrag? _page;

  WindowMotion get _motion => widget.motion;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    explicitChildNodes: true,
    onScrollUp: _motion.aim < widget.last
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
        onVerticalDragDown: _came,
        onVerticalDragStart: _start,
        onVerticalDragUpdate: _update,
        onVerticalDragEnd: (details) =>
            _end(details.velocity.pixelsPerSecond.dy),
        onVerticalDragCancel: () => _end(0),
        child: widget.child,
      ),
    ),
  );

  /// Asked as the finger comes down, while everything is where it was seen.
  void _came(DragDownDetails details) {
    final box = context.findRenderObject()! as RenderBox;
    _onTurnRow = const [-turnMargin, 0.0, turnMargin].any((dy) {
      final hit = BoxHitTestResult();
      box.hitTest(hit, position: details.localPosition + Offset(0, dy));
      return hit.path.any((entry) {
        final target = entry.target;
        return target is RenderMetaData && target.metaData == TurnRow;
      });
    });
  }

  void _start(DragStartDetails details) {
    if (!widget.enabled) return;
    _downY = _lastY = details.globalPosition.dy;
    _downX = details.globalPosition.dx;
    _drag = null;
    _content = widget.contentAt(details.localPosition.dy);
    _touch(details.sourceTimeStamp);
  }

  /// The notches count from here.
  void _touch(Duration? time) => _motion.touch(
    _lastY,
    time ?? Duration.zero,
    first: widget.first,
    last: widget.last,
  );

  void _update(DragUpdateDetails details) {
    final down = _downY;
    if (down == null) return;
    _lastY = details.globalPosition.dy;
    var delta = details.delta.dy;
    if (_drag == null) {
      if ((_lastY - down).abs() < notchSlop) return;
      delta = _lastY - down;
      final way = Offset(details.globalPosition.dx - _downX, delta);
      _drag = _decide(way);
      // Maybe a pull: it shows once it is long enough.
      if (_drag == null) return;
      // The page starts where the finger is, without a jump.
      if (_drag == _Drag.minimise) delta -= pullSlop;
    }
    switch (_drag!) {
      case _Drag.still:
        break;
      case _Drag.notches:
        _motion.move(_lastY, details.sourceTimeStamp ?? Duration.zero);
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

  /// The content of the card scrolls first. A clear pull down at the very top
  /// takes the page along. Null while it is too short to tell.
  _Drag? _decide(Offset way) {
    final delta = way.dy;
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
    if (_onTurnRow) {
      _motion.release(_downY!);
      return _Drag.still;
    }
    if (delta > 0 && _motion.position.value <= widget.first + 0.01) {
      return _pull(way);
    }
    return _Drag.notches;
  }

  _Drag? _pull(Offset way) {
    final page = MinimiseDrag.of(context);
    if (page == null) return _Drag.notches;
    // Straight enough, only not far enough yet.
    if (way.dy < pullSlop && goesDown(way)) return null;
    if (!isPull(way)) return _Drag.notches;
    if (!page.startDrag()) return _Drag.notches;
    _motion.release(_downY!);
    _page = page;
    return _Drag.minimise;
  }

  /// [velocity] in pixels per second, down when positive.
  void _end(double velocity) {
    if (_downY == null) return;
    _downY = null;
    switch (_drag) {
      case _Drag.minimise:
        _page?.endDrag(velocity);
        _page = null;
      case _Drag.content || _Drag.still:
        break;
      case _Drag.notches || null:
        _motion.release(_lastY);
    }
    _drag = null;
  }
}
