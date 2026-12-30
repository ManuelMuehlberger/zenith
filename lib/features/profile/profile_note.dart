import 'package:material_ui/material_ui.dart';

import '../../ui/icons.dart';
import '../../ui/surfaces.dart';

/// A note that also arrives when the page was left meanwhile.
void noteOn(
  NavigatorState navigator,
  String text, {
  ZIcon? icon,
  VoidCallback? onUndo,
}) {
  if (!navigator.mounted) return;
  late final OverlayEntry entry;
  entry = OverlayEntry(
    // A note needs a context inside the overlay.
    builder: (context) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) {
          showZNote(context, text, icon: icon, onUndo: onUndo);
        }
        entry
          ..remove()
          ..dispose();
      });
      return const SizedBox.shrink();
    },
  );
  navigator.overlay!.insert(entry);
}
