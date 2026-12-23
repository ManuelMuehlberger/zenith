import 'package:material_ui/material_ui.dart';

import '../domain/muscle.dart';
import '../theme/palettes.dart';
import '../theme/zenith_tokens.dart';

// Shell from F2 with the final size, labels and taps. C3 draws the figure.

/// How a muscle is filled.
enum MuscleTone { none, light, medium, strong, main, helper }

/// Tones from amounts: share of the largest value, limits 0.35 and 0.8.
Map<Muscle, MuscleTone> tonesFor(Map<Muscle, double> amounts) {
  var largest = 0.0;
  for (final amount in amounts.values) {
    if (amount > largest) largest = amount;
  }
  return {
    for (final MapEntry(key: muscle, value: amount) in amounts.entries)
      muscle: amount <= 0
          ? MuscleTone.none
          : amount / largest < 0.35
          ? MuscleTone.light
          : amount / largest < 0.8
          ? MuscleTone.medium
          : MuscleTone.strong,
  };
}

/// Fits its box, view box 180 × 392. With [onTap] every muscle is a button.
class BodyFigure extends StatelessWidget {
  const BodyFigure({
    required this.shape,
    required this.side,
    required this.tones,
    this.selected,
    this.onTap,
    this.onDark = false,
    required this.semanticLabel,
    super.key,
  });
  final FigureShape shape;
  final FigureSide side;
  final Map<Muscle, MuscleTone> tones;
  final Muscle? selected;
  final ValueChanged<Muscle>? onTap;
  final bool onDark;
  final String semanticLabel;

  static const _muscles = {
    FigureSide.front: [
      Muscle.shoulders,
      Muscle.chest,
      Muscle.biceps,
      Muscle.core,
      Muscle.quads,
      Muscle.calves,
    ],
    FigureSide.back: [
      Muscle.back,
      Muscle.triceps,
      Muscle.glutes,
      Muscle.hamstrings,
      Muscle.calves,
    ],
  };

  Color _colorOf(MuscleTone tone) => switch (tone) {
    MuscleTone.none => onDark ? FigurePalette.noneOnDark : FigurePalette.none,
    MuscleTone.light => FigurePalette.light,
    MuscleTone.medium => FigurePalette.medium,
    MuscleTone.strong => FigurePalette.strong,
    MuscleTone.main => FigurePalette.main,
    MuscleTone.helper => FigurePalette.helper,
  };

  Widget _part(BuildContext context, Muscle muscle) {
    final tone = tones[muscle] ?? MuscleTone.none;
    final part = Container(
      margin: const EdgeInsets.all(1),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: _colorOf(tone),
        border: muscle == selected
            ? Border.all(width: 2, color: context.z.ink)
            : null,
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          muscle.label,
          style: ZText.tiny.copyWith(
            color: onDark && tone == MuscleTone.none
                ? context.z.onNight
                : context.z.ink,
          ),
        ),
      ),
    );
    if (onTap == null) return ExcludeSemantics(child: part);
    return Semantics(
      button: true,
      selected: muscle == selected,
      label: muscle.label,
      onTap: () => onTap!(muscle),
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => onTap!(muscle),
        child: part,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    explicitChildNodes: true,
    label: semanticLabel,
    child: AspectRatio(
      aspectRatio: 180 / 392,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final muscle in _muscles[side]!)
            Expanded(child: _part(context, muscle)),
        ],
      ),
    ),
  );
}
