import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:zenith/domain/live_card.dart';
import 'package:zenith/services/live_activity_service.dart';

typedef _Json = Map<String, Object?>;

/// A phone with a live card, which follows the same rules as LiveState in
/// Kotlin and in Swift. `test/fixtures/live_taps.json` holds all three to them.
class FakePhone implements LiveActivity {
  /// What the phone keeps in its file.
  _Json? card;
  List<_Json> queue = [];

  /// For so many milliseconds after a tap no other one counts, except after
  /// "+30 s": a double tap must not reach the button that took the place.
  static const quiet = 500;
  var _quietUntil = 0;

  final covers = <String, Uint8List>{};

  /// Everything that was shown, null for a removed card.
  final shown = <_Json?>[];
  final asked = <bool>[];
  var vibrations = 0;

  /// Thrown by the next calls.
  Object? failure;

  void Function()? onTapped;
  void Function(String target)? onOpened;

  void _fail() {
    if (failure case final failure?) throw failure;
  }

  @override
  void listen({
    required void Function() onTapped,
    required void Function(String target) onOpened,
  }) {
    this.onTapped = onTapped;
    this.onOpened = onOpened;
  }

  @override
  Future<void> show(String? json) async {
    _fail();
    final next = json == null ? null : jsonDecode(json) as _Json;
    shown.add(next);
    card = next;
    if (next == null) covers.clear();
    queue = [
      if (next != null)
        for (final tap in queue)
          if (tap['workout'] == next['workout'] &&
              (tap['n']! as int) > (next['applied']! as int))
            tap,
    ];
  }

  @override
  Future<void> keepCover(String key, Uint8List png) async {
    _fail();
    covers[key] = png;
  }

  @override
  Future<List<String>> taps() async {
    _fail();
    return [for (final tap in queue) jsonEncode(tap)];
  }

  @override
  Future<void> askPermission({required bool resting}) async {
    asked.add(resting);
    _fail();
  }

  @override
  Future<void> vibrate() async => vibrations++;

  /// The steps, the rest and the clock with all taps on top of the card.
  ({List<_Json> steps, List<Object?>? rest, List<Object?>? clock}) get state {
    final card = this.card!;
    var steps = (card['steps']! as List).cast<_Json>();
    var rest = card['rest'] as List<Object?>?;
    var clock = card['clock'] as List<Object?>?;
    for (final tap in queue) {
      final at = steps.indexWhere((step) => step['set'] == tap['set']);
      if (at < 0) continue;
      rest = tap['rest'] as List<Object?>?;
      clock = tap['clock'] as List<Object?>?;
      if (tap['do'] == 'log' || tap['do'] == 'done') {
        steps = [...steps]..removeAt(at);
        final elapsed = steps.first['elapsed']! as int;
        clock = steps.first['kind'] == 'cardio' && elapsed > 0
            ? [elapsed, null]
            : null;
      }
    }
    return (steps: steps, rest: rest, clock: clock);
  }

  _Json get step => state.steps.first;

  String modeAt(DateTime time) {
    final (:steps, :rest, :clock) = state;
    final now = time.millisecondsSinceEpoch;
    final kind = steps.first['kind'];
    if (kind == 'done' || kind == 'empty') return 'work';
    if (clock?[1] != null) return 'run';
    if (rest != null) return now < (rest[1]! as int) ? 'rest' : 'over';
    return clock != null && (clock[0]! as int) > 0 ? 'pause' : 'work';
  }

  _Json faceAt(DateTime time) =>
      (step['faces']! as _Json)[modeAt(time)]! as _Json;

  /// A tap on a button that shows [set], by default the step that is up. Gives
  /// back whether it counted.
  bool tap(LiveAction action, DateTime time, {String? set, bool tell = true}) {
    final (:steps, :rest, :clock) = state;
    final step = steps.first;
    final now = time.millisecondsSinceEpoch;
    if ((set ?? step['set']) != step['set'] || step['set'] == '') return false;
    if (now >= _quietUntil - quiet && now < _quietUntil) return false;
    final collected = clock?[0] as int? ?? 0;
    final since = clock?[1] as int?;
    final elapsed = collected + (since == null ? 0 : now - since);
    final pause = step['rest']! as int;
    List<Object?>? nextRest;
    List<Object?>? nextClock = clock;
    var seconds = step['seconds'];
    switch (action) {
      case LiveAction.log:
        nextRest = pause > 0 ? [now, now + pause * 1000] : null;
        nextClock = null;
      case LiveAction.done:
        seconds = elapsed < 1000 ? 1 : elapsed ~/ 1000;
        nextClock = null;
      case LiveAction.extend:
        if (rest == null) return false;
        final end = rest[1]! as int;
        nextRest = [rest[0], (end > now ? end : now) + 30000];
      case LiveAction.skip:
        break;
      case LiveAction.start:
        nextClock = [collected, now];
      case LiveAction.pause:
        nextClock = [elapsed, null];
      case LiveAction.finish || LiveAction.add:
        return false;
    }
    final applied = card!['applied']! as int;
    final last = queue.lastOrNull?['n'] as int? ?? 0;
    queue.add({
      'n': (last > applied ? last : applied) + 1,
      'workout': card!['workout'],
      'do': action.name,
      'exercise': step['exercise'],
      'set': step['set'],
      'reps': step['reps'],
      'kg': step['kg'],
      'seconds': seconds,
      'level': step['level'],
      'at': now,
      'rest': nextRest,
      'clock': nextClock,
    });
    _quietUntil = action == LiveAction.extend ? 0 : now + quiet;
    if (tell) onTapped?.call();
    return true;
  }
}
