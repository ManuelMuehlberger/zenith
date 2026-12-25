import 'package:material_ui/material_ui.dart';

import 'mood_layout.dart';
import 'mood_view.dart';

/// A tap picks the closest column, a sideways drag runs through them. Screen
/// readers step through them. Scrolling up and down stays with the page.
class MoodGestures extends StatelessWidget {
  const MoodGestures({
    required this.layout,
    required this.view,
    required this.enabled,
    required this.label,
    required this.child,
    super.key,
  });
  final MoodLayout layout;
  final MoodView view;
  final bool enabled;
  final String label;
  final Widget child;

  int get _at => layout.columns.indexWhere(
    (column) => column.bin.from == view.pick?.bin?.from,
  );

  /// Steps to the column before or after the picked one, from the newest.
  void _step(int by) {
    final columns = layout.columns;
    final from = _at < 0 ? columns.length : _at;
    final to = (from + by).clamp(0, columns.length - 1);
    view.choose(MoodPick.column(columns[to].bin));
  }

  void _drag(double x) {
    final bin = layout.near(x)?.bin;
    if (bin == null || view.pick?.bin?.from == bin.from) return;
    view.choose(MoodPick.column(bin));
  }

  @override
  Widget build(BuildContext context) {
    final active = enabled && layout.columns.isNotEmpty;
    return Semantics(
      container: true,
      image: true,
      label: label,
      onDecrease: active ? () => _step(-1) : null,
      onIncrease: active ? () => _step(1) : null,
      value: active ? '${layout.columns.length} columns' : null,
      increasedValue: active ? 'Later' : null,
      decreasedValue: active ? 'Earlier' : null,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onTapUp: active
            ? (details) => view.tap(layout.near(details.localPosition.dx)?.bin)
            : null,
        onHorizontalDragStart: active
            ? (details) => _drag(details.localPosition.dx)
            : null,
        onHorizontalDragUpdate: active
            ? (details) => _drag(details.localPosition.dx)
            : null,
        child: child,
      ),
    );
  }
}
