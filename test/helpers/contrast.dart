import 'package:material_ui/material_ui.dart';

/// The contrast of WCAG. A see-through [foreground] is laid on [background]
/// first.
double contrastOf(Color foreground, Color background) {
  final a = Color.alphaBlend(foreground, background).computeLuminance();
  final b = background.computeLuminance();
  return a > b ? (a + 0.05) / (b + 0.05) : (b + 0.05) / (a + 0.05);
}
