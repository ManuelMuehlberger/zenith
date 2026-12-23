import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

/// Pulling the running workout down into its bar with a finger.
abstract interface class MinimiseDrag {
  /// False when the page cannot be pulled now.
  bool startDrag();

  /// Moves the page by [delta] pixels, down when positive. False when it is
  /// fully up again.
  bool updateDrag(double delta);

  /// [velocity] in pixels per second, down when positive.
  void endDrag(double velocity);

  /// Null on a page that cannot be minimised this way.
  static MinimiseDrag? of(BuildContext context) =>
      context.getInheritedWidgetOfExactType<MinimiseDragScope>()?.drag;
}

class MinimiseDragScope extends InheritedWidget {
  const MinimiseDragScope({
    required this.drag,
    required super.child,
    super.key,
  });
  final MinimiseDrag drag;

  @override
  bool updateShouldNotify(MinimiseDragScope oldWidget) =>
      drag != oldWidget.drag;
}

/// For the list of a page that can be minimised: a pull that starts while the
/// list is at its top moves the page instead of the list.
class MinimiseScrollController extends ScrollController {
  MinimiseScrollController(this.drag);
  final MinimiseDrag? Function() drag;

  @override
  ScrollPosition createScrollPosition(
    ScrollPhysics physics,
    ScrollContext context,
    ScrollPosition? oldPosition,
  ) => _MinimisePosition(
    physics: physics,
    context: context,
    oldPosition: oldPosition,
    drag: drag,
  );
}

class _MinimisePosition extends ScrollPositionWithSingleContext {
  _MinimisePosition({
    required super.physics,
    required super.context,
    required super.oldPosition,
    required MinimiseDrag? Function() drag,
  }) : _drag = drag;
  final MinimiseDrag? Function() _drag;

  var _fromTop = false;
  MinimiseDrag? _pulled;

  @override
  Drag drag(DragStartDetails details, VoidCallback dragCancelCallback) {
    _fromTop = pixels <= minScrollExtent;
    return super.drag(details, dragCancelCallback);
  }

  @override
  void applyUserOffset(double delta) {
    if (_pulled case final pulled?) {
      if (!pulled.updateDrag(delta)) {
        _pulled = null;
        pulled.endDrag(0);
      }
      return;
    }
    final pull = _fromTop && delta > 0 && pixels <= minScrollExtent;
    final page = pull ? _drag() : null;
    if (page != null && page.startDrag()) {
      _pulled = page..updateDrag(delta);
      return;
    }
    super.applyUserOffset(delta);
  }

  @override
  void goBallistic(double velocity) {
    final pulled = _pulled;
    _pulled = null;
    // Scrolling counts the other way round than the finger moves.
    pulled?.endDrag(-velocity);
    super.goBallistic(pulled == null ? velocity : 0);
  }
}
