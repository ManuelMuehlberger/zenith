import 'package:material_ui/material_ui.dart';

import '../domain/profile.dart';
import '../domain/wording.dart';
import '../theme/palettes.dart';
import '../theme/zenith_tokens.dart';

// Shells from F2 with the final sizes, labels and callbacks. C5 draws them.

/// One column of the set logger, 48 per value, on dark.
class NumberWheel extends StatelessWidget {
  const NumberWheel({
    required this.value,
    required this.step,
    required this.min,
    required this.max,
    required this.format,
    required this.onChanged,
    required this.onTapValue,
    required this.label,
    super.key,
  });
  final double value;
  final double step;
  final double min;
  final double max;
  final String Function(double) format;
  final ValueChanged<double> onChanged;
  final VoidCallback onTapValue;
  final String label;

  Widget _line(String text, TextStyle style, VoidCallback? onTap) =>
      GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          height: 48,
          child: Center(child: Text(text, style: style)),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final less = value - step < min ? null : value - step;
    final more = value + step > max ? null : value + step;
    final neighbour = ZText.heading.copyWith(
      color: ChartPalette.wheelNeighbour,
    );
    return Semantics(
      container: true,
      label: label,
      value: format(value),
      increasedValue: format(more ?? value),
      decreasedValue: format(less ?? value),
      onIncrease: more == null ? null : () => onChanged(more),
      onDecrease: less == null ? null : () => onChanged(less),
      onTap: onTapValue,
      excludeSemantics: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _line(
            less == null ? '' : format(less),
            neighbour,
            less == null ? null : () => onChanged(less),
          ),
          _line(
            format(value),
            ZText.number.copyWith(color: context.z.onNight),
            onTapValue,
          ),
          _line(
            more == null ? '' : format(more),
            neighbour,
            more == null ? null : () => onChanged(more),
          ),
        ],
      ),
    );
  }
}

/// The bar with its plates and the row of plates to add.
///
/// The shell adds a pair with a tap on a plate and takes the smallest pair off
/// with a tap on the weight.
class BarbellPicker extends StatelessWidget {
  const BarbellPicker({
    required this.kg,
    required this.unit,
    required this.onChanged,
    super.key,
  });
  final double kg;
  final WeightUnit unit;
  final ValueChanged<double> onChanged;

  static const _kgPerLb = 0.45359237;

  @override
  Widget build(BuildContext context) {
    final metric = unit == WeightUnit.kg;
    final plates = metric ? PlatePalette.kg : PlatePalette.lb;
    final factor = metric ? 1.0 : _kgPerLb;
    final bar = (metric ? 20 : 45) * factor;
    final smallest = plates.last.$1 * factor;
    return Column(
      mainAxisSize: MainAxisSize.min,
      spacing: 12,
      children: [
        _PlateButton(
          label: 'Take off the outer plates',
          text: weightText(kg, unit),
          color: context.z.page,
          onTap: () => onChanged((kg - 2 * smallest).clamp(bar, kg)),
        ),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final (plate, color) in plates)
              _PlateButton(
                label: 'Add two ${_plain(plate)} ${unit.name} plates',
                text: _plain(plate),
                color: color,
                onTap: () => onChanged(kg + 2 * plate * factor),
              ),
          ],
        ),
      ],
    );
  }

  static String _plain(double value) => value == value.roundToDouble()
      ? value.toStringAsFixed(0)
      : value.toString();
}

class _PlateButton extends StatelessWidget {
  const _PlateButton({
    required this.label,
    required this.text,
    required this.color,
    required this.onTap,
  });
  final String label;
  final String text;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: label,
    onTap: onTap,
    excludeSemantics: true,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minWidth: 60, minHeight: 60),
        padding: const EdgeInsets.symmetric(horizontal: 8),
        decoration: ShapeDecoration(color: color, shape: const StadiumBorder()),
        child: Center(
          widthFactor: 1,
          heightFactor: 1,
          child: Text(
            text,
            style: ZText.label.copyWith(
              color: color.computeLuminance() < 0.15
                  ? PlatePalette.textOnDark
                  : PlatePalette.textOnLight,
            ),
          ),
        ),
      ),
    ),
  );
}

/// A ruler, 12 per step, with a fixed orange mark. Without [onChanged] it is
/// a picture only.
class ZRuler extends StatelessWidget {
  const ZRuler({
    required this.value,
    required this.step,
    required this.min,
    required this.max,
    required this.major,
    required this.format,
    required this.label,
    this.onChanged,
    this.earlier = const [],
    super.key,
  });
  final double value;
  final double step;
  final double min;
  final double max;

