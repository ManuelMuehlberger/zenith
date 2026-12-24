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
