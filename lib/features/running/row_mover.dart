import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/session.dart';
import '../../theme/zenith_tokens.dart';
import 'move_order.dart';
import 'running_controller.dart';
import 'window_motion.dart';

/// Moves an exercise to another place: all of them fold into a list, the row
/// follows the finger and the store takes the new order.
class RowMover {
  RowMover({
    required TickerProvider vsync,
    required this.controller,
    required this.motion,
    required this.onChanged,
  }) {
    _scroller = vsync.createTicker(_autoScroll);
    controller.session.addListener(_follow);
  }
  final RunningController controller;
  final WindowMotion motion;

  /// A row was picked up, let go or laid down.
  final VoidCallback onChanged;

  /// Changes when the moved row does.
  final moved = ValueNotifier(0);

  /// Null while no row is moved.
  MoveOrder? move;

  /// The height of the window.
  var height = 0.0;

  late final Ticker _scroller;

  /// The moved exercise, and the order when it was picked up.
  String? _moving;
  var _before = <String>[];
  Timer? _drop;
  var _way = 0.0;
  var _calm = false;
  var _disposed = false;

  List<SessionExercise> get _exercises => controller.workout!.exercises;
  List<String> get _ids => [for (final e in _exercises) e.id];

  /// The first place an unfinished exercise can go to.
  int get _lowest => _exercises.indexWhere((e) => !e.isDone);

  /// Picks up the row of [exerciseId], which stands at [rowTop]. With [calm]
  /// nothing is animated.
  void lift(
    String exerciseId, {
    required double rowTop,
    required double rowSlot,
    required bool calm,
  }) {
    if (move != null) return;
    unawaited(HapticFeedback.mediumImpact());
    _moving = exerciseId;
    _before = _ids;
    move = MoveOrder(
      from: _exercises.indexWhere((e) => e.id == exerciseId),
      rowTop: rowTop,
      rowSlot: rowSlot,
      count: _exercises.length,
      lowest: _lowest,
    );
    _calm = calm;
    _way = 0;
    onChanged();
    _fold(1);
  }

  /// The finger moved by [delta].
  void haul(double delta) {
    final move = this.move;
    if (move == null || !move.held) return;
    _way = delta;
    _moved(move.drag(delta));
    if (!_scroller.isActive) unawaited(_scroller.start());
  }

  void _autoScroll(Duration elapsed) {
    final move = this.move;
    if (move == null || !move.held) return;
    final before = move.topOf(_exercises.length);
    final placed = move.scroll(height, _way);
    // It runs only while the list scrolls.
    if (move.topOf(_exercises.length) == before) return _scroller.stop();
    _moved(placed);
  }

  void _moved(bool placed) {
    if (placed) unawaited(HapticFeedback.lightImpact());
    moved.value++;
  }

  void letGo() {
    final move = this.move;
    if (move == null || !move.held) return;
    _scroller.stop();
    move.letGo();
    onChanged();
    moved.value++;
    final wait = _calm ? Duration.zero : ZMotion.page;
    _drop = Timer(wait, () => unawaited(_settle(move)));
  }

  /// The row lies in its place: the store takes the order and the card opens.
  Future<void> _settle(MoveOrder move) async {
    if (move.to != move.from) {
      await controller.move(_moving!, _place(move.from, move.to));
      if (_disposed) return;
      // A move that failed leaves the order as it was.
      move.stored(_ids.indexOf(_moving!));
    }
    _fold(0);
  }

  /// The store can put the rows in another order than they were dropped in,
  /// with finished ones first. The moved row is then found by its id.
  void _follow() {
    final move = this.move;
    if (move == null || move.held || controller.workout == null) return;
    if (!listEquals(_ids, _before)) move.stored(_ids.indexOf(_moving!));
  }

  void _fold(double to) {
    void done() {
      if (to != 0 || _disposed) return;
      move = null;
      onChanged();
    }

    if (_calm) {
      motion.fold.value = to;
      done();
      return;
    }
    unawaited(
      motion.fold.animateTo(to, curve: Curves.easeOutCubic).then((_) => done()),
    );
  }

  /// The place the store counts, with all finished exercises above, for the
  /// row at [from] that was let go at [to].
  int _place(int from, int to) {
    final order = [..._exercises];
    order.insert(to, order.removeAt(from));
    final done = order.where((e) => e.isDone).length;
    return done + order.take(to).where((e) => !e.isDone).length;
  }

  /// Arrow keys and screen reader actions move it one place.
  void step(String exerciseId, int step) {
    final open = [
      for (final e in _exercises)
        if (!e.isDone) e.id,
    ];
    final to = open.indexOf(exerciseId) + step;
    if (move != null || to < 0 || to >= open.length) return;
    unawaited(HapticFeedback.lightImpact());
    final done = _exercises.length - open.length;
    unawaited(controller.move(exerciseId, done + to));
  }

  void dispose() {
    _disposed = true;
    controller.session.removeListener(_follow);
    _drop?.cancel();
    _scroller.dispose();
    moved.dispose();
  }
}
