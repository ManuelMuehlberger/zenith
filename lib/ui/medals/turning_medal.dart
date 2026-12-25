import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/physics.dart';
import 'package:material_ui/material_ui.dart';

import '../../theme/zenith_tokens.dart';
import 'medal.dart';
import 'medal_look.dart';
import 'medal_shader.dart';

/// Radians for each point dragged.
const _perPoint = .012;
const _lowestTip = -.6;
const _highestTip = 1.3;

/// A shorter way is a tap.
const _tapWay = 6.0;

/// Smaller than the still picture, so that it has room to turn.
const _zoom = .96;

/// A reached medal, live. It enters in its own way, is turned by dragging and
/// runs on after that. A tap plays the entrance again. [before] is the new
/// best that was there before this one.
// policy: allow-public-api redesign contract
class TurningMedal extends StatefulWidget {
  const TurningMedal(
    this.look, {
    required this.size,
    required this.label,
    this.before,
    this.entrance = true,
    super.key,
  });
  final MedalLook look;
  final double size;
  final String label;
  final MedalLook? before;

  /// False shows it at rest, where its entrance has already played.
  final bool entrance;

  @override
  State<TurningMedal> createState() => TurningMedalState();
}

/// Public for tests, which watch [pose].
@visibleForTesting
class TurningMedalState extends State<TurningMedal>
    with SingleTickerProviderStateMixin {
  /// Drives each movement in turn. It stops when the medal is at rest.
  late final _clock = AnimationController.unbounded(vsync: this)
    ..addListener(_step);
  late final _pose = ValueNotifier(widget.look.rest);
  final _shown = ValueNotifier<MedalDrawing?>(null);
  MedalDrawing? _now;
  MedalDrawing? _before;
  var _failed = false;

  /// Turns the clock into a pose.
  MedalPose Function(double)? _move;

  /// Counts up with everything that ends the movement before it.
  var _run = 0;
  int? _pointer;
  var _way = 0.0;
  var _last = 0.0;

  MedalPose get pose => _pose.value;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void didUpdateWidget(TurningMedal oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.look != widget.look || oldWidget.before != widget.before) {
      unawaited(_load());
    }
  }

  Future<void> _load() async {
    final run = ++_run;
    _clock.stop();
    try {
      final now = await MedalDrawing.load(widget.look);
      final before = widget.before == null
          ? null
          : await MedalDrawing.load(widget.before!);
      if (!mounted || run != _run) {
        now.dispose();
        before?.dispose();
        return;
      }
      _drop();
      _now = now;
      _before = before;
      await _enter(still: !widget.entrance);
    } catch (_) {
      // The still picture logs why and draws the flat disc.
      if (mounted) setState(() => _failed = true);
    }
  }

  void _drop() {
    _now?.dispose();
    _before?.dispose();
  }

  @override
  void dispose() {
    _run++;
    _clock.dispose();
    _pose.dispose();
    _shown.dispose();
    _drop();
    super.dispose();
  }

  void _step() {
    final move = _move;
    if (move != null) _pose.value = move(_clock.value);
  }

  /// Moves from the present pose to [to]. False when something else took over.
  Future<bool> _go(MedalPose to, int millis, [Curve? curve]) async {
    final run = _run;
    final from = _pose.value;
    final ease = curve ?? Curves.easeOutCubic;
    _move = (t) => from.towards(to, ease.transform(t.clamp(0, 1)));
    _clock.value = 0;
    await _clock
        .animateTo(1, duration: Duration(milliseconds: millis))
        .orCancel
        .catchError((_) {}, test: (error) => error is TickerCanceled);
    return mounted && run == _run;
  }

  Future<void> _enter({bool still = false}) async {
    final run = ++_run;
    final now = _now;
    if (now == null) return;
    final rest = widget.look.rest;
    _clock.stop();
    _move = null;
    _shown.value = now;
    _pose.value = rest;
    if (still || ZMotion.calm(context)) return;
    const soft = Curves.easeInOutCubic;
    switch (widget.look.shape) {
      case MedalShape.cut:
        _pose.value = const MedalPose(tip: .7, turn: -1.9, shut: 1);
        await _go(rest, 1600);
      case MedalShape.twist:
        _pose.value = MedalPose(tip: .75, turn: rest.turn, wave: 0, phase: -9);
        await _go(rest, 1700, soft);
      case MedalShape.bloom:
        _pose.value = const MedalPose(tip: .8, turn: 0, shut: .6);
        await _go(rest, 1400, soft);
      case MedalShape.horizon:
        _pose.value = MedalPose(tip: rest.tip, turn: rest.turn, sunY: -.55);
        await _go(rest, 1700, soft);
      case MedalShape.ripples:
        await _ripple(run, now);
    }
  }

  /// The number falls onto the medal and the ripples run.
  Future<void> _ripple(int run, MedalDrawing now) async {
    final rest = widget.look.rest;
    final lobes = (widget.before ?? widget.look).lobes;
    final held = rest.turned(tip: .75);
    _shown.value = _before ?? now;
    _pose.value = held;
    if (!await _go(held, 500)) return;
    _shown.value = now;
    MedalPose over({double fly = 0, double wave = 1}) => MedalPose(
      tip: held.tip,
      turn: held.turn,
      lobes: lobes,
      fly: fly,
      wave: wave,
    );
    _pose.value = over(fly: .55);
    if (!await _go(over(), 300, Curves.easeInQuad)) return;
    _pose.value = over(wave: 2.6);
    final end = MedalPose(
      tip: rest.tip,
      turn: rest.turn,
      lobes: widget.look.lobes,
      phase: 6 * math.pi,
    );
    if (await _go(end, 1500) && run == _run) _pose.value = rest;
  }

  void _hold(PointerDownEvent event) {
    if (_pointer != null || _now == null) return;
    _pointer = event.pointer;
    _run++;
    _clock.stop();
    _move = null;
    _shown.value = _now;
    _pose.value = MedalPose(tip: pose.tip, turn: pose.turn);
    _way = 0;
    _last = 0;
  }

  void _drag(PointerMoveEvent event) {
    if (event.pointer != _pointer) return;
    final delta = event.delta;
    _way += delta.dx.abs() + delta.dy.abs();
    // The front goes with the finger: it goes left as the turn grows and up as
    // the tip grows.
    _last = -delta.dx * _perPoint;
    _pose.value = pose.turned(
      turn: pose.turn + _last,
      tip: (pose.tip - delta.dy * _perPoint).clamp(_lowestTip, _highestTip),
    );
  }

  void _let(PointerEvent event) {
    if (event.pointer != _pointer) return;
    _pointer = null;
    if (_way < _tapWay && event is PointerUpEvent) {
      _tap();
    } else if (!ZMotion.calm(context)) {
      unawaited(_runOn());
    }
  }

  void _tap() {
    if (_now == null) return;
    if (!ZMotion.calm(context)) {
      unawaited(_enter());
      return;
    }
    _run++;
    _pose.value = pose.turned(turn: pose.turn + math.pi);
  }

  /// It keeps 95% of its speed from one frame of 60 to the next, then settles
  /// back to its rest.
  Future<void> _runOn() async {
    final run = _run;
    final from = pose;
    final speed = _last.clamp(-.4, .4) * 60;
    if (speed.abs() > .24) {
      _move = (turn) => from.turned(turn: turn);
      _clock.value = from.turn;
      await _clock
          .animateWith(
            FrictionSimulation(
              math.pow(.95, 60).toDouble(),
              from.turn,
              speed,
              tolerance: const Tolerance(velocity: .24),
            ),
          )
          .orCancel
          .catchError((_) {}, test: (error) => error is TickerCanceled);
    }
    if (!mounted || run != _run) return;
    final rest = widget.look.rest;
    final turns = ((pose.turn - rest.turn) / (2 * math.pi)).round();
    await _go(rest.turned(turn: rest.turn + turns * 2 * math.pi), 900);
  }

  @override
  Widget build(BuildContext context) {
    if (_failed) {
      return Semantics(
        label: widget.label,
        excludeSemantics: true,
        child: FlatMedal(widget.look, size: widget.size),
      );
    }
    return Semantics(
      container: true,
      button: true,
      label: '${widget.label}, turn it',
      onTap: _tap,
      child: RawGestureDetector(
        // Takes the finger at once, so that no sheet or list moves with it.
        gestures: {
          EagerGestureRecognizer:
              GestureRecognizerFactoryWithHandlers<EagerGestureRecognizer>(
                EagerGestureRecognizer.new,
                (_) {},
              ),
        },
        excludeFromSemantics: true,
        child: Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: _hold,
          onPointerMove: _drag,
          onPointerUp: _let,
          onPointerCancel: _let,
          child: RepaintBoundary(
            child: CustomPaint(
              size: Size.square(widget.size),
              painter: _LivePainter(
                _shown,
                _pose,
                MediaQuery.devicePixelRatioOf(context),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _LivePainter extends CustomPainter {
  _LivePainter(this.drawing, this.pose, this.pixelRatio)
    : super(repaint: Listenable.merge([drawing, pose]));
  final ValueListenable<MedalDrawing?> drawing;
  final ValueListenable<MedalPose> pose;
  final double pixelRatio;

  @override
  void paint(Canvas canvas, Size size) => drawing.value?.paint(
    canvas,
    pose.value,
    side: size.width,
    pixelRatio: pixelRatio,
    zoom: _zoom,
  );

  @override
  bool shouldRepaint(_LivePainter old) => pixelRatio != old.pixelRatio;
}
