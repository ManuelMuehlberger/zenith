import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/stores.dart';
import '../features/running/keep_awake.dart';
import '../features/running/running_workout_page.dart';
import '../theme/zenith_tokens.dart';
import 'routes.dart';
import 'running_route.dart';

/// Lets the running workout be pulled up out of its bar, the other way round
/// than [RunningWorkoutRoute] is pulled down, with the same shape and the same
/// thresholds.
///
/// A new route cancels the finger that is down. So during the pull the page is
/// only shown above [child], and the route takes it over when the finger lets
/// go. The page is built as soon as the finger touches the bar, so that the
/// pull starts without a hitch. A pull that falls back leaves nothing behind.
class RunningPull extends StatefulWidget {
  const RunningPull({required this.session, required this.child, super.key});
  final SessionStore session;
  final Widget child;

  @override
  State<RunningPull> createState() => _RunningPullState();
}

class _RunningPullState extends State<RunningPull>
    with SingleTickerProviderStateMixin {
  /// Where the page is, 0 in the bar.
  late final _shown = AnimationController(vsync: this);

  /// The built page. Null while there is none.
  GlobalKey? _page;

  var _pulling = false;

  /// The system took the finger away.
  var _cancelled = false;

  /// How far up the finger went, where the page does not follow it.
  var _way = 0.0;

  bool get _onTop => ModalRoute.of(context)!.isCurrent;

  void _build() {
    if (_page == null) setState(() => _page = GlobalKey());
  }

  void _drop() {
    _pulling = false;
    _shown.value = 0;
    if (_page != null) setState(() => _page = null);
  }

  void touch() {
    _cancelled = false;
    if (!ZMotion.calm(context) && _onTop) _build();
  }

  /// The finger left. A tap has taken the page by the time this looks.
  void leave({required bool cancelled}) {
    if (cancelled) _cancelled = true;
    scheduleMicrotask(() {
      if (mounted && !_pulling && !_shown.isAnimating) _drop();
    });
  }

  void start() {
    if (!_onTop) return;
    _pulling = true;
    _way = 0;
    if (ZMotion.calm(context)) return;
    _shown.stop();
    _build();
    final leaving = RunningWorkoutRoute.catchLeaving();
    if (leaving > 0) _shown.value = leaving;
  }

  void update(double delta) {
    if (!_pulling) return;
    _way -= delta;
    if (ZMotion.calm(context)) return;
    _shown.value -= delta / RunningWorkoutRoute.travel(context);
  }

  /// [velocity] in pixels per second, down when positive.
  void end(double velocity) {
    if (!_pulling) return;
    _pulling = false;
    final share = ZMotion.calm(context)
        ? _way / RunningWorkoutRoute.travel(context)
        : _shown.value;
    final up =
        velocity < -RunningWorkoutRoute.flingVelocity ||
        velocity < RunningWorkoutRoute.flingVelocity &&
            share > RunningWorkoutRoute.minimiseShare;
    if (up && !_cancelled) {
      open();
    } else {
      _fall();
    }
  }

  void _fall() {
    if (_shown.value == 0) return _drop();
    // A pull or a tap that comes before the end stops this.
    unawaited(
      _shown
          .animateWith(
            RunningWorkoutRoute.settle(_shown.value, 0, ZMotion.card),
          )
          .then((_) {
            if (mounted) _drop();
          }),
    );
  }

  /// Opens the running workout from where it is now.
  void open() {
    // A second tap may come before the first one shows.
    if (!_onTop) return;
    final page = _page;
    final from = _shown.value;
    _drop();
    unawaited(Routes.runningWorkout(context, pageKey: page, from: from));
  }

  @override
  void didUpdateWidget(RunningPull old) {
    super.didUpdateWidget(old);
    // The bar is gone, and with it the finger on it.
    if (widget.session.current != null) return;
    _pulling = false;
    _shown.value = 0;
    _page = null;
  }

  @override
  void dispose() {
    _shown.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      widget.child,
      if (_page case final page?) _preview(context, page),
    ],
  );

  /// Only a picture: nothing on it can be touched, focused or read.
  Widget _preview(BuildContext context, GlobalKey page) {
    final backdrop = context.z.backdrop;
    return IgnorePointer(
      child: ExcludeSemantics(
        child: ExcludeFocus(
          child: Stack(
            fit: StackFit.expand,
            children: [
              AnimatedBuilder(
                animation: _shown,
                builder: (context, _) => ColoredBox(
                  // Like the barrier of a route.
                  color: backdrop.withValues(
                    alpha: backdrop.a * Curves.ease.transform(_shown.value),
                  ),
                ),
              ),
              RunningSheet(
                shown: _shown,
                session: widget.session,
                calm: false,
                child: HeroMode(
                  enabled: false,
                  child: AllowSleep(child: RunningWorkoutPage(key: page)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Makes the running bar, built by [builder] with its tap action, a handle to
/// pull the workout up with.
class RunningPullHandle extends StatelessWidget {
  const RunningPullHandle({required this.builder, super.key});
  final Widget Function(VoidCallback open) builder;

  @override
  Widget build(BuildContext context) {
    final pull = context.findAncestorStateOfType<_RunningPullState>()!;
    return Listener(
      onPointerDown: (_) => pull.touch(),
      onPointerUp: (_) => pull.leave(cancelled: false),
      onPointerCancel: (_) => pull.leave(cancelled: true),
      child: GestureDetector(
        // Screen readers tap the bar.
        excludeFromSemantics: true,
        // The page follows from the first pixel of the finger.
        dragStartBehavior: DragStartBehavior.down,
        onVerticalDragStart: (_) => pull.start(),
        onVerticalDragUpdate: (details) => pull.update(details.delta.dy),
        onVerticalDragEnd: (details) =>
            pull.end(details.velocity.pixelsPerSecond.dy),
        child: builder(pull.open),
      ),
    );
  }
}
