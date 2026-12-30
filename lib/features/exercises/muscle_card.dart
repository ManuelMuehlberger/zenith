import 'package:material_ui/material_ui.dart';

import '../../domain/exercise.dart';
import '../../domain/muscle.dart';
import '../../domain/wording.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/figure.dart';
import '../../ui/surfaces.dart';
import 'info_cards.dart';

/// The main muscle as the title, the helping ones below it, both sides of the
/// figure with them, and the equipment at the bottom. Where the part of the
/// main muscle is known it is the title, and the muscle moves below it.
class MuscleCard extends StatelessWidget {
  const MuscleCard({
    required this.main,
    required this.helpers,
    required this.shape,
    this.parts = const {},
    this.alsoWorks = const [],
    this.equipment,
    super.key,
  });
  final Equipment? equipment;
  final Muscle main;
  final List<Muscle> helpers;
  final FigureShape shape;

  /// See [ExerciseInfo.parts] and [ExerciseInfo.alsoWorks].
  final Map<Muscle, MusclePart> parts;
  final List<MusclePart> alsoWorks;

  static const double _height = 222;
  static const double _width = 102;

  MusclePart? get _part => parts[main];

  String get _title => _part?.label ?? main.label;

  /// In the order of the groups (WD2), not in the order they were stored, each
  /// with its part where there is one.
  List<String> get _helping => [
    for (final muscle in Muscle.values)
      if (helpers.contains(muscle)) parts[muscle]?.label ?? muscle.label,
  ];

  /// `with shoulders and triceps`, or with a part as the title
  /// `Back, with middle back and biceps`. Empty without either.
  String get _with {
    final names = [
      for (final part in alsoWorks) part.label,
      ..._helping,
    ].map((name) => name.toLowerCase()).toList();
    // The title `Chest` says the muscle already.
    final muscle = _title == main.label ? '' : main.label;
    if (names.isEmpty) return muscle;
    final last = names.removeLast();
    final list = names.isEmpty ? last : '${names.join(', ')} and $last';
    return '${muscle.isEmpty ? '' : '$muscle, '}with $list';
  }

  /// The main part in full colour, the others that work in the light one.
  Map<MusclePart, MuscleTone> get _partTones => {
    // The data names the chest once: what inclines work is light on the rest.
    if (_part == MusclePart.upperChest) MusclePart.chest: MuscleTone.helper,
    for (final muscle in helpers) ?parts[muscle]: MuscleTone.helper,
    for (final part in alsoWorks) part: MuscleTone.helper,
    ?_part: MuscleTone.main,
  };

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
        Semantics(header: true, child: Text(_title, style: ZText.heading)),
        if (_with.isNotEmpty)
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
      partTones: _partTones,
      semanticLabel: '',
    ),
  );

  /// Both sides say the same, so they are read once.
  Widget _figures() => Semantics(
    container: true,
    image: true,
    label: [
      '$_title: Main',
      if (alsoWorks.isNotEmpty)
        'Also ${alsoWorks.map((part) => part.label).join(', ')}',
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
