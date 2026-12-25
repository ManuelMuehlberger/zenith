import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../theme/zenith_tokens.dart';
import '../../ui/icons.dart';
import '../../ui/press.dart';

/// Minus, value, plus for one of many sets in a sheet. Holding repeats. A null
/// callback marks the end of the range.
class SetStepper extends StatelessWidget {
  const SetStepper({
    required this.value,
    required this.said,
    required this.width,
    required this.onLess,
    required this.onMore,
    this.lessLabel = 'Less',
    super.key,
  });
  final String value;

  /// `Fewer` for a count.
  final String lessLabel;

  /// What a screen reader adds to Less and More, such as `Set 1, 8 reps`.
  final String said;

  /// The least width of the value.
  final double width;
  final VoidCallback? onLess;
  final VoidCallback? onMore;

  Widget _button(
    BuildContext context,
    ZIcon icon,
    String label,
    VoidCallback? onStep,
  ) {
    final z = context.z;
    return ZTap(
      label: label,
      value: said,
      repeats: true,
      corner: ZSize.touch / 2,
      onTap: onStep == null
          ? null
          : () {
              unawaited(HapticFeedback.lightImpact());
              onStep();
            },
      child: Container(
        width: ZSize.touch,
        height: ZSize.touch,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: onStep == null ? z.line : z.page,
        ),
        child: ZGlyph(icon, size: 22, color: onStep == null ? z.dashed : z.ink),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      _button(context, ZIcon.less, lessLabel, onLess),
      ConstrainedBox(
        constraints: BoxConstraints(minWidth: width),
        child: ExcludeSemantics(
          child: Text(
            value,
            textAlign: TextAlign.center,
            softWrap: false,
            style: ZText.label.copyWith(
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
            // Two steppers share the width of a phone.
            textScaler: MediaQuery.textScalerOf(
              context,
            ).clamp(maxScaleFactor: 1.6),
          ),
        ),
      ),
      _button(context, ZIcon.add, 'More', onMore),
    ],
  );
}
