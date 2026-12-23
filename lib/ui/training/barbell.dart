import 'package:material_ui/material_ui.dart';

import '../../domain/profile.dart';
import '../../domain/wording.dart';
import '../../theme/palettes.dart';
import '../../theme/zenith_tokens.dart';
import '../press.dart';
import 'plates.dart';

/// Height and width of each plate, heaviest first: `base()` in `workout.html`.
const _pickerPlates = [
  Size(20, 132),
  Size(18, 132),
  Size(16, 104),
  Size(13, 78),
  Size(10, 60),
  Size(8, 46),
];

/// The smaller plates of the bar on Home.
const _viewPlates = [
  Size(18, 96),
  Size(18, 96),
  Size(15, 76),
  Size(11, 58),
  Size(9, 44),
  Size(7, 36),
];

/// The padding of a sheet, which the dark band of the bar bleeds into.
const _bleed = 20.0;
const _bandHeight = 164.0;

/// Which plate, and how many of its kind are further in.
typedef _Plate = (int kind, int nth);

List<_Plate> _plates(List<int> load) {
  final count = <int, int>{};
  return [
    for (final kind in load)
      (kind, count.update(kind, (n) => n + 1, ifAbsent: () => 0)),
  ];
}

/// The bar with its plates and the row of plates to add.
///
/// A tap on a plate adds one per side, a tap on the bar takes the outer pair
/// off. It belongs in a sheet: the dark band reaches 20 beyond both sides.
class BarbellPicker extends StatefulWidget {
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
  State<BarbellPicker> createState() => _BarbellPickerState();
}

