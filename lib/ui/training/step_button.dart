import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../theme/zenith_tokens.dart';
import '../haptics.dart';
import '../icons.dart';
import '../press.dart';

/// Minus or plus where the value beside it is not the one of a `ZStepper`: a
/// number with a small unit across a sheet, or the level on dark. Holding
/// repeats (CH5).
// policy: allow-public-api minus and plus beside a large number
class StepButton extends StatelessWidget {
  const StepButton({
    required this.icon,
    required this.label,
    required this.onStep,
    required this.size,
    this.onDark = false,
    super.key,
  });
  final ZIcon icon;
  final String label;

  /// Null at the end of the range.
  final VoidCallback? onStep;
  final double size;
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    final z = context.z;
    final step = onStep;
    return ZTap(
      label: label,
      repeats: true,
      onDark: onDark,
      corner: size / 2,
      onTap: step == null
          ? null
          : () {
              unawaited(Haptics.lightImpact());
              step();
            },
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: onDark
              ? z.trainingRaised
              : step == null
              ? z.line
              : z.fill,
        ),
        child: ZGlyph(
          icon,
          size: 22,
          color: step == null
              ? z.dashed
              : onDark
              ? z.onNight
              : z.ink,
        ),
      ),
    );
  }
}
