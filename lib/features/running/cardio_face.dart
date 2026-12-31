import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../domain/plan.dart';
import '../../domain/session.dart';
import '../../domain/wording.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/controls.dart';
import '../../ui/haptics.dart';
import '../../ui/press.dart';
import '../../ui/second_ticker.dart';
import '../../ui/training.dart';
import 'card_face.dart';
import 'card_sizes.dart';
import 'face_context.dart';
import 'open_set.dart';
import 'running_controller.dart';
import 'value_sheets.dart';
import 'window_gestures.dart';

const _lowestLevel = 1;
const _ticksHeight = 52.0;
const _ticks = 60;
const _gap = 14.0;

/// The cardio set in the card: the planned time as lines that fill, the time
/// and the level, and what starts and ends the clock. With a sheet open only
/// the fields and the button.
CardFace cardioFace(FaceContext face, SessionExercise exercise) {
  final set = face.controller.activeSet(exercise);
  final sizes = face.sizes;
  final picking = set != null && face.pick?.setId == set.id;
  final head = cardTopPad + sizes.title(exercise.exercise.name);
  final title = CardTitle(
    name: exercise.exercise.name,
    onOptions: () => face.onOptions(exercise.id),
    onOpen: () => face.onOpen(exercise.id),
  );
  if (set == null || (set.logged != null && !picking)) {
    return _loggedFace(face, exercise, set, head + 6, title);
  }
  final (goal, last, goalHeight) = _goalOf(sizes, face.controller, set);
  final hideButton = picking || !face.needsButton(set);
  final fields = _CardioFields(face: face, exercise: exercise, set: set);
  final foot = hideButton ? cardPad : sizes.foot;
  return CardFace(
    least: picking ? 0 : head + 6 + _bodyHeight(goalHeight) + foot,
    head: head + (picking ? 14 : 6),
    body: picking ? smallFieldHeight : _bodyHeight(goalHeight),
    foot: foot,
    title: title,
    button: hideButton
        ? null
        : _CardioButtons(face: face, exercise: exercise, set: set),
    content: picking
        ? fields
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: _gap,
            children: [
              SizedBox(
                height: _ticksHeight,
                child: _Ticks(face: face, exercise: exercise, set: set),
              ),
              SizedBox(
                height: goalHeight,
                child: _Goal(
                  goal: goal,
                  last: last,
                  stacked: sizes.stacksGoal(
                    'Goal $goal',
                    last == null ? null : 'Last time $last',
                  ),
                ),
              ),
              fields,
            ],
          ),
  );
}

/// The logged sets as closed rows. The corrected one has its fields below.
CardFace _loggedFace(
  FaceContext face,
  SessionExercise exercise,
  SessionSet? corrected,
  double head,
  Widget title,
) {
  final line = face.sizes.setLine(exercise.sets.length);
  final fields = corrected == null
      ? 0.0
      : openSetGap + smallFieldHeight + openSetPad;
  final button = corrected != null && face.needsButton(corrected)
      ? _CardioButtons(face: face, exercise: exercise, set: corrected)
      : null;
  final foot = button == null ? cardPad : face.sizes.foot;
  final at = corrected == null ? -1 : exercise.sets.indexOf(corrected);
  return CardFace(
    head: head,
    body: exercise.sets.length * line + fields,
    foot: foot,
    least: head + (exercise.sets.isEmpty ? 0 : line) + fields + foot,
    reveal: at < 0 ? 0 : (at + 1) * line + fields,
    title: title,
    button: button,
    content: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final set in exercise.sets) ...[
          SizedBox(
            height: line,
            child: LoggedRow(
              key: ValueKey(set.id),
              face: face,
              exercise: exercise,
              set: set,
              open: set.id == corrected?.id,
            ),
          ),
          if (set.id == corrected?.id) ...[
            const SizedBox(height: openSetGap),
            _CardioFields(face: face, exercise: exercise, set: set),
            const SizedBox(height: openSetPad),
          ],
        ],
      ],
    ),
  );
}

/// The planned time, the one of last time and the height of their line.
(String?, String?, double) _goalOf(
  CardSizes sizes,
  RunningController controller,
  SessionSet set,
) {
  final goal = set.planned.seconds > 0
      ? hoursText((set.planned.seconds / 60).round())
      : null;
  final last = set.last == null ? null : setText(set.last!, controller.unit);
  final height = sizes.goal(
    goal == null ? '' : 'Goal $goal',
    last == null ? null : 'Last time $last',
  );
  return (goal, last, height);
}

double _bodyHeight(double goalHeight) =>
    _ticksHeight + _gap + goalHeight + _gap + smallFieldHeight;

