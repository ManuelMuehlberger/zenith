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

/// The measures of the stack, in a drawing 350 wide.
const _width = 350.0;
const _tallest = 300.0;
const _shortest = 190.0;

/// What stands below the stack: the small weights and the hint.
const _below = 14 + ZSize.touch + 14 + 24;
const _top = 24.0;
const _pitch = 21.0;
const _gap = 16.0;

/// How many plates at most stay above the pinned one when the stack has to
/// scroll, and how many below.
const _mostAbove = 8;
const _keptBelow = 4;

/// The weight stack of a machine or cable: a pin to drag or a plate to tap, and
/// small weights on top.
class StackPicker extends StatefulWidget {
  const StackPicker({
    required this.equipment,
    required this.kg,
    required this.unit,
    required this.onChanged,
    this.room = double.infinity,
    super.key,
  });
  final Equipment equipment;
  final double kg;
  final WeightUnit unit;
  final ValueChanged<double> onChanged;

  /// The height there is for the picker. Below the shortest stack it scrolls.
  final double room;

  @override
  State<StackPicker> createState() => _StackPickerState();
}

class _StackPickerState extends State<StackPicker> {
  /// The small weight that was chosen last.
  var _extra = 0.0;

  /// How far the pin was dragged since it last moved.
  var _dragged = 0.0;

  late final ScrollController _scroll = ScrollController(
    initialScrollOffset: _offsetFor(_pinned),
  );

  double get _shown => shownWeight(widget.kg, widget.unit);
  double get _step => weightGrid(widget.equipment, widget.unit).step;
  List<double> get _extras =>
      widget.unit == WeightUnit.kg ? const [0, 1.25, 2.5] : const [0, 2.5, 5];

  bool _whole(double weight) =>
      (weight / _step - (weight / _step).round()).abs() < 1e-6;

  /// The small weight on top of the pinned plates, or null for a weight that
  /// the stack does not make.
  double? get _added {
    for (final extra in [_extra, ..._extras]) {
      if (extra <= _shown && _whole(_shown - extra)) return extra;
    }
    return null;
  }

  /// The weight of the plates above the pin.
  double get _base {
    final added = _added;
    return added == null ? (_shown / _step).floor() * _step : _shown - added;
  }

  /// The place of the pinned plate, -1 for none.
  int get _pinned => (_base / _step).round() - 1;

  /// The place above what is shown: the next one down from it is lighter. A
  /// weight that the stack does not make lies between two plates.
  int get _under => _added == null ? _pinned + 1 : _pinned;

  /// The weight with the pin at [place], -1 for above the first plate.
  double _at(int place) =>
      (place.clamp(-1, _count - 1) + 1) * _step + (_added ?? 0);

  int get _count =>
      max((widget.unit == WeightUnit.kg ? 200 : 450) ~/ _step, _pinned + 4);

  double get _height => (widget.room - _below).clamp(_shortest, _tallest);

  int get _above => min(_mostAbove, (_height - _top) ~/ _pitch - _keptBelow);

  double _offsetFor(int place) => max(0, place - _above) * _pitch;

