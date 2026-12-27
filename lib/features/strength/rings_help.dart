import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../domain/strength_rings.dart';
import '../../theme/palettes.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/charts.dart';
import '../../ui/controls.dart';
import '../../ui/surfaces.dart';
import '../../ui/text_scale.dart';

const ringsHelpLabel = 'How to read the rings';

/// How the rings are read. The great jump is only named while there is one.
void showRingsHelp(BuildContext context, {required bool hasJump}) => unawaited(
  showZSheet<void>(
    context,
    title: 'Your last 7 days',
    builder: (context) => _Help(hasJump: hasJump),
    bottom: (context) => Padding(
      padding: const EdgeInsets.only(top: 12),
      child: ZButton('Done', onPressed: () => Navigator.pop(context)),
    ),
  ),
);

class _Help extends StatelessWidget {
  const _Help({required this.hasJump});
  final bool hasJump;

  static const _picture = 124.0;

  @override
  Widget build(BuildContext context) {
    final picture = ExcludeSemantics(
      child: Container(
        width: _picture,
        height: _picture,
        decoration: BoxDecoration(
          color: context.art.rings.ground,
          borderRadius: const BorderRadius.all(
            Radius.circular(ZSize.pictureCorner),
          ),
        ),
        child: CustomPaint(
          painter: RingPainter(
            scene: RingScene.example(),
            view: Rect.fromCircle(center: RingScene.centre, radius: 100),
            colors: ringColorsOf(context),
          ),
        ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 4),
        if (hasLargeText(context)) ...[
          Center(child: picture),
          const SizedBox(height: 12),
          _sentences(context),
        ] else
          Row(
            children: [
              picture,
              const SizedBox(width: 16),
              Expanded(child: _sentences(context)),
            ],
          ),
        const SizedBox(height: 18),
        _marks(context),
        const SizedBox(height: 6),
      ],
    );
  }

  Widget _sentences(BuildContext context) {
    final style = ZText.explain.copyWith(color: context.z.inkSoft);
    final bold = ZText.marked.copyWith(color: context.z.ink);
    Widget sentence(List<(String, bool)> parts) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Text.rich(
        TextSpan(
          children: [
            for (final (text, strong) in parts)
              TextSpan(text: text, style: strong ? bold : null),
          ],
        ),
        style: style,
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        sentence([
          ('The ', false),
          ('white line', true),
          (' is your average of the last 8 weeks.', false),
        ]),
        sentence([
          ('Orange', true),
          (' over it is stronger, a ', false),
          ('dent', true),
          (' is weaker.', false),
        ]),
        sentence([
          ('The ', false),
          ('rings', true),
          (' inside are earlier times.', false),
        ]),
      ],
    );
  }

  Widget _marks(BuildContext context) {
    final colors = ringColorsOf(context);
    final marks = [
      (RingDot.trained, 'Trained'),
      (RingDot.notTrained, 'Not trained'),
      (RingDot.newBest, 'New best'),
      if (hasJump) (RingDot.greatJump, 'Great jump'),
    ];
    Widget mark((RingDot, String) of) => Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 7,
      children: [
        CustomPaint(
          size: const Size.square(22),
          painter: RingDotPainter(of.$1, colors),
        ),
        Flexible(child: Text(of.$2, style: ZText.smallStrong)),
      ],
    );
    // Four stand in two columns, as long as their words have room.
    if (hasJump && !hasLargeText(context)) {
      return Column(
        spacing: 10,
        children: [
          for (var i = 0; i < marks.length; i += 2)
            Row(
              children: [
                for (final of in marks.skip(i).take(2))
                  Expanded(child: mark(of)),
              ],
            ),
        ],
      );
    }
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      spacing: 14,
      runSpacing: 10,
      children: [for (final of in marks) mark(of)],
    );
  }
}
