import 'exercise.dart';
import 'plan.dart';
import 'profile.dart';
import 'session.dart';
import 'still_on.dart';
import 'wording.dart';

// The live card is what a phone shows of the running workout outside the app:
// the Live Activity of an iPhone and the Live Update of Android. This file
// decides what it says. The phones only draw it.
//
// The buttons work while the app is closed, so the card holds everything that
// follows as well: one [LiveStep] for each open set, in the order they are
// done. Logging a set leads to the next step without asking the app.

/// The wire format. The phone ignores a card with another number.
const liveCardVersion = 1;

/// What a button does. The names are part of the wire format.
enum LiveAction {
  /// Stores the shown values and starts the rest.
  log,

  /// 30 seconds more rest, from now if it is over.
  extend,
  skip,

  /// Starts the cardio clock, or lets it go on.
  start,
  pause,

  /// Stores the time of the cardio clock.
  done,

  /// These two open the app.
  finish,
  add,
}

/// How a button looks: orange, grey, or white.
enum LiveLook { main, quiet, light }

typedef LiveButton = ({LiveAction action, String label, LiveLook look});

/// The states of a step.
enum LiveMode {
  /// A set is up, or cardio that was not started.
  work,
  rest,

  /// The rest ended and nothing was done since.
  over,

  /// The cardio clock runs.
  run,
  pause,
}

/// The words of one state. Null where a time stands instead.
class LiveFace {
  const LiveFace({
    required this.line,
    required this.text,
    required this.lead,
    required this.buttons,
    this.goal,
    this.right,
    this.big,
    this.beside,
    this.short,
    this.dot,
    this.chip,
    this.hasBar = false,
  });

  /// Below the name.
  final String line;

  /// Below the name in large, in place of [line].
  final String? goal;

  /// On the right of the name, else the workout time.
  final String? right;

  /// The large text, else the time of the rest or of the cardio clock.
  final String? big;
  final List<LiveButton> buttons;
  final bool hasBar;

  /// Dynamic Island: left, right (else a time), and the smallest form.
  final String lead;
  final String? short;
  final String? dot;

  /// Android: below the name or the time, beside the cardio clock, and in the
  /// status bar (else a time).
  final String text;
  final String? beside;
  final String? chip;

  Map<String, Object?> toJson() => {
    'line': line,
    'goal': goal,
    'right': right,
    'big': big,
    'buttons': [
      for (final button in buttons)
        {
          'do': button.action.name,
          'label': button.label,
          'look': button.look.name,
        },
    ],
    'bar': hasBar,
    'lead': lead,
    'short': short,
    'dot': dot,
    'text': text,
    'beside': beside,
    'chip': chip,
  };
}

enum LiveKind { set, cardio, done, empty }

/// One open set, or the end of the workout.
class LiveStep {
  const LiveStep({
    required this.kind,
    required this.title,
    required this.faces,
    this.exerciseId = '',
    this.setId = '',
    this.entry = const SetEntry(),
    this.restSeconds = 0,
    this.setsDone = 0,
    this.alert = '',
    this.clock,
  });
  final LiveKind kind;
  final String title;
  final Map<LiveMode, LiveFace> faces;
  final String exerciseId;
  final String setId;

  /// What is logged. For cardio the time is the goal, and the clock replaces it.
  final SetEntry entry;

  /// The rest after this set, 0 for none.
  final int restSeconds;

  /// The cardio clock of this exercise, which also runs while another one is up.
  /// Only on its first open set: logging that one ends the clock.
  final CardioClock? clock;

  /// Sets of the workout that are logged before this one.
  final int setsDone;

  /// What the notification "Rest is over" says is next.
  final String alert;

  Map<String, Object?> toJson() => {
    'kind': kind.name,
    'title': title,
    'exercise': exerciseId,
    'set': setId,
    'reps': entry.reps,
    'kg': entry.kg,
    'seconds': entry.seconds,
    'level': entry.level,
    'rest': restSeconds,
    'clock': clockJson(clock),
    'done': setsDone,
    'alert': alert,
    'faces': {
      for (final MapEntry(:key, :value) in faces.entries)
        key.name: value.toJson(),
    },
  };
}

class LiveCard {
  const LiveCard({
    required this.workoutId,
    required this.startedAt,
    required this.sets,
    required this.steps,
    this.rest,
    this.remind,
  });
  final String workoutId;
  final DateTime startedAt;

