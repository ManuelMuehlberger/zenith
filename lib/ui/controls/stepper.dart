part of '../controls.dart';

/// Minus, value, plus. Holding a button repeats. A null callback marks the end
/// of the range.
///
/// [size] is 44 in rows and above that in a sheet about one number, where the
/// value is large. [compact] is for several steppers in a row, such as one per
/// set. [valueWidth] replaces the usual width of the value. With [onValue] a tap
/// on the value does something, which [valueLabel] names.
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
    this.onValue,
    this.valueLabel,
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
  final VoidCallback? onValue;
  final String? valueLabel;

  bool get _large => size > ZSize.touch;

  Widget _button(
    BuildContext context, {
    required ZIcon icon,
    required String label,
    required VoidCallback? onStep,
  }) {
    final z = context.z;
    return ZTap(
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
          color: onStep == null ? z.line : z.fill,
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
        style: style.copyWith(
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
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
      _button(context, icon: ZIcon.less, label: lessLabel, onStep: onLess),
      if (onValue == null)
        _value()
      else
        ZTap(
          label: valueLabel ?? value,
          corner: ZSize.iconCorner,
          onTap: onValue,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: ZSize.touch),
            child: Center(widthFactor: 1, child: _value()),
          ),
        ),
      _button(context, icon: ZIcon.add, label: moreLabel, onStep: onMore),
    ],
  );
}
