import 'package:material_ui/material_ui.dart';

import '../medals.dart';

const _small = 104.0;
const _large = 300.0;

/// Every medal: small and still, and one of each shape large to turn.
class MedalsGallery extends StatelessWidget {
  const MedalsGallery({super.key});

  static final _kinds = [
    [
      for (final (kg, count) in const [
        ('45', 1),
        ('40', 5),
        ('62.5', 8),
        ('70', 11),
        ('100', 13),
      ])
        MedalLook.newBest(kg, count: count),
    ],
    [
      for (final weeks in const [3, 7, 13, 26, 39, 52]) MedalLook.weeks(weeks),
    ],
    [
      for (final count in const [1, 10, 25, 50, 100, 200, 300, 400])
        MedalLook.workouts(count),
    ],
    [for (var q = 2; q <= 8; q++) MedalLook.bodyWeight(q)],
    [
      for (final (step, tonnes) in const [10, 50, 100, 250, 500, 1000].indexed)
        MedalLook.lifted('$tonnes', step: step),
    ],
  ];

  @override
  Widget build(BuildContext context) => Column(
    spacing: 24,
    children: [
      for (final looks in _kinds) ...[
        TurningMedal(looks[2], size: _large, label: looks[2].number),
        Wrap(
          spacing: 12,
          runSpacing: 20,
          children: [
            for (final look in looks)
              Medal(look, size: _small, label: look.number),
          ],
        ),
      ],
      const Wrap(
        spacing: 12,
        children: [
          OpenMedal(
            value: '7',
            unit: 'weeks',
            progress: 3 / 7,
            stripes: 7,
            size: _small,
          ),
          OpenMedal(
            value: '100',
            unit: 'workouts',
            progress: .52,
            stripes: 40,
            size: _small,
          ),
        ],
      ),
    ],
  );
}
