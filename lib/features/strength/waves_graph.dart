import 'package:material_ui/material_ui.dart';

import '../../theme/zenith_tokens.dart';
import 'wave_painter.dart';
import 'wave_scene.dart';

/// The picture of the card. A change glides from the state before, dragging
/// sideways goes back in time, a tap picks a wave.
class WavesGraph extends StatefulWidget {
  const WavesGraph({
    required this.model,
    required this.height,
    required this.now,
    required this.onNow,
    required this.dates,
    required this.ends,
    required this.label,
    required this.value,
    required this.onTapAt,
    super.key,
  });
  final WaveModel model;
  final double height;

  /// How far along the time it is shown, 1 is today.
  final double now;

  /// Null where there is no time to go back in.
  final ValueChanged<double>? onNow;
  final List<WaveDate> dates;
  final WaveEnds? ends;

  /// What a screen reader says, and the day it is at.
  final String label;
  final String Function(double now) value;

  /// A tap, in the units of the card.
  final ValueChanged<Offset> onTapAt;

  /// How far one step of a screen reader goes.
  static const _step = 1 / 12;

  @override
  State<WavesGraph> createState() => _WavesGraphState();
}

class _WavesGraphState extends State<WavesGraph> with TickerProviderStateMixin {
  late final _change = AnimationController(
    vsync: this,
    duration: ZMotion.waveMorph,
    value: 1,
  );
  late final _back = AnimationController(
    vsync: this,
    duration: ZMotion.waveReturn,
  )..addListener(_returning);
  late WaveScene _from = widget.model.scene;
  late WaveScene _to = widget.model.scene;
  var _released = 1.0;

  static double _soft(double t) => t * t * (3 - 2 * t);

  WaveScene get _scene => _change.isCompleted
      ? _to
      : WaveScene.lerp(_from, _to, _soft(_change.value));

  @override
  void didUpdateWidget(WavesGraph old) {
    super.didUpdateWidget(old);
    if (identical(old.model, widget.model)) return;
    _from = _scene;
    _to = widget.model.scene;
    if (ZMotion.calm(context)) {
      _change.value = 1;
    } else {
      _change.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _change.dispose();
    _back.dispose();
    super.dispose();
  }

  void _returning() {
    final t = 1 - (1 - _back.value) * (1 - _back.value) * (1 - _back.value);
    widget.onNow?.call(_released + (1 - _released) * t);
  }

  void _drag(double x, double width) {
    _back.stop();
    final unit = x / width * WaveLayout.width;
    final share = widget.model.picked != null
        ? (unit - 20) / 318
        : unit / WaveLayout.width;
    widget.onNow!(share.clamp(0.0, 1.0));
  }

  /// Letting go returns to today.
  void _release() {
    if (ZMotion.calm(context)) return widget.onNow!(1);
    _released = widget.now;
    _back.forward(from: 0);
  }

  Widget _semantics(Widget child) {
    final drags = widget.onNow != null;
    double step(double by) => (widget.now + by).clamp(0.0, 1.0);
    return Semantics(
      container: true,
      image: true,
      label: widget.label,
      value: drags ? widget.value(widget.now) : null,
      increasedValue: drags ? widget.value(step(WavesGraph._step)) : null,
      decreasedValue: drags ? widget.value(step(-WavesGraph._step)) : null,
      onIncrease: drags ? () => widget.onNow!(step(WavesGraph._step)) : null,
      onDecrease: drags ? () => widget.onNow!(step(-WavesGraph._step)) : null,
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final width = constraints.maxWidth;
      final drags = widget.onNow != null;
      return _semantics(
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true,
          onTapUp: (details) => widget.onTapAt(
            Offset(
              details.localPosition.dx / width * WaveLayout.width,
              details.localPosition.dy + WaveLayout.graphTop,
            ),
          ),
          onHorizontalDragStart: drags
              ? (details) => _drag(details.localPosition.dx, width)
              : null,
          onHorizontalDragUpdate: drags
              ? (details) => _drag(details.localPosition.dx, width)
              : null,
          onHorizontalDragEnd: drags ? (_) => _release() : null,
          onHorizontalDragCancel: drags ? _release : null,
          child: AnimatedBuilder(
            animation: _change,
            builder: (context, _) => CustomPaint(
              size: Size(width, widget.height),
              painter: WavePainter(
                scene: _scene,
                tones: widget.model.tones,
                now: widget.now,
                details: (_change.value * 3 - 2).clamp(0.0, 1.0),
                dates: widget.dates,
                ends: widget.ends,
                solo: widget.model.picked != null,
                scaler: MediaQuery.textScalerOf(context),
              ),
            ),
          ),
        ),
      );
    },
  );
}
