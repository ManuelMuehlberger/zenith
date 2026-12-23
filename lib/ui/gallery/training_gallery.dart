import 'package:material_ui/material_ui.dart';

import '../../domain/profile.dart';
import '../../theme/zenith_tokens.dart';
import '../training.dart';

/// Every state of the components in training.dart.
class TrainingGallery extends StatefulWidget {
  const TrainingGallery({super.key});

  @override
  State<TrainingGallery> createState() => _TrainingGalleryState();
}

class _TrainingGalleryState extends State<TrainingGallery> {
  var _reps = 8.0;
  var _kg = 62.5;

  static String _whole(double value) => value.toStringAsFixed(0);
  static String _decimal(double value) => value.toStringAsFixed(1);

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 10,
    children: [
      Container(
        color: context.z.training,
        child: NumberWheel(
          value: _reps,
          step: 1,
          min: 1,
          max: 50,
          format: _whole,
          onChanged: (value) => setState(() => _reps = value),
          onTapValue: () {},
          label: 'Reps',
        ),
      ),
      BarbellPicker(
        kg: _kg,
        unit: WeightUnit.kg,
        onChanged: (value) => setState(() => _kg = value),
      ),
      BarbellView(kg: _kg, unit: WeightUnit.kg),
      ZRuler(
        value: _kg,
        step: 0.5,
        min: 20,
        max: 300,
        major: 10,
        format: _decimal,
        label: 'Body weight',
        onChanged: (value) => setState(() => _kg = value),
        earlier: const [61, 62],
      ),
      const TickDial(share: 0.7, value: '10:24', caption: 'of 15 min'),
      Container(
        color: context.z.training,
        child: const TickDial(
          share: 1.2,
          value: '18:00',
          caption: 'of 15 min',
          onDark: true,
        ),
      ),
      for (final mark in RailMark.values)
        ExerciseRail(
          mark: mark,
          first: mark == RailMark.values.first,
          last: mark == RailMark.values.last,
          restShare: mark == RailMark.current ? 0.5 : null,
          child: SizedBox(height: ZSize.row, child: Text(mark.name)),
        ),
    ],
  );
}