  /// The number of sets of each exercise.
  final List<int> sets;

  /// The first one is up. Never empty.
  final List<LiveStep> steps;

  /// Also after it ended, until something else happens.
  final RestTimer? rest;

  /// For the notification after a long time without a set.
  final LiveReminder? remind;

  Map<String, Object?> toJson() => {
    'v': liveCardVersion,
    'workout': workoutId,
    'startedAt': startedAt.millisecondsSinceEpoch,
    'sets': sets,
    'rest': restJson(rest),
    'restOver': restOverText,
    'restUntil': 'Rest until',
    'remind': remind?.toJson(),
    'steps': [for (final step in steps) step.toJson()],
  };
}

const restOverText = 'Rest is over';

/// `[start, end]` in milliseconds.
List<int>? restJson(RestTimer? rest) => rest == null
    ? null
    : [
        rest.startedAt.millisecondsSinceEpoch,
        rest.endsAt.millisecondsSinceEpoch,
      ];

/// `[collected milliseconds, running since or null]`.
List<int?>? clockJson(CardioClock? clock) => clock == null
    ? null
    : [
        clock.elapsed.inMilliseconds,
        clock.runningSince?.millisecondsSinceEpoch,
      ];

/// One tap on a button of the card, with everything it changed: applying it a
/// second time gives the same.
class LiveTap {
  const LiveTap({
    required this.number,
    required this.workoutId,
    required this.action,
    required this.exerciseId,
    required this.setId,
    required this.at,
    this.entry = const SetEntry(),
    this.rest,
    this.clock,
  });

  /// Throws if [json] is not a tap.
  factory LiveTap.fromJson(Map<String, Object?> json) {
    final exerciseId = json['exercise']! as String;
    final rest = json['rest'] as List<Object?>?;
    final clock = json['clock'] as List<Object?>?;
    return LiveTap(
      number: json['n']! as int,
      workoutId: json['workout']! as String,
      action: LiveAction.values.byName(json['do']! as String),
      exerciseId: exerciseId,
      setId: json['set']! as String,
      at: _time(json['at'])!,
      entry: SetEntry(
        reps: json['reps'] as int? ?? 0,
        kg: (json['kg'] as num? ?? 0).toDouble(),
        seconds: json['seconds'] as int? ?? 0,
        level: json['level'] as int? ?? 0,
      ),
      rest: rest == null
          ? null
          : RestTimer(startedAt: _time(rest[0])!, endsAt: _time(rest[1])!),
      clock: clock == null
          ? null
          : CardioClock(
              exerciseId: exerciseId,
              elapsed: Duration(milliseconds: clock[0]! as int),
              runningSince: _time(clock[1]),
            ),
    );
  }

  /// Counts up within a workout.
  final int number;
  final String workoutId;
  final LiveAction action;
  final String exerciseId;
  final String setId;
  final DateTime at;

  /// What was logged.
  final SetEntry entry;

  /// The rest and the clock after the tap.
  final RestTimer? rest;
  final CardioClock? clock;

  bool get isLog => action == LiveAction.log || action == LiveAction.done;

  static DateTime? _time(Object? millis) => millis == null
      ? null
      : DateTime.fromMillisecondsSinceEpoch(millis as int);
}

/// The card of [workout]. [rest] is the last one, also after its end.
LiveCard liveCardOf(
  RunningWorkout workout, {
  required WeightUnit unit,
  required bool restTimer,
  required CardioClock? Function(String exerciseId) clockOf,
  required SetEntry? Function(SessionSet set) draftOf,
  RestTimer? rest,
  DateTime? keptAt,
}) {
  final steps = _Steps(
    unit: unit,
    restTimer: restTimer,
    clockOf: clockOf,
    draftOf: draftOf,
  ).of(workout);
  final up = steps.first.kind;
  return LiveCard(
    workoutId: workout.id,
    startedAt: workout.startedAt,
    sets: [for (final exercise in workout.exercises) exercise.sets.length],
    steps: steps,
    rest: up == LiveKind.set || up == LiveKind.cardio ? rest : null,
    remind: LiveReminder.of(
      workout.name,
      lastLoggedAt: workout.lastLoggedAt,
      keptAt: keptAt,
    ),
  );
}

