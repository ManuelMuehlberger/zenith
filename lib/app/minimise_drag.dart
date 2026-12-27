import 'package:material_ui/material_ui.dart';

/// How far down a finger goes before it pulls the page. Longer than any slop on
/// the page, so that what is on it gets the finger first.
const pullSlop = 32.0;

/// A pull goes this much further down than sideways, else it was meant for
/// something else.
const _pullSteepness = 1.5;

/// Whether a finger that went [way] goes clearly down.
bool goesDown(Offset way) => way.dy >= _pullSteepness * way.dx.abs();

/// Whether it pulls the page down.
bool isPull(Offset way) => way.dy >= pullSlop && goesDown(way);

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