/// The height of the card that shows the name, the open set and the buttons.
// policy: allow-public-api what the large cover has to leave free
double leastCardioCard(
  CardSizes sizes,
  RunningController controller,
  SessionExercise exercise,
) {
  if (exercise.sets.isEmpty) return 0;
  final head = cardTopPad + sizes.title(exercise.exercise.name) + 6;
  final set = controller.activeSet(exercise);
  if (set == null) {
    return head + sizes.setLine(exercise.sets.length) + cardPad;
  }
  return head + _bodyHeight(_goalOf(sizes, controller, set).$3) + sizes.foot;
}

/// The clock of [exercise] while [set] is open.
CardioClock? _clockOf(
  FaceContext face,
  SessionExercise exercise,
  SessionSet set,
) {
  return set.logged == null
      ? face.controller.session.cardioOf(exercise.id)
      : null;
}

Duration _elapsed(FaceContext face, SessionSet set, CardioClock? clock) {
  final logged = set.logged;
  if (logged != null) return Duration(seconds: logged.seconds);
  if (clock == null) return Duration.zero;
  final since = clock.runningSince;
  if (since == null) return clock.elapsed;
  return clock.elapsed + face.controller.stores.now().difference(since);
}

/// Rebuilds [builder] with the time of the clock while it runs.
class _Clock extends StatelessWidget {
  const _Clock({
    required this.face,
    required this.exercise,
    required this.set,
    required this.builder,
  });
  final FaceContext face;
  final SessionExercise exercise;
  final SessionSet set;
  final Widget Function(BuildContext, Duration) builder;

  @override
  Widget build(BuildContext context) {
    final clock = _clockOf(face, exercise, set);
    final since = clock?.runningSince;
    return SecondTicker(
      anchor: since?.subtract(clock!.elapsed) ?? face.controller.stores.now(),
      running: since != null,
      now: face.controller.stores.now,
      builder: (context) => builder(context, _elapsed(face, set, clock)),
    );
  }
}

/// 60 lines against the planned time, orange while it fills. Over it they turn
/// white from the start.
class _Ticks extends StatelessWidget {
  const _Ticks({required this.face, required this.exercise, required this.set});
  final FaceContext face;
  final SessionExercise exercise;
  final SessionSet set;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: cardPad),
    child: _Clock(
      face: face,
      exercise: exercise,
      set: set,
      builder: (context, elapsed) => CustomPaint(
        size: Size.infinite,
        painter: CardioTicks(
          share: set.planned.seconds > 0
              ? elapsed.inSeconds / set.planned.seconds
              : 0,
          fill: context.z.accent,
          over: context.z.onNight,
        ),
      ),
    ),
  );
}

/// Paints the lines. [share] is the time against the planned time.
class CardioTicks extends CustomPainter {
  const CardioTicks({
    required this.share,
    required this.fill,
    required this.over,
    this.height = 40,
  });
  final double share;

  /// How high each line is.
  final double height;
  final Color fill;
  final Color over;

  @override
  void paint(Canvas canvas, Size size) {
    const width = 3.0;
    final step = (size.width - width) / (_ticks - 1);
    final top = (size.height - height) / 2;
    final beyond = (share - 1).clamp(0, 1) * _ticks;
    for (var i = 0; i < _ticks; i++) {
      final color = i < beyond
          ? over
          : i < share * _ticks
          ? fill
          : fill.withValues(alpha: 0.22);
      canvas.drawRRect(
        RRect.fromLTRBR(
          i * step,
          top,
          i * step + width,
          top + height,
          const Radius.circular(2),
        ),
        Paint()..color = color,
      );
    }
  }

  @override
  bool shouldRepaint(CardioTicks old) =>
      share != old.share ||
      fill != old.fill ||
      over != old.over ||
      height != old.height;
}

class _Goal extends StatelessWidget {
  const _Goal({required this.goal, required this.last, required this.stacked});
  final String? goal;
  final String? last;
  final bool stacked;

  @override
  Widget build(BuildContext context) {
    final pairs = [
      if (goal case final goal?) ('Goal', goal),
      if (last case final last?) ('Last time', last),
    ];
    final texts = [
      for (final (name, value) in pairs)
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text.rich(
            TextSpan(
              text: '$name ',
              style: ZText.small.copyWith(color: context.z.onNightSoft),
              children: [
                TextSpan(
                  text: value,
                  style: ZText.small.copyWith(color: context.z.onNight),
                ),
              ],
            ),
          ),
        ),
    ];
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: cardPad),
      child: stacked
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: texts,
            )
          : Row(spacing: 20, children: texts),
    );
  }
}

