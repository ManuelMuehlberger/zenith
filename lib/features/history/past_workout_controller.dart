import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../domain/history.dart';
import '../../domain/insights.dart';
import '../../domain/plan.dart';
import '../../domain/stores.dart';

typedef _Feeling = ({int? mood, String note});

/// The past workout on the page. A correction is shown at once and written in
/// the order it was made, so leaving or a failed write loses nothing.
class PastWorkoutController extends ChangeNotifier {
  PastWorkoutController({
    required this.history,
    required this.insights,
    required this.id,
    this.onWriteFailed,
  }) {
    history.addListener(_forget);
    insights.addListener(_forget);
  }

  final HistoryStore history;
  final InsightsReader insights;
  final String id;
  VoidCallback? onWriteFailed;

  /// Corrections the store does not have yet.
  final _sets = <String, List<SetEntry>>{};
  _Feeling? _feeling;
  Future<bool> _writes = Future.value(true);
  var _disposed = false;

  /// The last state the store had. It stays when the workout is deleted.
  PastWorkout? _stored;
  WorkoutSummary? _summary;
  PastWorkout? _shown;
  var _stale = true;

  void _forget() {
    if (_disposed) return;
    _stale = true;
    notifyListeners();
  }

  /// Reads once after a change, however many stores told about it.
  void _read() {
    if (!_stale) return;
    _stale = false;
    for (final workout in history.workouts) {
      if (workout.id != id) continue;
      _stored = workout;
      _summary = insights.summary(workout);
    }
    _shown = _corrected(_stored);
  }

  /// Null when there is no such workout.
  PastWorkout? get workout {
    _read();
    return _shown;
  }

  WorkoutSummary? get summary {
    _read();
    return _summary;
  }

  PastWorkout? _corrected(PastWorkout? stored) => stored == null
      ? null
      : PastWorkout(
          id: stored.id,
          planId: stored.planId,
          name: stored.name,
          style: stored.style,
          color: stored.color,
          coverImage: stored.coverImage,
          startedAt: stored.startedAt,
          minutes: stored.minutes,
          mood: _feeling == null ? stored.mood : _feeling!.mood,
          note: _feeling?.note ?? stored.note,
          exercises: [
            for (final done in stored.exercises)
              PastExercise(
                id: done.id,
                exercise: done.exercise,
                sets: _sets[done.id] ?? done.sets,
              ),
          ],
        );

  void setSets(String pastExerciseId, List<SetEntry> sets) {
    _sets[pastExerciseId] = List.unmodifiable(sets);
    _changed();
  }

  void setFeeling({required int? mood, required String note}) {
    _feeling = (mood: mood, note: note);
    _changed();
  }

  void _changed() {
    _stale = true;
    // An Undo can come after the page is closed.
    if (!_disposed) notifyListeners();
    unawaited(flush());
  }

  /// Writes the time after the corrections before it. It is shown only once it
  /// is stored.
  Future<bool> saveMinutes(int minutes) => _writes = _writes.then((_) async {
    try {
      await history.saveMinutes(id, minutes);
    } catch (_) {
      onWriteFailed?.call();
      return false;
    }
    return true;
  });

  /// Writes what is not stored yet. False when that failed.
  Future<bool> flush() => _writes = _writes.then((_) => _write());

  Future<bool> _write() async {
    try {
      for (final MapEntry(:key, :value) in _sets.entries.toList()) {
        await history.correctSets(id, key, value);
        // A newer correction waits for its own turn.
        if (identical(_sets[key], value)) _sets.remove(key);
      }
      final feeling = _feeling;
      if (feeling != null) {
        await history.saveMood(id, mood: feeling.mood, note: feeling.note);
        if (_feeling == feeling) _feeling = null;
      }
    } catch (_) {
      onWriteFailed?.call();
      return false;
    }
    _forget();
    return true;
  }

  /// Waits for the corrections, so that none is written to a deleted workout.
  Future<Undo> delete() async {
    // The page shows it while it closes.
    _read();
    await flush();
    return history.delete(id);
  }

  @override
  void dispose() {
    _disposed = true;
    history.removeListener(_forget);
    insights.removeListener(_forget);
    super.dispose();
  }
}
