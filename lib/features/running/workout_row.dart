import 'package:flutter/gestures.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/profile.dart';
import '../../domain/session.dart';
import '../../domain/stores.dart';
import '../../domain/wording.dart';
import '../../theme/palettes.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/icons.dart';
import '../../ui/press.dart';
import '../../ui/second_ticker.dart';
import 'card_shell.dart';
import 'cardio_face.dart';
import 'set_lines.dart';
import 'window_places.dart';

/// A row without large text.
const _height = 60.0;

/// The height of "Add exercise".
const addRowHeight = 56.0;

const _picture = 44.0;
const _handle = 48.0;

/// The dots of the sets of a row, and the room before them.
const _dot = 9.0;
const _dotGap = 4.0;
const _ring = 1.8;
const _beforeDots = 8.0;

/// The text beside the dots gets no smaller than this, else words stand for
/// both.
const _leastText = 12.0;

/// The lines of a cardio clock below a row, their height and the room around
/// them.
const _lines = 28.0;
const _aboveLines = 2.0;
const _belowLines = 14.0;
const _linesSides = 20.0;

/// How much taller a closed row with a cardio clock is.
const clockRowRoom = _aboveLines + _lines + _belowLines;

/// The height of the slot of every row, with its margins. All rows have the
/// same, so that they can change places.
double rowSlotHeight(BuildContext context, List<SessionExercise> exercises) {
  final scaler = MediaQuery.textScalerOf(context);
  final base = DefaultTextStyle.of(context).style;
  final room =
      MediaQuery.sizeOf(context).width.clamp(0, ZSize.maxContentWidth) -
      2 * ZSize.margin -
      8 -
      _picture -
      14 -
      _handle -
      4;
  var name = 0.0;
  for (final exercise in exercises) {
    final painter = TextPainter(
      text: TextSpan(
        text: exercise.exercise.name,
        style: base.merge(ZText.name),
      ),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
      maxLines: 2,
    )..layout(maxWidth: room);
    if (painter.height > name) name = painter.height;
    painter.dispose();
  }
  final needed = name + scaler.scale(15) * 1.25 + 12;
  return (needed > _height ? needed : _height) + 2 * rowInset;
}

/// The amount below the name of a row, in the words of the design.
String amountText(SessionExercise exercise, WeightUnit unit) {
  final sets = [for (final set in exercise.sets) set.logged ?? set.planned];
  final logged = exercise.sets.any((set) => set.logged != null);
  return setsText(
    sets,
    unit,
    planned: !logged,
    equipment: exercise.exercise.equipment,
  );
}

/// Turns the square of a row on the list with its ink drawing into the one of
/// a dark row with a white drawing.
ColorFilter onDarkPicture(ZColors z) {
  double slope(double fill, double ink, double toFill, double toInk) =>
      (toFill - toInk) / (fill - ink);
  final r = slope(z.fill.r, z.ink.r, z.trainingRaised.r, z.onNight.r);
  final g = slope(z.fill.g, z.ink.g, z.trainingRaised.g, z.onNight.g);
  final b = slope(z.fill.b, z.ink.b, z.trainingRaised.b, z.onNight.b);
  return ColorFilter.matrix([
    r, 0, 0, 0, (z.onNight.r - r * z.ink.r) * 255, //
    0, g, 0, 0, (z.onNight.g - g * z.ink.g) * 255, //
    0, 0, b, 0, (z.onNight.b - b * z.ink.b) * 255, //
    0, 0, 0, 1, 0,
  ]);
}

/// An exercise above or below the card. With a break or a cardio clock it is
/// dark, like the card.
class WorkoutRow extends StatelessWidget {
  const WorkoutRow({
    required this.exercise,
    required this.unit,
    required this.onTap,
    required this.height,
    this.rest,
    this.cardio,
    this.lifted = false,
    this.handle,
    this.timer,
    super.key,
  });
  final SessionExercise exercise;
  final WeightUnit unit;

  /// The height of a row without the lines of a clock.
  final double height;

  /// The break of this exercise and the set that is next.
  final ({RestTimer rest, Clock now, String? next})? rest;

  /// The clock of a started cardio exercise. Its time stands for the amount.
  final ({CardioClock clock, Clock now})? cardio;
  final VoidCallback onTap;

  /// It is being moved.
  final bool lifted;

  /// Null for a finished exercise, which cannot be moved.
  final Widget? handle;

  /// The time of the break, on orange in place of the picture.
  final Widget? timer;

  @override
  Widget build(BuildContext context) {
    final timer = cardio;
    if (timer == null || exercise.isDone) {
      return _row(context, rest?.next ?? amountText(exercise, unit));
    }
    final clock = timer.clock;
    final since = clock.runningSince;
    final goal = exercise.sets
        .firstWhere((s) => s.logged == null)
        .planned
        .seconds;
    return SecondTicker(
      now: timer.now,
      anchor: (since ?? timer.now()).subtract(clock.elapsed),
      running: since != null,
      builder: (context) {
        final elapsed = clock.pausedAt(timer.now()).elapsed;
        final time = clockText(elapsed);
        final target = goal > 0
            ? ' of ${clockText(Duration(seconds: goal))}'
            : '';
        return _row(
          context,
          '${since == null ? 'Paused, ' : ''}$time$target',
          share: goal > 0 ? elapsed.inSeconds / goal : 0,
        );
      },
    );
  }

