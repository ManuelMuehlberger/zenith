import 'package:material_ui/material_ui.dart';

import '../../domain/exercise.dart';
import '../../domain/session.dart';
import '../../domain/set_kind.dart';
import '../../domain/stores.dart';
import '../../domain/wording.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/icons.dart';
import '../../ui/press.dart';
import '../../ui/second_ticker.dart';
import 'card_shell.dart';

const _height = 44.0;
const _corner = _height / 2;
const _circle = 32.0;

/// The way back to the next exercise, in the header in place of the name of the
/// workout. With [rest] the exercise has the break.
class WayBack extends StatelessWidget {
  const WayBack({
    required this.exercise,
    required this.up,
    required this.now,
    required this.onTap,
    this.rest,
    super.key,
  });
  final SessionExercise exercise;

  /// Whether the exercise is above the one in the window.
  final bool up;
  final Clock now;
  final VoidCallback onTap;
  final RestTimer? rest;

  @override
  Widget build(BuildContext context) {
    final z = context.z;
    final kinds = exercise.kinds;
    final set = exercise.sets.indexWhere((s) => s.logged == null);
    final seconds = exercise.sets[set].planned.seconds;
    final place = exercise.exercise.kind != ExerciseKind.cardio
        ? setPlace(kinds, set)
        : seconds > 0
        ? hoursText((seconds / 60).round())
        : 'Cardio';
    final name = exercise.exercise.name;
    // Two lines must fit in the height of Finish.
    final scaler = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3);
    Widget second(String text) => FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Text(
        text,
        textScaler: scaler,
        style: ZText.tiny.copyWith(
          height: 1.2,
          color: z.onNight,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
    return ZTap(
      label: 'Back to $name, ${place.toLowerCase()}',
      corner: _corner,
      onTap: onTap,
      child: SizedBox(
        height: ZSize.headerButton,
        child: Center(
          child: ClipRRect(
            borderRadius: const BorderRadius.all(Radius.circular(_corner)),
            child: ColoredBox(
              color: z.training,
              child: Stack(
                children: [
                  if (rest case final rest?)
                    Positioned.fill(
                      child: RestFill(rest: rest, now: now),
                    ),
                  ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: _height),
                    child: Padding(
                      padding: const EdgeInsets.only(left: 6, right: 14),
                      child: Row(
                        spacing: 9,
                        children: [
                          Container(
                            width: _circle,
                            height: _circle,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: z.accent,
                              shape: BoxShape.circle,
                            ),
                            child: ZGlyph(
                              up ? ZIcon.arrowUp : ZIcon.arrowDown,
                              size: 20,
                              stroke: 2.6,
                              color: z.onAccent,
                            ),
                          ),
                          Expanded(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Text(
                                  name,
                                  maxLines: 1,
                                  softWrap: false,
                                  overflow: TextOverflow.ellipsis,
                                  textScaler: scaler,
                                  style: ZText.smallStrong.copyWith(
                                    fontVariations: ZText.label.fontVariations,
                                    height: 1.15,
                                    color: z.onNight,
                                  ),
                                ),
                                if (rest case final rest?)
                                  SecondTicker(
                                    anchor: rest.endsAt,
                                    now: now,
                                    builder: (context) => second(
                                      '${_left(rest)}, '
                                      'then ${setWords(kinds, set)}',
                                    ),
                                  )
                                else
                                  second(place),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Rounded up like the time on the card.
  String _left(RestTimer rest) {
    final left = rest.endsAt.difference(now()).inMicroseconds;
    final seconds = (left / Duration.microsecondsPerSecond).ceil();
    return clockText(Duration(seconds: seconds < 0 ? 0 : seconds));
  }
}

/// Fades its child in when it comes, and grows it from [from] unless the phone
/// asks for less motion.
class Arrive extends StatefulWidget {
  const Arrive({
    required this.child,
    required this.from,
    required this.duration,
    required this.curve,
    this.animate = true,
    this.alignment = Alignment.center,
    this.origin,
    super.key,
  });
  final Widget child;

  /// The scale it starts with.
  final Offset from;
  final Duration duration;
  final Curve curve;

  /// False shows it at once.
  final bool animate;
  final Alignment alignment;
  final Offset? origin;

  @override
  State<Arrive> createState() => _ArriveState();
}

class _ArriveState extends State<Arrive> with SingleTickerProviderStateMixin {
  /// It keeps its time with less motion, where it only fades.
  late final _controller = AnimationController(
    vsync: this,
    duration: widget.duration,
    animationBehavior: AnimationBehavior.preserve,
    value: widget.animate ? 0 : 1,
  );
  late final _way = CurvedAnimation(parent: _controller, curve: widget.curve);

  @override
  void initState() {
    super.initState();
    _controller.forward();
  }

  @override
  void dispose() {
    _way.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final calm = ZMotion.calm(context);
    return AnimatedBuilder(
      animation: _way,
      builder: (context, child) => Opacity(
        opacity: _way.value.clamp(0, 1),
        child: Transform(
          alignment: widget.alignment,
          origin: widget.origin,
          transform: calm
              ? Matrix4.identity()
              : Matrix4.diagonal3Values(
                  widget.from.dx + (1 - widget.from.dx) * _way.value,
                  widget.from.dy + (1 - widget.from.dy) * _way.value,
                  1,
                ),
          child: child,
        ),
      ),
      child: widget.child,
    );
  }
}
