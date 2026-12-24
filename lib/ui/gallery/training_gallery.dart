import 'package:material_ui/material_ui.dart';

import '../../domain/exercise.dart';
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
  var _bar = 62.5;
  var _body = 78.4;
  var _stack = 45.0;
  var _dumbbell = 22.0;
  var _sled = 140.0;
  var _added = 12.5;
  var _takesPlates = false;
  List<double>? _plates;
  var _minutes = 48.0;

  static String _whole(double value) => value.toStringAsFixed(0);

  /// As in the weight sheet.
  Widget _sheet(BuildContext context, Widget picker) => Container(
    color: context.z.card,
    padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
    child: picker,
  );

  List<Widget> _pickers(BuildContext context) => [
    _sheet(
      context,
      ZWeightPicker(
        equipment: Equipment.barbell,
        kg: _bar,
        unit: WeightUnit.kg,
        plates: _plates,
        onPlates: (plates) => _plates = plates,
        onChanged: (value) => setState(() => _bar = value),
      ),
    ),
    _sheet(
      context,
      ZWeightPicker(
        equipment: Equipment.machine,
        kg: _stack,
        unit: WeightUnit.kg,
        onLoadsPlates: (on) => setState(() => _takesPlates = on),
        loadsPlates: _takesPlates,
        onChanged: (value) => setState(() => _stack = value),
      ),
    ),
    _sheet(
      context,
      ZWeightPicker(
        equipment: Equipment.dumbbell,
        kg: _dumbbell,
        unit: WeightUnit.kg,
        onChanged: (value) => setState(() => _dumbbell = value),
      ),
    ),
    _sheet(
      context,
      ZWeightPicker(
        equipment: Equipment.machine,
        kg: _sled,
        unit: WeightUnit.kg,
        loadsPlates: true,
        colours: PlateColours.competition,
        onChanged: (value) => setState(() => _sled = value),
      ),
    ),
    _sheet(
      context,
      ZWeightPicker(
        equipment: Equipment.bodyweight,
        kg: _added,
        unit: WeightUnit.kg,
        onChanged: (value) => setState(() => _added = value),
      ),
    ),
    _sheet(
      context,
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          for (final size in plateSizes(WeightUnit.lb))
            PlateFace(
              weight: size,
              unit: WeightUnit.lb,
              colours: PlateColours.iron,
              size: 42,
              off: size == 35,
            ),
        ],
      ),
    ),
  ];

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 10,
    children: [
      ..._pickers(context),
      // As on the first cards of Home.
      ColoredBox(
        color: context.z.accent,
        child: BarbellView(kg: _bar, unit: WeightUnit.kg, onAccent: true),
      ),
      BarbellView(kg: _bar, unit: WeightUnit.kg),
      ZRuler(
        value: _body,
        grid: const StepGrid(0.1),
        min: 20,
        max: 300,
        major: 10,
        large: true,
        format: _whole,
        label: 'Body weight',
        onChanged: (value) => setState(() => _body = value),
        earlier: const [76.8, 76.9, 77.1, 77, 77.3, 77.5, 77.4, 77.7, 77.9],
      ),
      Center(
        child: SizedBox(
          width: 350,
          child: ZRuler(
            value: _minutes,
            grid: const StepGrid(1),
            min: 1,
            max: 300,
            major: 10,
            format: _whole,
            label: 'Workout time',
            onChanged: (value) => setState(() => _minutes = value),
          ),
        ),
      ),
      Container(
        color: context.z.training,
        child: TickDial(
          share: 0.42,
          value: '4:12',
          caption: 'of 10 min',
          onDark: true,
          onTap: () {},
        ),
      ),
      Container(
        color: context.z.training,
        child: const TickDial(
          share: 1.2,
          value: '12:00',
          caption: 'of 10 min',
          onDark: true,
        ),
      ),
      Container(
        color: context.z.card,
        child: const TickDial(share: 0.9, value: '54', caption: 'min average'),
      ),
      Container(
        color: context.z.card,
        child: const TickDial(share: 1.2, value: '72', caption: 'min average'),
      ),
    ],
  );
}
