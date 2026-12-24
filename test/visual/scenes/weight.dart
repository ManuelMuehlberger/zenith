import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/exercise.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/theme/zenith_tokens.dart';
import 'package:zenith/ui/surfaces.dart';
import 'package:zenith/ui/training.dart';

import '../scene.dart';

/// The weight sheet of the workout with a number in the place of its row of
/// minus, number and plus.
class _Sheet extends StatefulWidget {
  const _Sheet(this.equipment, this.kg, {this.loadsPlates = false});
  final Equipment equipment;
  final double kg;
  final bool loadsPlates;

  @override
  State<_Sheet> createState() => _SheetState();
}

class _SheetState extends State<_Sheet> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => showZSheet<void>(
        context,
        title: 'Weight',
        builder: (context) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: 84,
              child: Center(
                child: Text(
                  '${widget.kg} kg'.replaceAll('.0 ', ' '),
                  style: ZText.title,
                ),
              ),
            ),
            ZWeightPicker(
              equipment: widget.equipment,
              kg: widget.kg,
              unit: WeightUnit.kg,
              loadsPlates: widget.loadsPlates,
              onLoadsPlates: widget.loadsPlates ? (_) {} : null,
              onChanged: (_) {},
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => const Scaffold();
}

Widget _barbell() => const _Sheet(Equipment.barbell, 100);
Widget _machine() => const _Sheet(Equipment.machine, 45);
Widget _dumbbell() => const _Sheet(Equipment.dumbbell, 22);
Widget _plates() => const _Sheet(Equipment.machine, 140, loadsPlates: true);
Widget _bodyweight() => const _Sheet(Equipment.bodyweight, 12.5);

const weightScenes = <Scene>[
  Scene('weight-barbell', page: _barbell),
  Scene('weight-machine', page: _machine),
  Scene('weight-dumbbell', page: _dumbbell),
  Scene('weight-plates', page: _plates),
  Scene('weight-bodyweight', page: _bodyweight),
];
