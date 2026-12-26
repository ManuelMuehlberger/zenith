import 'package:material_ui/material_ui.dart';

import '../../domain/muscle.dart';
import '../../domain/wording.dart';
import '../../theme/palettes.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/figure.dart';
import '../../ui/surfaces.dart';
import '../../ui/text_scale.dart';

/// The main and helping muscles in words and on both sides of the figure.
class MuscleCard extends StatelessWidget {
  const MuscleCard({
    required this.main,
    required this.helpers,
    required this.shape,
    super.key,
  });
  final Muscle main;
  final List<Muscle> helpers;
  final FigureShape shape;

  /// In the order of the groups (WD2), not in the order they were stored.
  String get _helping => [
    for (final muscle in Muscle.values)
      if (helpers.contains(muscle)) muscle.label,
  ].join(', ');

  @override
  Widget build(BuildContext context) {
    // Large words need the whole width (TY7).
    final stacked = hasLargeText(context);
    return ZCard(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      child: stacked
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 12,
              children: [
                _legend(context),
                Center(child: _figures()),
              ],
            )
          : Row(
              children: [
                Expanded(child: _legend(context)),
                _figures(),
              ],
            ),
    );
  }

  Widget _legend(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 10,
    children: [
      Semantics(header: true, child: const Text('Muscles', style: ZText.label)),
      _entry(context, FigurePalette.main, main.label, 'Main'),
      if (helpers.isNotEmpty)
        _entry(context, context.art.figure.helper, _helping, helpsText),
    ],
  );

  Widget _entry(BuildContext context, Color dot, String name, String role) =>
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            margin: const EdgeInsets.only(top: 5),
            width: 12,
            height: 12,
            decoration: BoxDecoration(
              color: dot,
              borderRadius: const BorderRadius.all(Radius.circular(4)),
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name, style: ZText.name),
                Text(
                  role,
                  style: ZText.tiny.copyWith(color: context.z.inkSoft),
                ),
              ],
            ),
          ),
        ],
      );

  Widget _figure(FigureSide side) => SizedBox(
    width: 86,
    height: 188,
    child: BodyFigure(
      shape: shape,
      side: side,
      tones: {
        main: MuscleTone.main,
        for (final muscle in helpers) muscle: MuscleTone.helper,
      },
      semanticLabel: '',
    ),
  );

  /// Both sides say the same, so they are read once.
  Widget _figures() => Semantics(
    container: true,
    image: true,
    label: [
      '${main.label}: Main',
      if (helpers.isNotEmpty) '$_helping: $helpsText',
    ].join('. '),
    excludeSemantics: true,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 8,
      children: [_figure(FigureSide.front), _figure(FigureSide.back)],
    ),
  );
}