  /// [share] is the time of a clock against the planned time, null without one.
  Widget _row(BuildContext context, String amount, {double? share}) {
    final z = context.z;
    final done = exercise.isDone;
    final name = exercise.exercise.name;
    final dark = rest != null || share != null;
    // Only a plain row of an exercise that was begun says how far it is.
    final logged = exercise.sets.where((set) => set.logged != null).length;
    final sets = dark || done || logged == 0
        ? null
        : (done: logged, total: exercise.sets.length);
    final state = done
        ? ', done'
        : sets != null
        ? ', ${_doneText(sets)}'
        : timer == null
        ? ''
        : ', resting';
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: ZSize.margin,
        vertical: rowInset,
      ),
      child: AnimatedScale(
        scale: lifted ? 1.03 : 1,
        duration: ZMotion.calm(context) ? Duration.zero : ZMotion.press,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: dark ? z.training : z.card,
            borderRadius: const BorderRadius.all(
              Radius.circular(ZSize.trainingCorner),
            ),
            boxShadow: lifted ? context.art.shadows.liftedRow : null,
          ),
          child: ClipRRect(
            borderRadius: const BorderRadius.all(
              Radius.circular(ZSize.trainingCorner),
            ),
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (rest case final rest?)
                  RestFill(rest: rest.rest, now: rest.now),
                if (share != null) _ticks(z, share),
                ZTap(
                  label: name,
                  value: '$amount$state',
                  corner: ZSize.trainingCorner,
                  onDark: dark,
                  onTap: onTap,
                  child: _top(
                    _content(context, amount, sets: sets, dark: dark),
                  ),
                ),
                if (handle case final handle?)
                  Positioned(
                    right: 2,
                    top: 0,
                    height: height,
                    child: Center(child: handle),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// At the top of the row, which can be taller than it.
  Widget _top(Widget child) => Align(
    alignment: Alignment.topCenter,
    child: SizedBox(height: height, child: child),
  );

  /// The lines of the clock below the texts. A row that is not tall yet cuts
  /// them off.
  Widget _ticks(ZColors z, double share) => LayoutBuilder(
    builder: (context, box) => box.maxHeight <= height + 0.5
        ? const SizedBox.shrink()
        : Stack(
            children: [
              Positioned(
                left: _linesSides,
                right: _linesSides,
                top: height + _aboveLines,
                height: _lines,
                child: CustomPaint(
                  painter: CardioTicks(
                    share: share,
                    fill: z.accent,
                    over: z.onNight,
                    height: _lines,
                  ),
                ),
              ),
            ],
          ),
  );

  Widget _content(
    BuildContext context,
    String amount, {
    required ({int done, int total})? sets,
    required bool dark,
  }) {
    final z = context.z;
    final done = exercise.isDone;
    return Padding(
      padding: const EdgeInsets.only(left: 8, right: _handle + 4),
      child: Row(
        spacing: 14,
        children: [
          if (timer case final clock?)
            Container(
              width: _picture,
              height: _picture,
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 5),
              decoration: BoxDecoration(
                color: z.accent,
                borderRadius: const BorderRadius.all(
                  Radius.circular(ZSize.iconCorner),
                ),
              ),
              child: clock,
            )
          else if (dark)
            ColorFiltered(
              colorFilter: onDarkPicture(z),
              child: RowPicture(exercise: exercise, done: done),
            )
          else
            RowPicture(exercise: exercise, done: done),
          Expanded(
            child: RowTexts(
              name: exercise.exercise.name,
              second: amount,
              sets: sets,
              color: dark ? z.onNight : z.ink,
              // The set of a break is read at a glance.
              soft: rest != null
                  ? z.onNight
                  : dark
                  ? z.onNightSoft
                  : z.inkSoft,
            ),
          ),
        ],
      ),
    );
  }
}

/// The square before the name: the equipment, or the check when all sets are
/// logged.
class RowPicture extends StatelessWidget {
  const RowPicture({required this.exercise, required this.done, super.key});
  final SessionExercise exercise;
  final bool done;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: done
        ? Container(
            width: _picture,
            height: _picture,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: context.z.ink,
              borderRadius: const BorderRadius.all(
                Radius.circular(ZSize.iconCorner),
              ),
            ),
            child: ZGlyph(
              ZIcon.check,
              size: 20,
              color: context.z.card,
              stroke: 3.4,
            ),
          )
        : EquipmentIcon(exercise.exercise.equipment, size: _picture),
  );
}

/// The name of a row and the line below it.
class RowTexts extends StatelessWidget {
  const RowTexts({
    required this.name,
    required this.second,
    required this.color,
    required this.soft,
    this.sets,
    super.key,
  });
  final String name;
  final String second;

