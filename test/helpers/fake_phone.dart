import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:zenith/domain/live_card.dart';
import 'package:zenith/domain/still_on.dart';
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
  var sounds = 0;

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

  @override
  Future<void> playRestEnd() async => sounds++;

  /// The steps with all taps on top of the card, the rest and the clock that
  /// count for the first one, and when the phone asks whether the workout still
  /// goes on: `[time, last set or null]`.
  ({
    List<_Json> steps,
    List<Object?>? rest,
    List<Object?>? clock,
    List<int?>? remind,
  })
  get state {
    final card = this.card!;
    final steps = [...(card['steps']! as List).cast<_Json>()];
    var rest = card['rest'] as List<Object?>?;
    final clocks = {
      for (final step in steps) step['set']: step['clock'] as List<Object?>?,
    };
    final remind = card['remind'] as _Json?;
    var last = remind?['last'] as int?;
    for (final tap in queue) {
      final set = tap['set'];
      final at = steps.indexWhere((step) => step['set'] == set);
      if (at < 0) continue;
      final time = tap['at']! as int;
      // Else the app went on since, and its rest counts.
      if (at == 0 || rest == null || (rest[0]! as int) <= time) {
        rest = tap['rest'] as List<Object?>?;
      }
      switch (tap['do']) {
        case 'log' || 'done':
          steps.removeAt(at);
          if (last == null || time > last) last = time;
        case 'pause':
          clocks[set] = tap['clock'] as List<Object?>?;
        case 'start':
          final since = clocks[set]?[1];
          if (since != null) continue;
          clocks.updateAll((_, clock) => _pausedAt(clock, time));
          clocks[set] = tap['clock'] as List<Object?>?;
      }
    }
    final kind = steps.first['kind'];
    final clock = kind == 'cardio' ? clocks[steps.first['set']] : null;
    final canRest = kind != 'done' && kind != 'empty' && clock?[1] == null;
    return (
      steps: steps,
      rest: canRest ? rest : null,
      clock: clock,
      remind: remind == null ? null : _remind(remind, steps, clocks, last),
    );
  }

  List<int?> _remind(
    _Json remind,
    List<_Json> steps,
    Map<Object?, List<Object?>?> clocks,
    int? last,
  ) {
    DateTime? time(Object? millis) => millis == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(millis as int);
    final running = [
      for (final step in steps) ?clocks[step['set']]?[1] as int?,
    ];
    final since = quietSince(
      startedAt: time(card!['startedAt'])!,
      lastLoggedAt: time(last),
      clockSince: running.isEmpty ? null : time(running.reduce(max)),
      keptAt: time(remind['kept']),
    );
    return [since.millisecondsSinceEpoch + (remind['quiet']! as int), last];
  }

  static List<Object?>? _pausedAt(List<Object?>? clock, int time) {
    final since = clock?[1] as int?;
    if (since == null) return clock;
    return [(clock![0]! as int) + (time > since ? time - since : 0), null];
  }

  _Json get step => state.steps.first;

  String modeAt(DateTime time) {
    final (:steps, :rest, :clock, remind: _) = state;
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
    final (:steps, :rest, :clock, remind: _) = state;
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
