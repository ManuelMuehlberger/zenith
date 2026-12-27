import 'package:material_ui/material_ui.dart';

import '../theme/zenith_tokens.dart';
import 'icons.dart';
import 'press.dart';

/// The words that open and close what is below or above them, with an arrow
/// that turns over.
// policy: allow-public-api shared by cards that open in place
class ZFoldRow extends StatelessWidget {
  const ZFoldRow(
    this.label, {
    required this.open,
    required this.onTap,
    this.minHeight = ZSize.row,
    super.key,
  });
  final String label;
  final bool open;
  final VoidCallback onTap;
  final double minHeight;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    button: true,
    expanded: open,
    label: label,
    onTap: onTap,
    excludeSemantics: true,
    child: ZPress(
      onTap: onTap,
      corner: ZSize.iconCorner,
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: minHeight),
        child: Row(
          spacing: 12,
          children: [
            Expanded(child: Text(label, style: ZText.label)),
            AnimatedRotation(
              turns: open ? 0.5 : 0,
              duration: ZMotion.calm(context) ? Duration.zero : ZMotion.fold,
              child: ZGlyph(ZIcon.down, size: 20, color: context.z.ink),
            ),
          ],
        ),
      ),
    ),
  );
}
