import 'dart:async';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/exercise.dart';
import '../../domain/profile.dart';
import '../../domain/weight_step.dart';
import '../../domain/wording.dart';
import '../../theme/palettes.dart';
import '../../theme/zenith_tokens.dart';
import '../press.dart';
import 'plate_drawings.dart';

/// A tile and the gap after it.
const _tile = 66.0;

/// One dumbbell that grows with its weight, and the usual sizes beside each
/// other.
class DumbbellPicker extends StatefulWidget {
  const DumbbellPicker({
    required this.kg,
    required this.unit,
    required this.onChanged,
    super.key,
  });
  final double kg;
  final WeightUnit unit;
  final ValueChanged<double> onChanged;

  @override
  State<DumbbellPicker> createState() => _DumbbellPickerState();
}

class _DumbbellPickerState extends State<DumbbellPicker> {
  late final ScrollController _scroll = ScrollController(
    initialScrollOffset: _sizes.selected * _tile,
  );

  /// The sizes of the grid, with the weight that is shown among them also when
  /// it is none of them.
  ({int count, int selected, double Function(int) at}) get _sizes {
    final grid = weightGrid(Equipment.dumbbell, widget.unit);
    final shown = shownWeight(widget.kg, widget.unit);
    final position = grid.positionOf(shown);
    final usual = position >= 0.5 && (position - position.round()).abs() < 1e-6;
    final selected = usual ? position.round() - 1 : position.floor();
    double at(int place) {
      if (usual) return grid.valueAt(place + 1.0);
      if (place == selected) return shown;
      return grid.valueAt(place < selected ? place + 1.0 : place.toDouble());
    }

    final count = grid.positionOf(heaviestShown).floor() + (usual ? 0 : 1);
    return (count: count, selected: selected, at: at);
  }

  @override
  void didUpdateWidget(DumbbellPicker old) {
    super.didUpdateWidget(old);
    if (old.kg == widget.kg && old.unit == widget.unit) return;
    final offset = _sizes.selected * _tile;
    if (!_scroll.hasClients) return;
    if (ZMotion.calm(context)) {
      _scroll.jumpTo(offset);
    } else {
      unawaited(
        _scroll.animateTo(
          offset,
          duration: ZMotion.press,
          curve: ZMotion.settle,
        ),
      );
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _pick(double shown) {
    unawaited(HapticFeedback.lightImpact());
    widget.onChanged(shown / weightIn(1, widget.unit));
  }

  @override
  Widget build(BuildContext context) {
    final z = context.z;
    final shown = shownWeight(widget.kg, widget.unit);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ExcludeSemantics(
          child: CustomPaint(
            size: const Size(double.infinity, 190),
            painter: _Dumbbell(
              number: numberText(shown),
              kg: widget.kg,
              colors: z,
            ),
          ),
        ),
        const SizedBox(height: 14),
        SizedBox(height: 52, child: _row()),
        const SizedBox(height: 14),
        Text(
          'For one dumbbell',
          textAlign: TextAlign.center,
          style: ZText.small.copyWith(color: z.inkSoft),
        ),
      ],
    );
  }

  Widget _row() => LayoutBuilder(
    builder: (context, constraints) {
      final sizes = _sizes;
      return ListView.builder(
        controller: _scroll,
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        // The first and the last can reach the middle.
        padding: EdgeInsets.symmetric(
          horizontal: max(0, (constraints.maxWidth - _tile) / 2),
        ),
        itemExtent: _tile,
        itemCount: sizes.count,
        itemBuilder: (context, place) =>
            _size(context, sizes.at(place), place == sizes.selected),
      );
    },
  );

  Widget _size(BuildContext context, double weight, bool on) {
    final z = context.z;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: ZTap(
        label: '${numberText(weight)} ${widget.unit.name}',
        selected: on,
        corner: 18,
        onTap: () => _pick(weight),
        child: Container(
          padding: const EdgeInsets.all(6),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: on ? z.selected : z.page,
            borderRadius: BorderRadius.circular(18),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              numberText(weight),
              style: ZText.label.copyWith(
                fontSize: on ? 20 : null,
                color: on ? z.onSelected : z.ink,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Dumbbell extends PickerDrawing {
  const _Dumbbell({
    required this.number,
    required this.kg,
    required this.colors,
  }) : super(190);
  final String number;
  final double kg;
  final ZColors colors;

  @override
  void draw(Canvas canvas, double end) {
    const grip = Rect.fromLTWH(137, 85, 116, 20);
    canvas.drawRRect(
      RRect.fromRectAndRadius(grip, const Radius.circular(8)),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: PlatePalette.metal,
          stops: PlatePalette.metalStops,
        ).createShader(grip),
    );
    for (var x = 155.0; x <= 236; x += 9) {
      canvas.drawLine(
        Offset(x, 86),
        Offset(x, 104),
        Paint()
          ..color = PlatePalette.knurl
          ..strokeWidth = 2,
      );
    }
    // 1 at 22 kg, and the heads stop growing at 60.
    final size = 0.75 + 0.5 * min(max(kg, 0), 60) / 44;
    for (final side in [-1.0, 1.0]) {
      _head(canvas, side, size);
    }
  }

  void _head(Canvas canvas, double side, double size) {
    // [side] is -1 on the left; 54 from the middle is where the head begins.
    double x(double out) => 195 + side * (54 + out);
    final wide = 49 * size;
    final high = 52.2 * size;
    final cut = 12 * size;
    final shape = Path()
      ..addPolygon([
        Offset(x(wide), 95 - high + cut),
        Offset(x(wide - 10), 95 - high),
        Offset(x(10), 95 - high),
        Offset(x(0), 95 - high + cut),
        Offset(x(0), 95 + high - cut),
        Offset(x(10), 95 + high),
        Offset(x(wide - 10), 95 + high),
        Offset(x(wide), 95 + high - cut),
      ], true);
    final dark = Paint()..color = PlatePalette.dumbbell;
    canvas
      ..drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(x(-3), 95), width: 9, height: 34),
          const Radius.circular(3),
        ),
        Paint()..color = PlatePalette.dumbbellCollar,
      )
      ..drawPath(shape, dark)
      ..drawPath(
        shape,
        dark
          ..style = PaintingStyle.stroke
          ..strokeWidth = 6
          ..strokeJoin = StrokeJoin.round,
      )
      ..drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(x(wide - 11), 95),
            width: 6,
            height: 2 * high - 16,
          ),
          const Radius.circular(3),
        ),
        Paint()..color = PlatePalette.dumbbellLight,
      );
    final painter = TextPainter(
      text: TextSpan(
        text: number,
        style: ZText.label.copyWith(
          fontSize: 19,
          color: PlatePalette.zenith.first.$2,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: 200);
    painter
      ..paint(
        canvas,
        Offset(x(wide / 2), 95) - painter.size.center(Offset.zero),
      )
      ..dispose();
  }

  @override
  bool shouldRepaint(_Dumbbell old) =>
      old.number != number || old.kg != kg || old.colors != colors;
}
