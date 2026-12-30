import 'dart:async';
import 'dart:convert';

import 'package:logging/logging.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../domain/lighter.dart';
import '../domain/plan_trace.dart';
import '../domain/session.dart';
import '../domain/stores.dart';

/// How long an ended rest stays visible.
const restOverShown = Duration(seconds: 10);

/// Counts one rest at a time from absolute times. It looks at the clock at
/// least once a second, so it catches up after the device slept.
// policy: allow-public-api the rest timer of the session store.
class RestCountdown {
  RestCountdown({
    required this.now,
    required this.onChanged,
    required this.onEnded,
  });

  final Clock now;

  /// The rest ended or disappeared.
  final void Function() onChanged;

  /// Called once per rest, with how late it was noticed.
  final void Function(Duration late) onEnded;

  RestTimer? _rest;
  Timer? _timer;
  bool _ended = false;

  RestTimer? get rest {
    final rest = _rest;
    if (rest == null || !now().isBefore(rest.endsAt.add(restOverShown))) {
      return null;
    }
    return rest;
  }

  /// A rest of 0 seconds is no rest.
  void start(int seconds) {
    if (seconds <= 0) {
      clear();
      return;
    }
    final startedAt = now();
    _set(
      RestTimer(
        startedAt: startedAt,
        endsAt: startedAt.add(Duration(seconds: seconds)),
      ),
    );
  }

  /// Takes up a stored rest. One that already ended is not announced again.
  void restore(RestTimer rest) => _set(rest);

  /// Moves the end. After the end, the added time counts from now.
  void extend(Duration added) {
    final current = rest;
    if (current == null) return;
    final time = now();
    final from = current.endsAt.isAfter(time) ? current.endsAt : time;
    _set(RestTimer(startedAt: current.startedAt, endsAt: from.add(added)));
  }

  void clear() {
    _timer?.cancel();
    _timer = null;
    _rest = null;
  }

  void _set(RestTimer rest) {
    clear();
    _rest = rest;
    _ended = !now().isBefore(rest.endsAt);
    _schedule();
  }

  void _schedule() {
    final rest = _rest!;
    final target = _ended ? rest.endsAt.add(restOverShown) : rest.endsAt;
    var wait = target.difference(now());
    if (wait > const Duration(seconds: 1)) wait = const Duration(seconds: 1);
    if (wait.isNegative) wait = Duration.zero;
    _timer = Timer(wait, _tick);
  }

  void _tick() {
    final rest = _rest!;
    final time = now();
    var changed = false;
    if (!_ended && !time.isBefore(rest.endsAt)) {
      _ended = true;
      changed = true;
      onEnded(time.difference(rest.endsAt));
    }
    if (!time.isBefore(rest.endsAt.add(restOverShown))) {
      changed = true;
      clear();
    }
    if (changed) onChanged();
    // A listener may have started another rest or removed this one.
    if (identical(_rest, rest)) _schedule();
  }
}

/// What the database does not keep about the running workout.
// policy: allow-public-api what the session store keeps across restarts.
class SessionMemory {
  const SessionMemory({
    required this.workoutId,
    this.currentExerciseId,
    this.lastLoggedAt,
    this.rest,
    this.restSetId,
    this.clocks = const [],
    this.appliedTap = 0,
    this.keptAt,
    this.askedFor,
    this.trace,
    this.drafts = const {},
    this.lighter,
  });

  static const String key = 'running_workout';
  static final Logger _logger = Logger('SessionMemory');

  final String workoutId;
  final String? currentExerciseId;
  final DateTime? lastLoggedAt;

  /// The last rest, also after its end, until something else happens.
  final RestTimer? rest;

  /// The set that [rest] follows.
  final String? restSetId;

  /// The number of the last tap on the live card that was applied. Stored
  /// together with what the tap changed, so that none is applied twice.
  final int appliedTap;

  /// When "Keep going" was last answered to "Still training?".
  final DateTime? keptAt;

  /// The start of the quiet time the app asked about.
  final DateTime? askedFor;

  /// Where the exercises came from, see [PlanTrace].
  final PlanTrace? trace;

  /// What was changed and not logged yet, see `SetDrafts.toJson`.
  final Map<String, dynamic> drafts;

  /// The break before this workout and what was chosen for it.
  final Lighter? lighter;

  /// The cardio clock of each exercise that has one.
  final List<CardioClock> clocks;

  Future<void> write() async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(
      key,
      jsonEncode({
        'workoutId': workoutId,
        'currentExerciseId': currentExerciseId,
        'lastLoggedAt': lastLoggedAt?.millisecondsSinceEpoch,
        'appliedTap': appliedTap,
        'restSetId': restSetId,
        'keptAt': keptAt?.millisecondsSinceEpoch,
        'askedFor': askedFor?.millisecondsSinceEpoch,
        if (trace case final trace?) 'trace': trace.toJson(),
        if (drafts.isNotEmpty) 'drafts': drafts,
        if (lighter case final offer?) 'lighter': [offer.days, offer.percent],
        if (rest case final rest?)
          'rest': [
            rest.startedAt.millisecondsSinceEpoch,
            rest.endsAt.millisecondsSinceEpoch,
          ],
        'cardio': [
          for (final clock in clocks)
            {
              'exerciseId': clock.exerciseId,
              'elapsed': clock.elapsed.inMilliseconds,
              'runningSince': clock.runningSince?.millisecondsSinceEpoch,
            },
        ],
      }),
    );
  }

  static Future<void> erase() async =>
      (await SharedPreferences.getInstance()).remove(key);

  /// Null if nothing is stored or it cannot be read.
  static Future<SessionMemory?> read() async {
    final stored = (await SharedPreferences.getInstance()).getString(key);
    if (stored == null) return null;
    try {
      final map = jsonDecode(stored) as Map<String, dynamic>;
      final rest = map['rest'] as List<dynamic>?;
      // Older versions kept one clock, not a list.
      final kept = map['cardio'];
      final cardio = kept is Map ? [kept] : kept as List<dynamic>?;
      return SessionMemory(
        workoutId: map['workoutId'] as String,
        currentExerciseId: map['currentExerciseId'] as String?,
        lastLoggedAt: _time(map['lastLoggedAt']),
        appliedTap: map['appliedTap'] as int? ?? 0,
        restSetId: map['restSetId'] as String?,
        keptAt: _time(map['keptAt']),
        askedFor: _time(map['askedFor']),
        trace: map['trace'] == null
            ? null
            : PlanTrace.fromJson(map['trace'] as Map<String, dynamic>),
        drafts: map['drafts'] as Map<String, dynamic>? ?? const {},
        lighter: _lighter(map['lighter']),
        rest: rest == null
            ? null
            : RestTimer(startedAt: _time(rest[0])!, endsAt: _time(rest[1])!),
        clocks: [
          for (final clock in (cardio ?? const []).cast<Map<String, dynamic>>())
            CardioClock(
              exerciseId: clock['exerciseId'] as String,
              elapsed: Duration(milliseconds: clock['elapsed'] as int),
              runningSince: _time(clock['runningSince']),
            ),
        ],
      );
    } on Object catch (error, stackTrace) {
      _logger.warning('Ignoring unreadable state', error, stackTrace);
      return null;
    }
  }

  /// Anything else than what [write] stores is no offer, and no error.
  static Lighter? _lighter(Object? kept) => switch (kept) {
    [final int days, final int percent] when lighterChoices.contains(percent) =>
      (days: days, percent: percent),
    _ => null,
  };

  static DateTime? _time(Object? millis) => millis == null
      ? null
      : DateTime.fromMillisecondsSinceEpoch(millis as int);
}