/// The time, which a tap types in, and the level.
class _CardioFields extends StatelessWidget {
  const _CardioFields({
    required this.face,
    required this.exercise,
    required this.set,
  });
  final FaceContext face;
  final SessionExercise exercise;
  final SessionSet set;

  @override
  Widget build(BuildContext context) => TurnRow(child: _row(context));

  Widget _row(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: cardPad),
    child: SizedBox(
      height: smallFieldHeight,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          Expanded(flex: 115, child: _time(context)),
          if (exercise.exercise.logsLevel)
            Expanded(
              flex: 100,
              child: ListenableBuilder(
                listenable: face.controller.drafts,
                builder: (context, _) => _level(),
              ),
            ),
        ],
      ),
    ),
  );

  Widget _time(BuildContext context) => _Clock(
    face: face,
    exercise: exercise,
    set: set,
    builder: (context, elapsed) {
      final z = context.z;
      final scaler = MediaQuery.textScalerOf(
        context,
      ).clamp(maxScaleFactor: 1.3);
      return ZTap(
        label: 'Time, type it in',
        value: clockText(elapsed),
        corner: ZSize.trainingCorner,
        onDark: true,
        onTap: () =>
            showTimeSheet(context, face.controller, exercise.id, set.id),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: z.paper,
            borderRadius: const BorderRadius.all(
              Radius.circular(ZSize.trainingCorner),
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    clockText(elapsed),
                    textScaler: scaler,
                    style: ZText.number.copyWith(
                      color: z.onPaper,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ),
              Text(
                'min',
                textScaler: scaler,
                style: ZText.small.copyWith(color: z.onPaperSoft),
              ),
            ],
          ),
        ),
      );
    },
  );

  Widget _level() {
    final controller = face.controller;
    final entry = controller.cardioEntryOf(exercise, set);
    return NumberField(
      value: entry.level.toDouble(),
      grid: const StepGrid(1),
      min: _lowestLevel.toDouble(),
      // A level above what the gym has now stays as it is.
      max: max(controller.highestLevel, entry.level).toDouble(),
      unit: 'level',
      label: 'Level',
      height: smallFieldHeight,
      open: face.picks(set, ValueKind.level),
      onChanged: (value) => controller.change(
        set,
        SetEntry.cardio(
          seconds: controller.entryOf(set).seconds,
          level: value.round(),
        ),
      ),
      onOpen: () => face.onPick(
        ValuePick(
          exerciseId: exercise.id,
          setId: set.id,
          kind: ValueKind.level,
        ),
      ),
    );
  }
}

/// Start, then Pause and Done. A logged set is saved.
class _CardioButtons extends StatelessWidget {
  const _CardioButtons({
    required this.face,
    required this.exercise,
    required this.set,
  });
  final FaceContext face;
  final SessionExercise exercise;
  final SessionSet set;

  @override
  Widget build(BuildContext context) {
    final controller = face.controller;
    if (set.logged != null) {
      return ZButton(
        'Save set ${exercise.sets.indexOf(set) + 1}',
        kind: ZButtonKind.training,
        onPressed: () => controller.press(
          () => controller.save(
            exercise.id,
            set,
            entry: controller.cardioEntryOf(exercise, set),
          ),
        ),
      );
    }
    final clock = _clockOf(face, exercise, set);
    if (clock == null) {
      return ZButton(
        'Start',
        kind: ZButtonKind.training,
        onPressed: () =>
            controller.press(() => controller.startCardio(exercise.id)),
      );
    }
    final running = clock.runningSince != null;
    return Row(
      spacing: 8,
      children: [
        Expanded(
          child: ZButton(
            running ? 'Pause' : 'Resume',
            kind: ZButtonKind.second,
            onDark: true,
            onPressed: () => controller.press(
              running
                  ? controller.pauseCardio
                  : () => controller.startCardio(exercise.id),
            ),
          ),
        ),
        Expanded(
          child: ZButton(
            'Done',
            kind: ZButtonKind.training,
            onPressed: () => controller.press(() => _done(clock)),
          ),
        ),
      ],
    );
  }

  void _done(CardioClock clock) {
    unawaited(Haptics.mediumImpact());
    final seconds = _elapsed(face, set, clock).inSeconds;
    unawaited(
      face.controller.log(
        exercise.id,
        set.id,
        entry: SetEntry.cardio(
          seconds: seconds < 1 ? 1 : seconds,
          level: face.controller.cardioEntryOf(exercise, set).level,
        ),
      ),
    );
  }
}
