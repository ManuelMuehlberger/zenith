import 'package:material_ui/material_ui.dart';

import '../../domain/insights.dart';
import '../../domain/strength_waves.dart';
import '../../theme/palettes.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/press.dart';
import '../../ui/text_scale.dart';
import 'strength_texts.dart';
import 'wave_scene.dart';

/// "Overall" and the shown waves with their gain, in two columns, with large
/// text in one.
class StrengthLegend extends StatelessWidget {
  const StrengthLegend({
    required this.model,
    required this.day,
    required this.onOverall,
    required this.onExercise,
    super.key,
  });
  final WaveModel model;

  /// The day whose gains are written.
  final DateTime day;
  final VoidCallback onOverall;
  final ValueChanged<String> onExercise;

  String _gain(ExerciseStrength e) => !model.grown || e.points.length < 2
      ? startText
      : shareText(model.gainOf(e, day));

  @override
  Widget build(BuildContext context) {
    final items = [
      if (model.grown && model.about.isNotEmpty)
        _Item(
          name: 'Overall',
          gain: shareText(averageGain(model.about, model.span.from, day)),
          mark: const _Hill(),
          chosen: model.overallOnly,
          strong: true,
          onTap: onOverall,
        ),
      for (final (rank, e) in model.ranked.indexed)
        _Item(
          name: e.exercise.name,
          gain: _gain(e),
          mark: Container(
            width: 14,
            height: model.markOf(e),
            decoration: BoxDecoration(
              color: WavePalette.ranked[rank],
              borderRadius: const BorderRadius.all(Radius.circular(4)),
            ),
          ),
          onTap: () => onExercise(e.exercise.id),
        ),
    ];
    final one = hasLargeText(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: LayoutBuilder(
        builder: (context, constraints) => Wrap(
          children: [
            for (final item in items)
              SizedBox(
                width: constraints.maxWidth / (one ? 1 : 2),
                // On a narrow phone the gain goes below the name.
                child: item.withBelow(!one && constraints.maxWidth < 340),
              ),
          ],
        ),
      ),
    );
  }
}

class _Item extends StatelessWidget {
  const _Item({
    required this.name,
    required this.gain,
    required this.mark,
    required this.onTap,
    this.chosen,
    this.strong = false,
    this.below = false,
  });
  final String name;
  final String gain;
  final Widget mark;
  final VoidCallback onTap;

  /// Null for one that is not a switch.
  final bool? chosen;
  final bool strong;

  /// Whether the gain stands below the name.
  final bool below;

  _Item withBelow(bool value) => _Item(
    name: name,
    gain: gain,
    mark: mark,
    onTap: onTap,
    chosen: chosen,
    strong: strong,
    below: value,
  );

  Widget _name(TextStyle style) =>
      Text(name, maxLines: 2, overflow: TextOverflow.ellipsis, style: style);

  Widget _gain(TextStyle style) => Text(
    gain,
    style: style.copyWith(
      fontVariations: const [FontVariation('wght', 750)],
      fontFeatures: const [FontFeature.tabularFigures()],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final style = ZText.tiny.copyWith(
      color: WavePalette.text,
      height: 1.1,
      fontVariations: [FontVariation('wght', strong ? 750 : 500)],
    );
    return ZTap(
      label: '$name, $gain',
      selected: chosen,
      onTap: onTap,
      corner: 14,
      onDark: true,
      child: Container(
        constraints: const BoxConstraints(minHeight: ZSize.touch),
        padding: const EdgeInsets.fromLTRB(12, 2, 8, 2),
        decoration: BoxDecoration(
          color: chosen ?? false ? WavePalette.chosen : null,
          borderRadius: const BorderRadius.all(Radius.circular(14)),
        ),
        child: Row(
          spacing: 8,
          children: [
            SizedBox(width: 14, child: Center(child: mark)),
            Expanded(
              child: below
                  ? Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [_name(style), _gain(style)],
                    )
                  : _name(style),
            ),
            if (!below) _gain(style),
          ],
        ),
      ),
    );
  }
}

/// The small hill that stands for the average.
class _Hill extends StatelessWidget {
  const _Hill();

  @override
  Widget build(BuildContext context) =>
      const CustomPaint(size: Size(14, 14), painter: _HillPainter());
}

class _HillPainter extends CustomPainter {
  const _HillPainter();

  @override
  void paint(Canvas canvas, Size size) => canvas.drawPath(
    Path()
      ..moveTo(0, 14)
      ..lineTo(0, 11)
      ..cubicTo(5, 10, 8, 3, 14, 1)
      ..lineTo(14, 14)
      ..close(),
    Paint()..color = WavePalette.overall,
  );

  @override
  bool shouldRepaint(_HillPainter old) => false;
}