class _BarbellPickerState extends State<BarbellPicker>
    with SingleTickerProviderStateMixin {
  late final AnimationController _drop = AnimationController(
    vsync: this,
    duration: ZMotion.drop,
    value: 1,
  );

  /// The plates that are dropping in.
  var _fresh = <_Plate>{};

  @override
  void didUpdateWidget(BarbellPicker old) {
    super.didUpdateWidget(old);
    final added = _plates(
      plateLoad(widget.kg, widget.unit),
    ).toSet().difference(_plates(plateLoad(old.kg, old.unit)).toSet());
    if (added.isEmpty || widget.unit != old.unit) return;
    _fresh = added;
    if (ZMotion.calm(context)) {
      _drop.value = 1;
    } else {
      _drop.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _drop.dispose();
    super.dispose();
  }

  /// Changes what is on the bar by [amount] in the shown unit, so that a weight
  /// that cannot be loaded becomes one that can. Adding stops at what the bar
  /// holds.
  void _add(double amount) {
    final shown = loadedWeight(widget.kg, widget.unit) + amount;
    final most = widget.unit == WeightUnit.kg ? 260 : 600;
    if (amount > 0 && shown > most) return;
    widget.onChanged(shown / weightIn(1, widget.unit));
  }

  @override
  Widget build(BuildContext context) {
    final z = context.z;
    final load = plateLoad(widget.kg, widget.unit);
    final plates = platesOf(widget.unit);
    // Five fit. The 25 kg and the 35 lb plate only go on by themselves.
    final offered = widget.unit == WeightUnit.kg
        ? const [1, 2, 3, 4, 5]
        : const [0, 2, 3, 4, 5];
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ZTap(
          label: 'Take the outer plates off',
          value: weightText(widget.kg, widget.unit),
          onDark: true,
          corner: 0,
          onTap: load.isEmpty ? null : () => _add(-2 * plates[load.last].$1),
          child: RepaintBoundary(
            child: CustomPaint(
              size: const Size(double.infinity, _bandHeight),
              painter: _PickerBar(
                plates: _plates(load),
                colors: plates,
                fresh: _fresh,
                drop: _drop,
                band: z.training,
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            for (final kind in offered)
              _RackPlate(
                weight: numberText(plates[kind].$1),
                unit: widget.unit,
                color: plates[kind].$2,
                darkPlate: kind == 0 || kind == 2,
                onTap: () => _add(2 * plates[kind].$1),
              ),
          ],
        ),
      ],
    );
  }
}

/// A plate seen from the front.
class _RackPlate extends StatelessWidget {
  const _RackPlate({
    required this.weight,
    required this.unit,
    required this.color,
    required this.darkPlate,
    required this.onTap,
  });
  final String weight;
  final WeightUnit unit;
  final Color color;
  final bool darkPlate;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ZTap(
    label: 'Add two $weight ${unit.name} plates',
    corner: 30,
    onTap: onTap,
    child: CustomPaint(
      painter: _Face(color),
      child: SizedBox.square(
        dimension: 60,
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              weight,
              style: ZText.label.copyWith(
                color: darkPlate
                    ? PlatePalette.textOnDark
                    : PlatePalette.textOnLight,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// The ring and the two edges of light on a plate from the front.
class _Face extends CustomPainter {
  const _Face(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final circle = Offset.zero & size;
    final disc = Path()..addOval(circle);
    canvas
      ..drawOval(circle, Paint()..color = color)
      ..drawOval(
        circle,
        Paint()
          ..shader = RadialGradient(
            // The corner of the square, where CSS ends a circle gradient.
            radius: 0.7071,
            colors: [
              PlatePalette.ringDark.withValues(alpha: 0),
              PlatePalette.ringDark,
              PlatePalette.ringSoft,
              PlatePalette.ringLight,
            ],
            stops: const [0.58, 0.6, 0.66, 0.7],
          ).createShader(circle),
      )
      ..clipPath(disc);
    void edge(Offset shift, double blur, Color light) => canvas.drawPath(
      Path.combine(
        PathOperation.difference,
        Path()..addRect(circle.inflate(8)),
        disc.shift(shift),
      ),
      Paint()
        ..color = light
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, blur / 2),
    );
    edge(const Offset(0, 2), 1, PlatePalette.textOnDark.withValues(alpha: .45));
    edge(
      const Offset(0, -3),
      3,
      PlatePalette.shine.last.withValues(alpha: .35),
    );
  }

  @override
  bool shouldRepaint(_Face old) => old.color != color;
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

/// The left end of the bar, large, on the dark band.
class _PickerBar extends CustomPainter {
  _PickerBar({
    required this.plates,
    required this.colors,
    required this.fresh,
    required this.drop,
    required this.band,
  }) : super(repaint: drop);

  final List<_Plate> plates;
  final List<(double, Color)> colors;
  final Set<_Plate> fresh;
  final Animation<double> drop;
  final Color band;

  @override
  void paint(Canvas canvas, Size size) {
    final middle = size.height / 2;
    final end = size.width + _bleed;
    canvas.drawRect(
      Rect.fromLTRB(-_bleed, 0, end, size.height),
      Paint()..color = band,
    );
    _metal(
      canvas,
      RRect.fromRectAndCorners(
        Rect.fromLTWH(0, middle - 8.5, 26, 17),
        topLeft: const Radius.circular(3),
        bottomLeft: const Radius.circular(3),
      ),
    );
    // A new plate comes from the open end of the sleeve.
    final away = 30 * (1 - ZMotion.overshoot.transform(drop.value));
    var x = 28.0;
    for (final plate in plates.reversed) {
      final shape = _pickerPlates[plate.$1];
      final shift = fresh.contains(plate) ? away : 0;
      _side(canvas, _upright(x - shift, middle, shape, 3), colors[plate.$1].$2);
      x += shape.width + 2;
    }
    _metal(canvas, _upright(x, middle, const Size(8, 34), 2));
    _metal(
      canvas,
      RRect.fromLTRBR(x + 10, middle - 5, end, middle + 5, Radius.zero),
    );
  }

  @override
  bool shouldRepaint(_PickerBar old) =>
      old.plates.length != plates.length ||
      !old.plates.toSet().containsAll(plates) ||
      old.colors != colors ||
      old.band != band;
}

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
        load: plateLoad(kg, unit),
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
