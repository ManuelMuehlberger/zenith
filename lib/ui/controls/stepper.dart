part of '../controls.dart';

/// Minus, value, plus. Holding a button repeats. A null callback marks the end
/// of the range.
///
/// [size] is 44 in rows and above that in a sheet about one number, where the
/// value is large. [compact] is for several steppers in a row, such as one per
/// set. [valueWidth] replaces the usual width of the value.
class ZStepper extends StatelessWidget {
  const ZStepper({
    required this.value,
    required this.lessLabel,
    required this.moreLabel,
    required this.onLess,
    required this.onMore,
    this.size = 44,
    this.compact = false,
    this.valueWidth,
    super.key,
  });
  final String value;
  final String lessLabel;
  final String moreLabel;
  final VoidCallback? onLess;
  final VoidCallback? onMore;
  final double size;
  final bool compact;
  final double? valueWidth;

  bool get _large => size > ZSize.touch;

  Widget _button(
    BuildContext context, {
    required ZIcon icon,
    required String label,
    required VoidCallback? onStep,
    required bool raised,
  }) {
    final z = context.z;
    final filled = !compact || raised;
    return _Tap(
      label: label,
      repeats: true,
      corner: size / 2,
      onTap: onStep == null
          ? null
          : () {
              unawaited(HapticFeedback.lightImpact());
              onStep();
            },
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: !filled
              ? null
              : onStep == null
              ? z.line
              : compact
              ? z.card
              : z.page,
          boxShadow: compact && raised && onStep != null
              ? ZShadows.header
              : null,
        ),
        child: ZGlyph(icon, size: 22, color: onStep == null ? z.dashed : z.ink),
      ),
    );
  }

  Widget _value() {
    final style = compact
        ? ZText.label
        : _large
        ? ZText.number
        : ZText.heading;
    final text = ConstrainedBox(
      constraints: BoxConstraints(
        minWidth: valueWidth ?? (compact ? 44 : (_large ? 132 : 116)),
      ),
      child: Text(
        value,
        textAlign: TextAlign.center,
        softWrap: false,
        style: _noSpacing
            .merge(style)
            .copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
      ),
    );
    // The large number grows less (TY6).
    return _large
        ? MediaQuery.withClampedTextScaling(maxScaleFactor: 1.3, child: text)
        : text;
  }

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    spacing: _large ? 12 : 0,
    children: [
      _button(
        context,
        icon: ZIcon.less,
        label: lessLabel,
        onStep: onLess,
        raised: false,
      ),
      _value(),
      _button(
        context,
        icon: ZIcon.add,
        label: moreLabel,
        onStep: onMore,
        raised: true,
      ),
    ],
  );
}