  /// Every how many steps a long, labelled line is drawn.
  final int major;
  final String Function(double) format;
  final String label;
  final ValueChanged<double>? onChanged;

  /// Earlier values, drawn as dots above the lines, oldest lightest.
  final List<double> earlier;

  @override
  Widget build(BuildContext context) {
    final change = onChanged;
    final less = change == null || value - step < min ? null : value - step;
    final more = change == null || value + step > max ? null : value + step;

    Widget side(double? next, String text) => GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: next == null ? null : () => change!(next),
      child: SizedBox(
        width: 64,
        height: 96,
        child: Center(
          child: Text(next == null ? '' : text, style: ZText.title),
        ),
      ),
    );

    return Semantics(
      container: true,
      label: label,
      value: format(value),
      increasedValue: format(more ?? value),
      decreasedValue: format(less ?? value),
      onIncrease: more == null ? null : () => change!(more),
      onDecrease: less == null ? null : () => change!(less),
      excludeSemantics: true,
      child: Container(
        height: 96,
        color: context.z.page,
        child: Row(
          children: [
            side(less, '−'),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(format(value), style: ZText.title),
                  Container(width: 3, height: 32, color: context.z.accent),
                ],
              ),
            ),
            side(more, '+'),
          ],
        ),
      ),
    );
  }
}

/// The loaded bar as a picture, on the first cards of Home.
class BarbellView extends StatelessWidget {
  const BarbellView({required this.kg, required this.unit, super.key});
  final double kg;
  final WeightUnit unit;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: SizedBox(
      height: 96,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(height: 8, color: PlatePalette.metal[1]),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            color: PlatePalette.viewSmall,
            child: Text(
              weightText(kg, unit),
              style: ZText.smallStrong.copyWith(
                color: PlatePalette.textOnLight,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

/// 60 ticks around a value: the cardio clock and the average workout time.
class TickDial extends StatelessWidget {
  const TickDial({
    required this.share,
    required this.value,
    required this.caption,
    this.onTap,
    this.onDark = false,
    super.key,
  });

  /// 1 is a full round. Above 1 the ticks turn white from the start again.
  final double share;
  final String value;
  final String caption;
  final VoidCallback? onTap;
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    final ink = onDark ? context.z.onNight : context.z.ink;
    return Semantics(
      container: true,
      button: onTap != null,
      label: '$value, $caption',
      onTap: onTap,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Center(
          heightFactor: 1,
          child: SizedBox.square(
            dimension: 240,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Positioned.fill(
                  child: CircularProgressIndicator(
                    value: share.clamp(0, 1),
                    strokeWidth: 12,
                    strokeAlign: BorderSide.strokeAlignInside,
                    color: context.z.accent,
                    backgroundColor: onDark
                        ? context.z.trainingRaised
                        : context.z.line,
                  ),
                ),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(value, style: ZText.number.copyWith(color: ink)),
                    Text(caption, style: ZText.small.copyWith(color: ink)),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The line with a mark left of every row of a running workout.
///
/// The [child] starts 52 from the left edge of the rail, so the rail is used
/// across the whole page width.
class ExerciseRail extends StatelessWidget {
  const ExerciseRail({
    required this.child,
    required this.mark,
    this.first = false,
    this.last = false,
    this.restShare,
    this.onDark = false,
    super.key,
  });
  final Widget child;
  final RailMark mark;
  final bool first;
  final bool last;
  final double? restShare;
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    final z = context.z;
    final line = restShare != null
        ? z.accent
        : onDark
        ? ChartPalette.rail
        : z.dashed;
    return Stack(
      children: [
        Positioned(
          left: 25,
          top: first ? 26 : 0,
          bottom: last ? null : 0,
          height: last ? (first ? 0 : 26) : null,
          width: 2,
          child: ColoredBox(color: line),
        ),
        if (mark != RailMark.none)
          Positioned(
            left: 16,
            top: 16,
            child: ExcludeSemantics(
              child: Container(
                width: 20,
                height: 20,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: switch (mark) {
                    RailMark.done => onDark ? z.onNight : z.ink,
                    RailMark.current => z.accent,
                    _ => onDark ? z.training : z.page,
                  },
                  border: mark == RailMark.open || mark == RailMark.add
                      ? Border.all(color: z.dashed, width: 2)
                      : null,
                ),
              ),
            ),
          ),
        Padding(padding: const EdgeInsets.only(left: 52), child: child),
      ],
    );
  }
}

enum RailMark { done, current, open, add, none }
