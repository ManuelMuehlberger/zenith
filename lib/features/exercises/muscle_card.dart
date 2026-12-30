import 'package:material_ui/material_ui.dart';

import '../../domain/exercise.dart';
import '../../domain/muscle.dart';
import '../../domain/wording.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/figure.dart';
import '../../ui/surfaces.dart';
import 'info_cards.dart';

/// The main muscle as the title, the helping ones below it, both sides of the
/// figure with them, and the equipment at the bottom.
class MuscleCard extends StatelessWidget {
  const MuscleCard({
    required this.main,
    required this.helpers,
    required this.shape,
    this.equipment,
    super.key,
  });
  final Equipment? equipment;
  final Muscle main;
  final List<Muscle> helpers;
  final FigureShape shape;

  static const double _height = 222;
  static const double _width = 102;

  /// In the order of the groups (WD2), not in the order they were stored.
  List<String> get _helping => [
    for (final muscle in Muscle.values)
      if (helpers.contains(muscle)) muscle.label,
  ];

  /// `with shoulders and triceps`
  String get _with {
    final names = _helping.map((name) => name.toLowerCase()).toList();
    final last = names.removeLast();
    return 'with ${names.isEmpty ? last : '${names.join(', ')} and $last'}';
  }

  @override
  Widget build(BuildContext context) => ZCard(
    padding: const EdgeInsets.fromLTRB(
      ZSize.cardPadding,
      16,
      ZSize.cardPadding,
      14,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(header: true, child: Text(main.label, style: ZText.heading)),
        if (helpers.isNotEmpty)
          Text(_with, style: ZText.small.copyWith(color: context.z.inkSoft)),
        const SizedBox(height: 8),
        // Smaller where a card beside another has less room.
        FittedBox(fit: BoxFit.scaleDown, child: _figures()),
        if (equipment case final equipment?) ...[
          const SizedBox(height: 6),
          Divider(height: 1, color: context.z.line),
          const SizedBox(height: 12),
          EquipmentRow(equipment),
        ],
      ],
    ),
  );

  Widget _figure(FigureSide side) => SizedBox(
    width: _width,
    height: _height,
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
      if (helpers.isNotEmpty) '${_helping.join(', ')}: $helpsText',
    ].join('. '),
    excludeSemantics: true,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 36,
      children: [_figure(FigureSide.front), _figure(FigureSide.back)],
    ),
  );
}
