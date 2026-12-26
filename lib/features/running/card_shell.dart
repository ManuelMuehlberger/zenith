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

  /// The running rest.
  final Widget? fill;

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
          boxShadow: [
            BoxShadow(
              color: context.z.ink.withValues(alpha: 0.25),
              offset: const Offset(0, 8),
              blurRadius: 22,
            ),
          ],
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
    final button = faces[shown].button;
    return Offstage(
      offstage: folded > 0.42,
      child: Opacity(
        opacity: (1 - 2.4 * folded).clamp(0, 1),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (fill case final fill?)
              Positioned(
                left: 0,
                right: 0,
                top: faces[shown].fill == null ? 0 : null,
                bottom: 0,
                height: faces[shown].fill,
                child: fill,
              ),
            for (var i = 0; i < faces.length; i++)
              if (places.showsFace(i)) _face(i),
            if (button != null)
              Positioned(
                left: cardPad,
                right: cardPad,
                bottom: cardPad,
                child: button,
              ),
          ],
        ),
      ),
    );
  }

  /// Only the face in the window can be touched and read.
  Widget _face(int i) {
    final away = i != shown;
    return Positioned(
      key: ValueKey(i),
      left: 0,
      right: 0,
      top: 0,
      height: height,
      child: Transform.translate(
        offset: Offset(0, places.faceShift(i)),
        child: IgnorePointer(
          ignoring: away,
          child: ExcludeFocus(
            excluding: away,
            child: ExcludeSemantics(
              excluding: away,
              child: FaceView(face: faces[i], scroll: scrolls[i]),
            ),
          ),
        ),
      ),
    );
  }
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
            colorFilter: _onDark(z),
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

  /// Turns the light square with its ink drawing into a dark one with a white
  /// drawing.
  ColorFilter _onDark(ZColors z) {
    double slope(double light, double ink, double toLight, double toInk) =>
        (toLight - toInk) / (light - ink);
    final r = slope(z.page.r, z.ink.r, z.trainingRaised.r, z.onNight.r);
    final g = slope(z.page.g, z.ink.g, z.trainingRaised.g, z.onNight.g);
    final b = slope(z.page.b, z.ink.b, z.trainingRaised.b, z.onNight.b);
    return ColorFilter.matrix([
      r, 0, 0, 0, (z.onNight.r - r * z.ink.r) * 255, //
      0, g, 0, 0, (z.onNight.g - g * z.ink.g) * 255, //
      0, 0, b, 0, (z.onNight.b - b * z.ink.b) * 255, //
      0, 0, 0, 1, 0,
    ]);
  }
}