  @override
  void didUpdateWidget(StackPicker old) {
    super.didUpdateWidget(old);
    if (old.kg != widget.kg || old.unit != widget.unit) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _reveal());
    }
  }

  /// Scrolls when the pinned plate has left the window.
  void _reveal() {
    if (!mounted || !_scroll.hasClients) return;
    final position = _scroll.position;
    final top = _pinned * _pitch;
    final end = position.pixels + position.viewportDimension;
    if (top >= position.pixels && top + _pitch + _gap <= end) return;
    _scroll.jumpTo(min(_offsetFor(_pinned), position.maxScrollExtent));
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _send(double shown) {
    final next = shown.clamp(0.0, heaviestShown);
    if (next == _shown) return;
    unawaited(HapticFeedback.lightImpact());
    widget.onChanged(next / weightIn(1, widget.unit));
  }

  void _pin(int place) => _send(_at(place));

  void _drag(DragUpdateDetails details) {
    _dragged += details.primaryDelta!;
    final places = _dragged ~/ _pitch;
    if (places == 0) return;
    _dragged -= places * _pitch;
    _pin((places < 0 ? _under : _pinned) + places);
  }

  @override
  Widget build(BuildContext context) {
    final z = context.z;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: FittedBox(fit: BoxFit.scaleDown, child: _stack(context)),
        ),
        const SizedBox(height: 14),
        Row(
          spacing: 8,
          children: [
            for (final extra in _extras) Expanded(child: _extraButton(extra)),
          ],
        ),
        const SizedBox(height: 14),
        Text(
          'Move the pin, or tap a plate',
          textAlign: TextAlign.center,
          style: ZText.small.copyWith(color: z.inkSoft),
        ),
      ],
    );
  }

  Widget _extraButton(double extra) {
    final z = context.z;
    final on = _added == extra;
    final label = extra == 0 ? 'Exact' : '+ ${numberText(extra)}';
    return ZTap(
      label: label,
      selected: on,
      corner: 22,
      onTap: () {
        final base = _base;
        setState(() => _extra = extra);
        _send(base + extra);
      },
      child: Container(
        height: ZSize.touch,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        alignment: Alignment.center,
        decoration: ShapeDecoration(
          color: on ? z.selected : z.page,
          shape: const StadiumBorder(),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            label,
            style: ZText.smallStrong.copyWith(color: on ? z.onSelected : z.ink),
          ),
        ),
      ),
    );
  }

  Widget _stack(BuildContext context) {
    final z = context.z;
    final pinned = _pinned;
    String weight(double shown) => '${numberText(shown)} ${widget.unit.name}';
    final more = _at(pinned + 1);
    final less = _at(_under - 1);
    return Semantics(
      container: true,
      label: 'Weight stack',
      value: weight(_shown),
      increasedValue: weight(min(more, heaviestShown)),
      decreasedValue: weight(less),
      onIncrease: () => _pin(pinned + 1),
      onDecrease: () => _pin(_under - 1),
      excludeSemantics: true,
      child: SizedBox(
        width: _width,
        height: _height,
        child: Stack(
          children: [
            Positioned.fill(
              child: CustomPaint(
                painter: _Frame(colors: z, parked: pinned < 0),
              ),
            ),
            Positioned.fill(top: _top, child: _plates(context, pinned)),
            // Wide enough for a finger on the handle of the pin.
            Positioned(
              right: 0,
              top: 0,
              bottom: 0,
              width: 84,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onVerticalDragStart: (_) => _dragged = 0,
                onVerticalDragUpdate: _drag,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _plates(BuildContext context, int pinned) {
    final z = context.z;
    final scaler = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.2);
    double extent(int place) => place == pinned ? _pitch + _gap : _pitch;
    return ListView.builder(
      controller: _scroll,
      padding: const EdgeInsets.only(top: 6),
      itemCount: _count,
      itemExtentBuilder: (place, _) => extent(place),
      itemBuilder: (context, place) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _pin(place),
        child: CustomPaint(
          painter: _Plate(
            text: numberText((place + 1) * _step),
            lifted: place <= pinned,
            pinned: place == pinned,
            colors: z,
            scaler: scaler,
          ),
        ),
      ),
    );
  }
}

/// The guide rails and the head of the stack. With [parked] the pin is in the
/// head, above the first plate.
class _Frame extends CustomPainter {
  const _Frame({required this.colors, required this.parked});
  final ZColors colors;
  final bool parked;

  @override
  void paint(Canvas canvas, Size size) {
    for (final x in [72.0, 271.0]) {
      final rail = Rect.fromLTWH(x, 0, 7, size.height);
      canvas.drawRRect(
        RRect.fromRectAndRadius(rail, const Radius.circular(3)),
        Paint()
          ..shader = const LinearGradient(
            colors: PlatePalette.metal,
            stops: PlatePalette.metalStops,
          ).createShader(rail),
      );
    }
    final paint = Paint()..color = colors.ink;
    if (parked) {
      canvas
        ..save()
        ..translate(0, 26 - 9.5);
      _paintPin(canvas, colors);
      canvas.restore();
    }
    canvas
      ..drawRect(const Rect.fromLTWH(172.5, 0, 5, _top + 10), paint)
      ..drawRRect(
        RRect.fromLTRBR(158, 20, 192, 32, const Radius.circular(4)),
        paint,
      );
  }

  @override
  bool shouldRepaint(_Frame old) =>
      old.colors != colors || old.parked != parked;
}

/// The pin in its plate, the hole at x 175 and y 9.5.
void _paintPin(Canvas canvas, ZColors colors) {
  final ink = Paint()..color = colors.ink;
  final arrows = Paint()
    ..color = colors.card
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;
  canvas
    ..drawRRect(
      RRect.fromLTRBR(171, 6.5, 295, 12.5, const Radius.circular(3)),
      ink,
    )
    ..drawCircle(const Offset(306, 9.5), 15, ink)
    ..drawPath(
      Path()
        ..moveTo(306, 3.5)
        ..relativeLineTo(0, 12)
        ..moveTo(302.5, 6.5)
        ..relativeLineTo(3.5, -3.5)
        ..relativeLineTo(3.5, 3.5)
        ..moveTo(302.5, 12.5)
        ..relativeLineTo(3.5, 3.5)
        ..relativeLineTo(3.5, -3.5),
      arrows,
    );
}

/// One plate of the stack, with the pin when it is in it.
class _Plate extends CustomPainter {
  const _Plate({
    required this.text,
    required this.lifted,
    required this.pinned,
    required this.colors,
    required this.scaler,
  });
  final String text;
  final bool lifted;
  final bool pinned;
  final ZColors colors;
  final TextScaler scaler;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRRect(
      RRect.fromLTRBR(86, 0, 264, _pitch - 2, const Radius.circular(4)),
      Paint()..color = lifted ? colors.accent : PlatePalette.stackIdle,
    );
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: ZText.tiny.copyWith(
          fontVariations: ZText.label.fontVariations,
          color: lifted ? colors.onAccent : colors.inkSoft,
        ),
      ),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
    )..layout();
    painter
      ..paint(canvas, Offset(104, (_pitch - 2 - painter.height) / 2))
      ..dispose();
    if (pinned) {
      _paintPin(canvas, colors);
    } else {
      canvas.drawCircle(
        const Offset(175, 9.5),
        3.2,
        Paint()..color = PlatePalette.stackHole,
      );
    }
  }

  @override
  bool shouldRepaint(_Plate old) =>
      old.text != text ||
      old.lifted != lifted ||
      old.pinned != pinned ||
      old.colors != colors ||
      old.scaler != scaler;
}
