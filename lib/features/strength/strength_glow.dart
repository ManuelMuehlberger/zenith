import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../domain/muscle.dart';
import '../../theme/palettes.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/figure.dart';
import 'strength_texts.dart';

/// From the least to the most gained, or with [lost] lost, at [share] of the
/// way.
Color glowColor(double share, {bool lost = false}) {
  final [low, mid, high] = lost ? WavePalette.loss : WavePalette.glow;
  return share < 0.5
      ? Color.lerp(low, mid, share * 2)!
      : Color.lerp(mid, high, share * 2 - 1)!;
}

/// Front and back, each muscle brighter the more it has gained, and in steel
/// the more it has lost. [gains] has the muscles with a value, the others stay
/// dark grey.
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

  /// The scale, the least of one side of it and the gap at zero.
  static const _wide = 130.0;
  static const _least = 20.0;
  static const _zero = 4.0;

  /// The smallest loss, that reads -1%.
  static const _first = .0051;

  (double, double) get _range => gains.isEmpty
      ? (0, 0)
      : (gains.values.reduce(math.min), gains.values.reduce(math.max));

  bool get _same {
    final (low, high) = _range;
    return (low * 100).round() == (high * 100).round();
  }

  /// As it is written: what reads 0% is no loss.
  static bool _lost(double gain) => (gain * 100).round() < 0;

  /// Whether some gained and some lost. Then zero is where both begin, and both
  /// sides have one measure.
  bool get _mixed {
    final (low, high) = _range;
    return _lost(low) && !_lost(high);
  }

  Color _color(double gain) {
    if (!grown) return WavePalette.ranked.first;
    final (low, high) = _range;
    final lost = _lost(gain);
    if (_same) return glowColor(0.6, lost: lost);
    if (_mixed) {
      return glowColor(gain.abs() / math.max(-low, high), lost: lost);
    }
    final share = (gain - low) / (high - low);
    return glowColor(lost ? 1 - share : share, lost: lost);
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
          SizedBox(width: _wide, height: 8, child: _bar(low, high)),
          Text(shareText(high), style: style),
        ],
      ),
    );
  }

  /// The colours between the two ends. Losses and gains have a piece each, as
  /// long as they reach.
  Widget _bar(double low, double high) {
    Widget piece(double from, double to) => DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: const BorderRadius.all(Radius.circular(4)),
        gradient: LinearGradient(
          colors: [
            for (final at in const [0.0, 0.25, 0.5, 0.75, 1.0])
              _color(from + (to - from) * at),
          ],
        ),
      ),
    );
    if (!_mixed) return piece(low, high);
    // Each stays long enough to be seen.
    final lost = (_wide * low / (low - high)).clamp(_least, _wide - _least);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: _zero,
      children: [
        SizedBox(width: lost - _zero / 2, child: piece(low, -_first)),
        Expanded(child: piece(0, high)),
      ],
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