  /// Dots after [second], for an exercise with some sets logged.
  final ({int done, int total})? sets;
  final Color color;
  final Color soft;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisAlignment: MainAxisAlignment.center,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        name,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: ZText.name.copyWith(color: color),
      ),
      if (sets case final sets?) _withDots(sets) else _line(second),
    ],
  );

  Widget _line(String text) => FittedBox(
    fit: BoxFit.scaleDown,
    alignment: Alignment.centerLeft,
    child: Text(text, style: _style),
  );

  TextStyle get _style => ZText.small.copyWith(
    color: soft,
    fontFeatures: const [FontFeature.tabularFigures()],
  );

  /// The text gets shorter first, the dots never wrap or get cut. Where the
  /// text would get too small, words say how far it is.
  Widget _withDots(({int done, int total}) sets) => LayoutBuilder(
    builder: (context, box) {
      final dots = sets.total * (_dot + _dotGap) - _dotGap;
      final room = box.maxWidth - dots - _beforeDots;
      final scaler = MediaQuery.textScalerOf(context);
      final full = textWidth(context, second, _style);
      final shrunk = scaler.scale(_style.fontSize!) * room / full;
      if (room < full && shrunk < _leastText) return _line(_doneText(sets));
      return Row(
        spacing: _beforeDots,
        children: [
          Flexible(child: _line(second)),
          SetDots(done: sets.done, total: sets.total),
        ],
      );
    },
  );
}

String _doneText(({int done, int total}) sets) =>
    '${sets.done} of ${sets.total} done';

/// One dot for each set: filled is done, a ring is still to come.
// policy: allow-public-api part of a row of the running workout
class SetDots extends StatelessWidget {
  const SetDots({required this.done, required this.total, super.key});
  final int done;
  final int total;

  @override
  Widget build(BuildContext context) {
    final z = context.z;
    return ExcludeSemantics(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: _dotGap,
        children: [
          for (var i = 0; i < total; i++)
            Container(
              width: _dot,
              height: _dot,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: i < done ? z.ink : null,
                border: Border.all(
                  color: i < done ? z.ink : z.inkSoft,
                  width: _ring,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// The two lines that pick a row up. Arrow keys and screen reader actions
/// move it without dragging.
class MoveHandle extends StatelessWidget {
  const MoveHandle({
    required this.name,
    required this.onLift,
    required this.onDrag,
    required this.onDrop,
    required this.onStep,
    this.onDark = false,
    super.key,
  });
  final String name;
  final bool onDark;

  /// The finger is down at this global height.
  final ValueChanged<double> onLift;
  final ValueChanged<double> onDrag;
  final VoidCallback onDrop;

  /// One place up (-1) or down (1).
  final ValueChanged<int> onStep;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    button: true,
    label: 'Move $name',
    customSemanticsActions: {
      const CustomSemanticsAction(label: 'Move up'): () => onStep(-1),
      const CustomSemanticsAction(label: 'Move down'): () => onStep(1),
    },
    child: Focus(
      onKeyEvent: (node, event) {
        if (event is KeyUpEvent) return KeyEventResult.ignored;
        final step = switch (event.logicalKey) {
          LogicalKeyboardKey.arrowUp => -1,
          LogicalKeyboardKey.arrowDown => 1,
          _ => 0,
        };
        if (step == 0) return KeyEventResult.ignored;
        onStep(step);
        return KeyEventResult.handled;
      },
      child: Builder(
        builder: (context) => RawGestureDetector(
          // It takes the finger at once, before the window can.
          gestures: {
            EagerGestureRecognizer:
                GestureRecognizerFactoryWithHandlers<EagerGestureRecognizer>(
                  EagerGestureRecognizer.new,
                  (_) {},
                ),
          },
          child: Listener(
            behavior: HitTestBehavior.opaque,
            onPointerDown: (event) => onLift(event.position.dy),
            onPointerMove: (event) => onDrag(event.delta.dy),
            onPointerUp: (_) => onDrop(),
            onPointerCancel: (_) => onDrop(),
            child: CustomPaint(
              foregroundPainter: Focus.of(context).hasPrimaryFocus
                  ? ZFocusRing(
                      onDark ? context.z.onNight : context.z.ink,
                      ZSize.iconCorner,
                      inside: true,
                    )
                  : null,
              child: SizedBox.square(
                dimension: _handle,
                child: Center(
                  child: ZGlyph(
                    ZIcon.drag,
                    size: 22,
                    color: onDark ? context.z.onNightSoft : context.z.inkSoft,
                    stroke: 2.2,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// The last row of the list.
class AddExerciseRow extends StatelessWidget {
  const AddExerciseRow({required this.onTap, super.key});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ZTap(
    label: 'Add exercise',
    corner: ZSize.iconCorner,
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Row(
        spacing: 14,
        children: [
          SizedBox(
            width: _picture,
            child: Center(child: ZGlyph(ZIcon.add, color: context.z.ink)),
          ),
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                'Add exercise',
                style: ZText.name.copyWith(color: context.z.ink),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
