import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/lifted_report.dart';
import '../../domain/profile.dart';
import '../../theme/palettes.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/haptics.dart';
import '../../ui/lifted/lifted_picture.dart';
import 'lifted_painter.dart';
import 'lifted_scene.dart';
import 'lifted_words.dart';

/// All that was lifted: on 7 days and 4 weeks a wall with a block for each
/// exercise, on the longer timeframes how it went as a hill before a sun.
class LiftedCard extends StatefulWidget {
  const LiftedCard({required this.report, required this.unit, super.key});
  final LiftedReport report;
  final WeightUnit unit;

  @override
  State<LiftedCard> createState() => _LiftedCardState();
}

class _LiftedCardState extends State<LiftedCard>
    with SingleTickerProviderStateMixin {
  late final _move = AnimationController(vsync: this, value: 1)
    ..addStatusListener((status) {
      if (status == AnimationStatus.completed) _forgetFrom();
    });

  LiftedView? _from;
  LiftedView? _to;
  LiftedTones? _tones;
  double? _ratio;

  /// Whether the running drag began on the sun, so it stays on the rings.
  var _onSun = false;

  void _forgetFrom() {
    _from?.water?.dispose();
    _from = null;
  }

  @override
  void dispose() {
    _move.dispose();
    _forgetFrom();
    _to?.water?.dispose();
    super.dispose();
  }

  LiftedView _view(LiftedScene scene) {
    if (scene.day) return (scene: scene, water: null);
    final (:picture, :around, :drops) = scene.water(_ratio!, _tones!);
    return (
      scene: scene,
      water: drawLiftedPicture(picture, around: around, drops: drops),
    );
  }

  /// Goes to [scene] from what is there now.
  void _go(LiftedScene scene, {Duration? during}) {
    final view = _view(scene);
    _forgetFrom();
    if (during == null || ZMotion.calm(context)) {
      _to?.water?.dispose();
      _to = view;
      _move.value = 1;
      return;
    }
    _from = _to;
    _to = view;
    _move.duration = during;
    unawaited(_move.forward(from: 0));
  }

  /// Brings the card up to date with its report, width, text and colours.
  LiftedScene _shown(double width) {
    final scaler = MediaQuery.textScalerOf(context);
    final ratio = MediaQuery.devicePixelRatioOf(context);
    final tones = context.art.lifted;
    final now = _to?.scene;
    final sameLook =
        now != null &&
        now.width == width &&
        now.scaler == scaler &&
        now.unit == widget.unit &&
        ratio == _ratio &&
        tones == _tones;
    if (sameLook && now.report == widget.report) return now;
    _ratio = ratio;
    _tones = tones;
    final scene = LiftedScene(
      widget.report,
      width: width,
      scaler: scaler,
      unit: widget.unit,
    );
    _go(
      scene,
      during: sameLook && now.report.frame != widget.report.frame
          ? ZMotion.sunrise
          : null,
    );
    return scene;
  }

  void _pick(LiftedPick? pick) {
    final scene = _to!.scene;
    if (pick == scene.pick) return;
    Haptics.lightImpact();
    setState(
      () => _go(scene.picked(pick), during: scene.day ? null : ZMotion.ripple),
    );
  }

  void _toggle(LiftedPick? pick) =>
      _pick(pick == _to!.scene.pick ? null : pick);

  LiftedPick? _periodAt(Offset at) {
    final hill = _to!.scene.hill!;
    if (hill.report.periods.isEmpty) return null;
    if (_onSun) return PeriodPick(hill.ringAt(at));
    return hill.inSky(at) ? null : PeriodPick(hill.periodAt(at.dx));
  }

  void _tap(Offset at) {
    final scene = _to!.scene;
    if (scene.hill case final hill?) {
      _onSun = hill.onSun(at);
      _toggle(_periodAt(at));
      return;
    }
    for (final (:layer, :place, scaler: _) in legendOf(scene)) {
      if (place.inflate(10).contains(at) && scene.report.layerKg(layer) > 0) {
        _toggle(RowPick(layer));
        return;
      }
    }
    final block = scene.blocks
        .where((one) => one.exercises.isNotEmpty)
        .where((one) => one.rect.inflate(6).contains(at))
        .firstOrNull;
    _toggle(block == null ? null : BlockPick(block.id));
  }

  void _drag(Offset at, {bool starts = false}) {
    final hill = _to!.scene.hill;
    if (hill == null) return;
    if (starts) _onSun = hill.onSun(at);
    _pick(_periodAt(at));
  }

  /// One choice on or back, for a screen reader.
  void _step(int by) {
    final scene = _to!.scene;
    final choices = scene.choices;
    if (choices.isEmpty) return;
    final now = scene.pick == null ? -1 : choices.indexOf(scene.pick!);
    final next = now < 0 && by < 0 ? choices.length - 1 : now + by;
    _pick(next < 0 || next >= choices.length ? null : choices[next]);
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final scene = _shown(box.maxWidth);
      return Semantics(
        container: true,
        label: scene.spoken,
        value: scene.pick == null ? 'All' : scene.title,
        increasedValue: 'Next',
        decreasedValue: 'Previous',
        onIncrease: () => _step(1),
        onDecrease: () => _step(-1),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true,
          dragStartBehavior: DragStartBehavior.down,
          onTapUp: (tap) => _tap(tap.localPosition),
          // Only sideways, the page keeps the vertical drags.
          onHorizontalDragStart: !scene.day
              ? null
              : (drag) => _drag(drag.localPosition, starts: true),
          onHorizontalDragUpdate: !scene.day
              ? null
              : (drag) => _drag(drag.localPosition),
          child: ClipRRect(
            borderRadius: const BorderRadius.all(
              Radius.circular(ZSize.cardCorner),
            ),
            child: RepaintBoundary(
              child: CustomPaint(
                size: Size(scene.width, scene.height),
                painter: LiftedPainter(
                  from: _from,
                  to: _to!,
                  move: _move,
                  sky: context.art.sun,
                  ink: context.z.onPeach,
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}
