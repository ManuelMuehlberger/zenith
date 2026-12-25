import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../domain/muscle.dart';
import '../../theme/palettes.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/figure.dart';
import 'strength_texts.dart';

/// From the least to the most gained, at [share] of the way.
Color glowColor(double share) {
  final [low, mid, high] = WavePalette.glow;
  return share < 0.5
      ? Color.lerp(low, mid, share * 2)!
      : Color.lerp(mid, high, share * 2 - 1)!;
}

/// Front and back, each muscle brighter the more it has gained. [gains] has
/// the muscles with a value, the others stay grey.
class StrengthGlow extends StatelessWidget {
  const StrengthGlow({
    required this.shape,
    required this.gains,
    required this.selected,
    required this.grown,
    required this.onMuscle,
    super.key,
  });
  final FigureShape shape;
  final Map<Muscle, double> gains;
  final Muscle? selected;

  /// Before anything was repeated there are no gains to tell apart.
  final bool grown;
  final ValueChanged<Muscle> onMuscle;

  static const _figure = Size(160, 348);
  static const _between = 14.0;

  (double, double) get _range => gains.isEmpty
      ? (0, 0)
      : (gains.values.reduce(math.min), gains.values.reduce(math.max));

  bool get _same {
    final (low, high) = _range;
    return (low * 100).round() == (high * 100).round();
  }

  Color _color(double gain) {
    if (!grown) return WavePalette.ranked.first;
    final (low, high) = _range;
    return glowColor(_same ? 0.6 : (gain - low) / (high - low));
  }

  String _words(double gain) => grown ? shareText(gain) : startText;

  Widget _side(FigureSide side, String name) => ConstrainedBox(
    constraints: BoxConstraints.loose(_figure),
    child: BodyFigure(
      shape: shape,
      side: side,
      tones: const {},
      fills: {
        for (final MapEntry(key: muscle, value: gain) in gains.entries)
          if (selected == null || selected == muscle) muscle: _color(gain),
      },
      values: {
        for (final MapEntry(:key, :value) in gains.entries) key: _words(value),
      },
      selected: selected,
      onDark: true,
      onTap: (muscle) {
        if (gains.containsKey(muscle)) onMuscle(muscle);
      },
      semanticLabel: [
        name,
        for (final MapEntry(:key, :value) in gains.entries)
          '${key.label} ${_words(value)}',
      ].join(', '),
    ),
  );

  Widget _scale(BuildContext context) {
    final (low, high) = _range;
    final style = ZText.tiny.copyWith(color: WavePalette.label);
    return ExcludeSemantics(
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        spacing: 10,
        children: [
          Text(shareText(low), style: style),
          Container(
            width: 110,
            height: 8,
            decoration: const BoxDecoration(
              borderRadius: BorderRadius.all(Radius.circular(4)),
              gradient: LinearGradient(colors: WavePalette.glow),
            ),
          ),
          Text(shareText(high), style: style),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 6),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      spacing: 16,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: _between,
          children: [
            Flexible(child: _side(FigureSide.front, 'Front of the body')),
            Flexible(child: _side(FigureSide.back, 'Back of the body')),
          ],
        ),
        if (grown && !_same && selected == null) _scale(context),
      ],
    ),
  );
}
