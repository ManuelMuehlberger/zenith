import 'package:material_ui/material_ui.dart';

import '../../domain/session.dart';
import '../../domain/stores.dart';
import '../../theme/palettes.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/second_ticker.dart';
import 'card_face.dart';
import 'card_sizes.dart';
import 'window_places.dart';
import 'workout_row.dart';

/// The dark orange that runs out with the rest.

const cardCorner = 28.0;

/// The share of the way at each end on which the button does not move.
const _settle = 0.15;

/// The one dark card. The faces of the exercises roll through it, the button of
/// the one in the window stays at its bottom. While an exercise is moved it
/// folds into a row.
class CardShell extends StatelessWidget {
  const CardShell({
    required this.places,
    required this.height,
    required this.folded,
    required this.faces,
    required this.scrolls,
    required this.shown,
    required this.row,
    this.fill,
    super.key,
  });
  final WindowPlaces places;
  final double height;

  /// 0 as a card, 1 as a row of the list.
  final double folded;

  /// The faces by exercise, and the one after the last one.
  final List<CardFace> faces;
  final List<ScrollController> scrolls;

  /// The face in the window.
  final int shown;

  /// What the card shows as a row.
  final Widget row;

  /// The running rest and the face it belongs to, with which it rolls.
  final ({int face, Widget child})? fill;

  @override
  Widget build(BuildContext context) {
    final corner = BorderRadius.all(
      Radius.circular(
        cardCorner + (ZSize.trainingCorner - cardCorner) * folded,
      ),
    );
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: 'Current exercise',
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: context.z.training,
          borderRadius: corner,
          boxShadow: context.art.shadows.openCard,
        ),
        child: ClipRRect(
          borderRadius: corner,
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (folded < 1) _open(),
              if (folded > 0.5)
                Opacity(opacity: (2 * folded - 1).clamp(0, 1), child: row),
            ],
          ),
        ),
      ),
    );
  }

  Widget _open() {
    final seen = [
      for (var i = 0; i < faces.length; i++)
        if (places.showsFace(i)) i,
    ];
    return Offstage(
      offstage: folded > 0.42,
      child: Opacity(
        opacity: (1 - 2.4 * folded).clamp(0, 1),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (fill case final fill? when seen.contains(fill.face))
              _filling(fill.face, fill.child),
            for (final i in seen) _face(i),
            ..._buttons(seen),
          ],
        ),
      ),
    );
  }

  Widget _filling(int i, Widget child) {
    final only = faces[i].fill;
    return Positioned(
      left: 0,
      right: 0,
      top: only == null ? 0 : null,
      bottom: 0,
      height: only,
      child: Transform.translate(offset: Offset(0, _shift(i)), child: child),
    );
  }

  /// How far the filling and the button of exercise [i] are moved. They stand
  /// from [_settle] of the way on, as a finger that rests holds the list a bit
  /// off its place.
  double _shift(int i) {
    final away = i - places.index;
    final way = ((away.abs() - _settle) / (1 - 2 * _settle)).clamp(0.0, 1.0);
    return away.sign * way * places.cardHeight;
  }

  /// Between two exercises with the same kind of button it stands still and
  /// changes half way. Another kind rolls with its exercise, so that "Skip" is
  /// never seen on an exercise without a break.
  List<Widget> _buttons(List<int> seen) {
    final kinds = {for (final i in seen) faces[i].button.runtimeType};
    final stands = kinds.length == 1;
    final near = places.index.round();
    return [
      for (final i in seen)
        if (faces[i].button case final button? when !stands || i == near)
          Positioned(
            key: ValueKey(('button', i)),
            left: cardPad,
            right: cardPad,
            bottom: cardPad,
            child: Transform.translate(
              offset: Offset(0, stands ? 0 : _shift(i)),
              child: _reach(i, button),
            ),
          ),
    ];
  }

  /// Only what belongs to the exercise in the window can be touched and read.
  Widget _reach(int i, Widget child) {
    final away = i != shown;
    return IgnorePointer(
      ignoring: away,
      child: ExcludeFocus(
        excluding: away,
        child: ExcludeSemantics(excluding: away, child: child),
      ),
    );
  }

  Widget _face(int i) => Positioned(
    key: ValueKey(i),
    left: 0,
    right: 0,
    top: 0,
    height: height,
    child: Transform.translate(
      offset: Offset(0, places.faceShift(i)),
      child: _reach(i, FaceView(face: faces[i], scroll: scrolls[i])),
    ),
  );
}

/// The filling of the card during a break. It shrinks from right to left.
class RestFill extends StatelessWidget {
  const RestFill({required this.rest, required this.now, super.key});
  final RestTimer rest;
  final Clock now;

  @override
  Widget build(BuildContext context) => SecondTicker(
    anchor: rest.endsAt,
    now: now,
    builder: (context) {
      final whole = rest.endsAt.difference(rest.startedAt).inMicroseconds;
      final left = rest.endsAt.difference(now()).inMicroseconds;
      return FractionallySizedBox(
        alignment: Alignment.centerLeft,
        widthFactor: whole <= 0 ? 0 : (left / whole).clamp(0, 1),
        child: const ColoredBox(color: RunningPalette.restFill),
      );
    },
  );
}

/// The current exercise as a dark row, while all are a list.
class CurrentRow extends StatelessWidget {
  const CurrentRow({required this.exercise, required this.second, super.key});
  final SessionExercise exercise;
  final String second;

  @override
  Widget build(BuildContext context) {
    final z = context.z;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Row(
        spacing: 14,
        children: [
          ColorFiltered(
            colorFilter: onDarkPicture(z),
            child: RowPicture(exercise: exercise, done: false),
          ),
          Expanded(
            child: RowTexts(
              name: exercise.exercise.name,
              second: second,
              color: z.onNight,
              soft: z.onNightSoft,
            ),
          ),
        ],
      ),
    );
  }
}