class _Steps {
  const _Steps({
    required this.unit,
    required this.restTimer,
    required this.clockOf,
    required this.draftOf,
  });
  final WeightUnit unit;
  final bool restTimer;
  final CardioClock? Function(String exerciseId) clockOf;
  final SetEntry? Function(SessionSet set) draftOf;

  List<LiveStep> of(RunningWorkout workout) {
    final exercises = workout.exercises;
    if (exercises.isEmpty) return [_empty(workout)];
    final total = exercises.fold(0, (sum, e) => sum + e.sets.length);
    var done = exercises
        .expand((exercise) => exercise.sets)
        .where((set) => set.logged != null)
        .length;
    final steps = <LiveStep>[];
    for (final exercise in _order(workout)) {
      // The last normal set of this run, whose weight the next one takes over.
      SetEntry? logged;
      var isFirst = true;
      for (final (index, set) in exercise.sets.indexed) {
        if (set.logged != null) continue;
        final entry = _entry(exercise, set, logged);
        final isLast = done + 1 == total;
        steps.add(
          exercise.exercise.kind == ExerciseKind.cardio
              ? _cardio(exercise, set, entry, done, isFirst: isFirst)
              : _set(exercise, index, entry, done, isLast: isLast),
        );
        if (set.kind.isMeasured) logged = entry;
        isFirst = false;
        done++;
      }
    }
    return [...steps, _done(workout, total)];
  }

  /// The unfinished exercises as they follow each other: the current one, those
  /// after it, then those before it.
  List<SessionExercise> _order(RunningWorkout workout) {
    final all = workout.exercises;
    final current = all.indexWhere((e) => e.id == workout.currentExerciseId);
    final from = current < 0 ? 0 : current;
    return [
      for (final exercise in [...all.skip(from), ...all.take(from)])
        if (!exercise.isDone) exercise,
    ];
  }

  /// What logging [set] will store. [before] is the open normal set logged
  /// before it, which takes away what was turned on the following normal ones.
  /// A warm-up or wind-down takes no weight.
  SetEntry _entry(SessionExercise exercise, SessionSet set, SetEntry? before) {
    if (exercise.exercise.kind == ExerciseKind.cardio) {
      return cardioEntry(
        exercise.exercise,
        set,
        SetEntry.cardio(
          seconds: set.planned.seconds,
          level: (draftOf(set) ?? set.planned).level,
        ),
      );
    }
    final start = strengthStart(exercise.exercise, set, unit);
    if (before == null || !set.kind.isMeasured || set.hasOwnWeight) {
      return draftOf(set) ?? start;
    }
    return exercise.takesOverWeight
        ? SetEntry.strength(reps: set.planned.reps, kg: before.kg)
        : start;
  }

  LiveStep _set(
    SessionExercise exercise,
    int index,
    SetEntry entry,
    int done, {
    required bool isLast,
  }) {
    final equipment = exercise.exercise.equipment;
    final kinds = exercise.kinds;
    final kind = kinds[index];
    final number = setNumber(kinds, index);
    final name = kind == SetKind.normal ? 'Set $number' : kind.label;
    final line = setPlace(kinds, index);
    // In the smallest circle of the Dynamic Island.
    final dot = switch (kind) {
      SetKind.warmUp => '↗',
      SetKind.normal => '$number',
      SetKind.windDown => '↘',
    };
    final goal = setText(entry, unit, equipment: equipment);
    final weight = entry.kg == 0
        ? null
        : weightText(entry.kg, unit, equipment: equipment);
    final log = [
      (
        action: LiveAction.log,
        label: 'Log ${setWords(kinds, index)}',
        look: LiveLook.main,
      ),
    ];
    LiveFace face({required bool over}) => LiveFace(
      line: line,
      right: over ? restOverText : null,
      big: goal,
      buttons: log,
      lead: name,
      short: over ? 'Go' : weight ?? goal,
      dot: over ? 'Go' : dot,
      text: over ? '$restOverText, ${_lower(line)}' : line,
      chip: over ? 'Go' : name,
    );
    return LiveStep(
      kind: LiveKind.set,
      title: exercise.exercise.name,
      exerciseId: exercise.id,
      setId: exercise.sets[index].id,
      entry: entry,
      restSeconds: restTimer && !isLast ? exercise.restSeconds : 0,
      setsDone: done,
      alert: '${exercise.exercise.name}, ${_lower(line)}, $goal',
      faces: {
        LiveMode.work: face(over: false),
        LiveMode.over: face(over: true),
        LiveMode.rest: _rest(line, goal: goal, lead: name, isNext: index == 0),
      },
    );
  }

