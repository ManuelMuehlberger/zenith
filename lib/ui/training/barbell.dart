import 'package:material_ui/material_ui.dart';

import '../../domain/exercise.dart';
import '../../domain/profile.dart';
import '../../theme/palettes.dart';
import 'plates.dart';
import 'weight_picker.dart';

/// The smaller plates of the bar on Home.
const _viewPlates = [
  Size(18, 96),
  Size(18, 96),
  Size(15, 76),
  Size(11, 58),
  Size(9, 44),
  Size(7, 36),
];

/// The barbell picker on its own, in the colours of the app and with every
/// plate size.
class BarbellPicker extends StatelessWidget {
  const BarbellPicker({
    required this.kg,
    required this.unit,
    required this.onChanged,
    super.key,
  });
  final double kg;
  final WeightUnit unit;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) => ZWeightPicker(
    equipment: Equipment.barbell,
    kg: kg,
    unit: unit,
    onChanged: onChanged,
  );
}

/// A piece of sleeve, collar or shaft.
void _metal(Canvas canvas, RRect shape) => canvas.drawRRect(
  shape,
  Paint()
    ..shader = const LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: PlatePalette.metal,
      stops: PlatePalette.metalStops,
    ).createShader(shape.outerRect),
);

/// A plate seen from the side.
void _side(Canvas canvas, RRect shape, Color color) => canvas
  ..drawRRect(shape, Paint()..color = color)
  ..drawRRect(
    shape,
    Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: PlatePalette.shine,
        stops: PlatePalette.shineStops,
      ).createShader(shape.outerRect),
  );

RRect _upright(double x, double middle, Size size, double corner) =>
    RRect.fromRectAndRadius(
      Rect.fromLTWH(x, middle - size.height / 2, size.width, size.height),
      Radius.circular(corner),
    );

/// The loaded bar as a picture, on the first cards of Home.
class BarbellView extends StatelessWidget {
  const BarbellView({
    required this.kg,
    required this.unit,
    this.onAccent = false,
    super.key,
  });
  final double kg;
  final WeightUnit unit;

  /// True on an orange card, where the large plates are dark instead of orange.
  final bool onAccent;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CustomPaint(
      size: const Size(double.infinity, 96),
      painter: _ViewBar(
        load: [
          for (final plate in plateLoad(kg, unit))
            plateSizes(unit).indexOf(plate),
        ],
        large: onAccent ? PlatePalette.viewDark : PlatePalette.viewAccent,
      ),
    ),
  );
}

/// The whole bar, seen from the front.
class _ViewBar extends CustomPainter {
  const _ViewBar({required this.load, required this.large});
  final List<int> load;
  final Color large;

  @override
  void paint(Canvas canvas, Size size) {
    final middle = size.height / 2;
    var x = 24.0;
    final inner =
        x + load.fold(0.0, (sum, kind) => sum + _viewPlates[kind].width + 2);
    _metal(
      canvas,
      RRect.fromLTRBR(
        inner + 9,
        middle - 4,
        size.width - inner - 9,
        middle + 4,
        Radius.zero,
      ),
    );
    // Both ends are the same, so the right one is the left one mirrored.
    for (final mirrored in [false, true]) {
      canvas.save();
      if (mirrored) {
        canvas
          ..translate(size.width, 0)
          ..scale(-1, 1);
      }
      x = 24;
      _metal(
        canvas,
        RRect.fromLTRBR(0, middle - 4.5, 22, middle + 4.5, Radius.zero),
      );
      for (final kind in load.reversed) {
        final shape = _viewPlates[kind];
        final color = switch (kind) {
          < 3 => large,
          3 => PlatePalette.viewSmall,
          _ => PlatePalette.viewSmallest,
        };
        _side(canvas, _upright(x, middle, shape, 4), color);
        x += shape.width + 2;
      }
      _metal(canvas, _upright(x, middle, const Size(7, 26), 2));
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ViewBar old) =>
      old.large != large || old.load.join() != load.join();
}
