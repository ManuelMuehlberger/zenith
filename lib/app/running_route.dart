import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/stores.dart';
import '../theme/zenith_theme.dart';
import '../theme/zenith_tokens.dart';
import 'minimise_drag.dart';

/// Marks the running bar, out of which the running workout comes up.
class RunningBarAnchor extends StatefulWidget {
  const RunningBarAnchor({required this.child, super.key});
  final Widget child;

  static final _anchors = <_RunningBarAnchorState>[];

  /// Where the bar is on the screen. Null while there is none laid out.
  static Rect? get rect {
    for (final anchor in _anchors.reversed) {
      final box = anchor.context.findRenderObject();
      if (box is RenderBox && box.attached && box.hasSize) {
        return box.localToGlobal(Offset.zero) & box.size;
      }
    }
    return null;
  }

  @override
  State<RunningBarAnchor> createState() => _RunningBarAnchorState();
}

class _RunningBarAnchorState extends State<RunningBarAnchor> {
  @override
  void initState() {
    super.initState();
    RunningBarAnchor._anchors.add(this);
  }

  @override
  void dispose() {
    RunningBarAnchor._anchors.remove(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// The page of the running workout. It comes up out of the running bar and
/// goes back down into it, and it follows a finger that pulls it down. The
/// value of the route's animation is where the page is, so that the finger and
/// the page stay together.
class RunningWorkoutRoute extends PageRoute<void> implements MinimiseDrag {
  RunningWorkoutRoute({
    required this.session,
    required this.calm,
    required this.backdrop,
    required this.page,
  });
  final SessionStore session;

  /// Less motion was asked for when the page was opened.
  final bool calm;
  final Color backdrop;
  final Widget page;

  /// A fling faster than this decides, in pixels per second.
  static const flingVelocity = 700.0;

  /// The share of the way to the bar from which a slow pull minimises.
  static const minimiseShare = 0.25;

  /// How far the system back gesture previews the way down.
  static const _preview = 0.25;

  /// The status bar's room above the header shrinks to this on the way down.
  static const _headroom = 8.0;

  /// A value of 0 would end the route while the finger is still down.
  static const _least = 0.001;

  var _pulling = false;
  var _gesture = false;

  @override
  Duration get transitionDuration => calm ? ZMotion.press : ZMotion.card;
  @override
  Color? get barrierColor => calm ? null : backdrop;
  @override
  String? get barrierLabel => null;
  @override
  bool get maintainState => true;

  @override
  Simulation createSimulation({required bool forward}) =>
      _settle(forward ? 1 : 0);

  _Settle _settle(double to) {
    final from = controller!.value;
    final whole = transitionDuration.inMicroseconds;
    final shortest = ZMotion.press.inMicroseconds;
    return _Settle(
      from: from,
      to: to,
      seconds:
          (whole * (to - from).abs()).clamp(shortest, whole) /
          Duration.microsecondsPerSecond,
    );
  }

  @override
  bool startDrag() {
    if (_pulling || !isCurrent || !popGestureEnabled) return false;
    _pulling = _gesture = true;
    navigator!.didStartUserGesture();
    return true;
  }

  @override
  bool updateDrag(double delta) {
    if (!_pulling || !isCurrent) return false;
    final context = navigator!.context;
    final travel = _bar(context).top - _rise(context);
    controller!.value = (controller!.value - delta / travel).clamp(_least, 1);
    return controller!.value < 1;
  }

  @override
  void endDrag(double velocity) {
    final down =
        velocity > flingVelocity ||
        velocity > -flingVelocity &&
            1 - (controller?.value ?? 1) > minimiseShare;
    _release(minimise: down);
  }

  void _release({required bool minimise}) {
    if (!_pulling) return;
    _pulling = false;
    if (!isCurrent) {
      _endGesture();
      return;
    }
    if (minimise) {
      navigator!.pop();
    } else if (controller!.value < 1) {
      controller!.animateWith(_settle(1));
    }
    if (!(controller?.isAnimating ?? false)) {
      _endGesture();
      return;
    }
    final moving = controller!;
    void stop(AnimationStatus status) {
      moving.removeStatusListener(stop);
      _endGesture();
    }

    moving.addStatusListener(stop);
  }

  void _endGesture() {
    if (!_gesture) return;
    _gesture = false;
    navigator?.didStopUserGesture();
  }

  @override
  void dispose() {
    _endGesture();
    super.dispose();
  }

  // Android's back gesture, see [_BackGesture].

  @override
  void handleStartBackGesture({double progress = 0.0}) => startDrag();

  @override
  void handleUpdateBackGestureProgress({required double progress}) {
    if (_pulling && isCurrent) controller!.value = 1 - progress * _preview;
  }

  @override
  void handleCommitBackGesture() => _release(minimise: true);

  @override
  void handleCancelBackGesture() => _release(minimise: false);

  /// How far the cut moves down into the page, over its empty top.
  double _rise(BuildContext context) =>
      (MediaQuery.paddingOf(context).top - _headroom).clamp(0, double.infinity);

  /// The bar, or the place above the tab bar where it would be.
  Rect _bar(BuildContext context) {
    final measured = RunningBarAnchor.rect;
    if (measured != null) return measured;
    final size = MediaQuery.sizeOf(context);
    final bottom =
        size.height - ZSize.tabBar - MediaQuery.paddingOf(context).bottom;
    return Rect.fromLTRB(0, bottom - ZSize.runningBar, size.width, bottom);
  }

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) => MinimiseDragScope(
    drag: this,
    child: _BackGesture(
      route: this,
      child: Semantics(
        scopesRoute: true,
        explicitChildNodes: true,
        child: GestureDetector(
          behavior: HitTestBehavior.translucent,
          excludeFromSemantics: true,
          onVerticalDragStart: (_) => startDrag(),
          onVerticalDragUpdate: (details) => updateDrag(details.delta.dy),
          onVerticalDragEnd: (details) =>
              endDrag(details.velocity.pixelsPerSecond.dy),
          onVerticalDragCancel: () => endDrag(0),
          child: page,
        ),
      ),
    ),
  );

  /// The same widgets for every way in and out, so that the page keeps its
  /// state.
  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => AnimatedBuilder(
    animation: animation,
    child: child,
    builder: (context, child) {
      final shown = animation.value;
      final size = MediaQuery.sizeOf(context);
      var offset = Offset.zero;
      var opacity = shown;
      var cut = Rect.fromLTRB(0, 0, size.width, size.height);
      var corner = 0.0;
      if (calm || ZMotion.calm(context)) {
        // Only fades.
      } else if (session.current == null) {
        // Finished or discarded: there is no bar to go into, it leaves as
        // other pages do.
        offset = Offset(ZPageTransitionsBuilder.distance * (1 - shown), 0);
      } else {
        final bar = _bar(context);
        final rise = _rise(context);
        offset = Offset(0, (bar.top - rise) * (1 - shown));
        // The tab bar is covered in the last quarter of the way only.
        final below = (shown * 4 - 3).clamp(0, 1);
        cut = Rect.fromLTRB(
          0,
          rise * ((1 - shown) * 6).clamp(0, 1),
          size.width,
          bar.bottom + (size.height - bar.bottom) * below - offset.dy,
        );
        // Fades out over the bar, which shows through at the end.
        opacity = shown * 4;
        corner = ZSize.cardCorner * ((1 - shown) * 8).clamp(0, 1);
      }
      return Transform.translate(
        offset: offset,
        child: Opacity(
          opacity: opacity.clamp(0, 1),
          child: ClipRRect(
            clipper: _Cut(cut: cut, corner: corner),
            child: child,
          ),
        ),
      );
    },
  );
}

/// Cuts the page to the part that is shown, with round corners on top, so that
/// it has the shape of the bar when it reaches it.
class _Cut extends CustomClipper<RRect> {
  const _Cut({required this.cut, required this.corner});
  final Rect cut;
  final double corner;

  @override
  RRect getClip(Size size) => RRect.fromRectAndCorners(
    cut,
    topLeft: Radius.circular(corner),
    topRight: Radius.circular(corner),
  );

  @override
  bool shouldReclip(_Cut old) => cut != old.cut || corner != old.corner;
}

/// From [from] to [to] in [seconds], fast at first and soft at the end.
class _Settle extends Simulation {
  _Settle({required this.from, required this.to, required this.seconds});
  final double from;
  final double to;
  final double seconds;

  @override
  double x(double time) =>
      from +
      (to - from) * ZMotion.settle.transform((time / seconds).clamp(0, 1));

  @override
  double dx(double time) => isDone(time) ? 0 : (to - from) / seconds;

  @override
  bool isDone(double time) => time >= seconds;
}

/// Android's predictive back gesture: the page starts on its way down under
/// the thumb, and goes on into the bar when the gesture is finished. The back
/// button is left to the navigator.
class _BackGesture extends StatefulWidget {
  const _BackGesture({required this.route, required this.child});
  final RunningWorkoutRoute route;
  final Widget child;

  @override
  State<_BackGesture> createState() => _BackGestureState();
}

class _BackGestureState extends State<_BackGesture>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  bool handleStartBackGesture(PredictiveBackEvent backEvent) =>
      !backEvent.isButtonEvent &&
      !widget.route.calm &&
      widget.route.startDrag();

  @override
  void handleUpdateBackGestureProgress(PredictiveBackEvent backEvent) => widget
      .route
      .handleUpdateBackGestureProgress(progress: backEvent.progress);

  @override
  void handleCommitBackGesture() => widget.route.handleCommitBackGesture();

  @override
  void handleCancelBackGesture() => widget.route.handleCancelBackGesture();

  @override
  Widget build(BuildContext context) => widget.child;
}