  /// A rest before the first set of an exercise says that it is another one.
  LiveFace _rest(
    String line, {
    required String goal,
    required String lead,
    required bool isNext,
  }) {
    final right = isNext ? 'Next exercise' : line;
    return LiveFace(
      line: line,
      goal: goal,
      right: right,
      buttons: const [
        (action: LiveAction.extend, label: '+30 s', look: LiveLook.quiet),
        (action: LiveAction.skip, label: 'Skip', look: LiveLook.light),
      ],
      hasBar: true,
      lead: lead,
      // On Android the time stands above this.
      text: '${isNext ? right : 'Then ${_lower(line)}'}, $goal',
    );
  }

  LiveStep _cardio(
    SessionExercise exercise,
    SessionSet set,
    SetEntry entry,
    int done, {
    required bool isFirst,
  }) {
    final minutes = entry.seconds > 0
        ? hoursText((entry.seconds / 60).round())
        : null;
    final line = minutes == null ? _cardioWord : 'Goal $minutes';
    const finish = (
      action: LiveAction.done,
      label: 'Done',
      look: LiveLook.light,
    );
    const start = (
      action: LiveAction.start,
      label: 'Start',
      look: LiveLook.main,
    );
    LiveFace face(
      List<LiveButton> buttons, {
      String? before,
      bool isOver = false,
      bool hasBar = false,
      String lead = _cardioWord,
      String? chip,
    }) {
      final text = before == null
          ? line
          : minutes == null
          ? before
          : '$before, ${_lower(line)}';
      return LiveFace(
        line: isOver ? line : text,
        text: text,
        right: isOver ? restOverText : null,
        beside: hasBar && minutes != null ? 'of $minutes' : null,
        buttons: buttons,
        hasBar: hasBar && minutes != null,
        lead: lead,
        short: isOver ? 'Go' : null,
        dot: isOver ? 'Go' : null,
        chip: chip,
      );
    }

    return LiveStep(
      kind: LiveKind.cardio,
      title: exercise.exercise.name,
      exerciseId: exercise.id,
      setId: set.id,
      entry: entry,
      clock: isFirst ? clockOf(exercise.id) : null,
      setsDone: done,
      alert: [exercise.exercise.name, ?minutes].join(', '),
      faces: {
        LiveMode.work: face([start], chip: _cardioWord),
        LiveMode.over: face(
          [start],
          before: restOverText,
          isOver: true,
          chip: 'Go',
        ),
        LiveMode.rest: _rest(
          line,
          goal: minutes ?? _cardioWord,
          lead: _cardioWord,
          isNext: true,
        ),
        LiveMode.run: face([
          (action: LiveAction.pause, label: 'Pause', look: LiveLook.quiet),
          finish,
        ], hasBar: true),
        LiveMode.pause: face(
          [start, finish],
          before: _pausedWord,
          hasBar: true,
          lead: _pausedWord,
        ),
      },
    );
  }

  static const _cardioWord = 'Cardio';
  static const _pausedWord = 'Paused';

  LiveStep _done(RunningWorkout workout, int total) => LiveStep(
    kind: LiveKind.done,
    title: workout.name,
    setsDone: total,
    faces: const {
      LiveMode.work: LiveFace(
        line: 'All sets done',
        text: 'All sets done',
        lead: 'Done',
        dot: '✓',
        chip: 'Done',
        buttons: [
          (
            action: LiveAction.finish,
            label: 'Finish workout',
            look: LiveLook.main,
          ),
        ],
      ),
    },
  );

  LiveStep _empty(RunningWorkout workout) => LiveStep(
    kind: LiveKind.empty,
    title: 'No exercises yet',
    faces: {
      LiveMode.work: LiveFace(
        line: '',
        text: workout.name,
        lead: 'Zenith',
        dot: '+',
        chip: 'Zenith',
        buttons: const [
          (action: LiveAction.add, label: 'Add exercise', look: LiveLook.main),
        ],
      ),
    },
  );

  static String _lower(String text) =>
      '${text[0].toLowerCase()}${text.substring(1)}';
}
