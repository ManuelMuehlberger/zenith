import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../domain/cover.dart';
import '../../theme/palettes.dart';
import '../../theme/zenith_tokens.dart';
import '../cover.dart';
import '../cover_paths.dart';
import 'cover_painting.dart';
import 'cover_photo.dart';

/// Before the first set appears, in milliseconds.
const _lead = 420.0;

/// Between the last set and the move into the card.
const _pause = 750.0;

/// The same pause when a gold piece is named in it.
const _goldPause = 1600.0;

/// The gold frame around an own picture.
const _goldFrame = 5.0;

/// How long one tile, arc, hill or petal takes to appear.
const _pop = 300.0;

const _shrinkCurve = Cubic(.2, .8, .2, 1);

/// The cover while it is built, on the reference screen of 390 × 844.
const _startSize = 270.0;
const _startCorner = 44.0;
const _startTop = 148 / 844;

/// The time between two sets (DESIGN 9.2).
double _gap(int sets) => (1500 / sets).clamp(55, 120).toDouble();

double _shrinkStart(int sets, {bool gold = false}) =>
    _lead + sets * _gap(sets) + (gold ? _goldPause : _pause);

/// The set whose piece is gold while the cover is built (CO7), both counted
/// from 0 among the exercises with sets.
typedef CoverGold = ({int exercise, int set});

/// The finish animation. It covers the screen with the colour of the workout,
/// builds the cover set by set and then moves it into [target]. A tap skips it,
/// with reduced motion it starts at the end.
///
/// It plays once. New values of [spec] or [target] do not start it again. After
/// [onDone] it shows the cover at [target] and lets touches through.
// policy: allow-public-api redesign contract
class CoverBuildAnimation extends StatefulWidget {
  const CoverBuildAnimation({
    required this.spec,
    required this.target,
    required this.onDone,
    this.card,
    this.onSet,
    this.gold,
    super.key,
  });
  final CoverSpec spec;
  final Rect target;
  final VoidCallback onDone;

  /// The card the background shrinks into. Without it the background fades.
  final Rect? card;

  /// Reports how many sets are shown, for numbers that count up beside it.
  final ValueChanged<int>? onSet;

  final CoverGold? gold;

  /// When the cover of [spec] starts to move into its card.
  static Duration shrinkStartOf(CoverSpec spec, {CoverGold? gold}) => Duration(
    milliseconds: _shrinkStart(
      math.max(1, PreparedCover.of(spec).art.sets),
      gold: gold != null,
    ).round(),
  );

  /// When the cover of [spec] is complete, before the pause.
  static Duration builtAfter(CoverSpec spec) {
    final sets = math.max(1, PreparedCover.of(spec).art.sets);
    return Duration(milliseconds: (_lead + sets * _gap(sets) + _pop).round());
  }

  @override
  State<CoverBuildAnimation> createState() => _CoverBuildAnimationState();
}

class _CoverBuildAnimationState extends State<CoverBuildAnimation>
    with SingleTickerProviderStateMixin {
  late final _sets = math.max(1, PreparedCover.of(widget.spec).art.sets);
  late final _controller = AnimationController(
    vsync: this,
    duration:
        CoverBuildAnimation.shrinkStartOf(widget.spec, gold: widget.gold) +
        ZMotion.coverShrink,
  );
  var _started = false;
  var _done = false;
  var _shown = 0;

  double get _time => _controller.value * _controller.duration!.inMilliseconds;

  void _report(int shown) {
    if (shown == _shown) return;
    _shown = shown;
    widget.onSet?.call(shown);
  }

  void _count() =>
      _report(((_time - _lead) / _gap(_sets)).floor().clamp(0, _sets));

  void _finish() {
    if (_done || !mounted) return;
    setState(() => _done = true);
    _controller.stop();
    _report(_sets);
    widget.onDone();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final calm = ZMotion.calm(context);
    if (calm && !_done) {
      // Not while building: the callbacks may change the page.
      _controller.stop();
      _done = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _report(_sets);
        widget.onDone();
      });
    } else if (!_started && !_done) {
      _controller
        ..addListener(_count)
        ..forward().whenComplete(_finish);
    }
    _started = true;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_done) {
      return IgnorePointer(
        child: Stack(
          children: [
            Positioned.fromRect(
              rect: widget.target,
              child: WorkoutCover(widget.spec, size: widget.target.width),
            ),
          ],
        ),
      );
    }
    return CoverPhotoBuilder(
      path: CoverFolder.pathOf(context, widget.spec.image),
      pixels: (_startSize * MediaQuery.devicePixelRatioOf(context)).ceil(),
      builder: (context, photo, isMissing) => _animated(photo, isMissing),
    );
  }

  Widget _animated(ui.Image? photo, bool isMissing) {
    return Semantics(
      button: true,
      label: 'Skip animation',
      onTap: _finish,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onTap: _finish,
        child: CustomPaint(
          size: Size.infinite,
          painter: _BuildPainter(
            animation: _controller,
            spec: widget.spec,
            cover: PreparedCover.of(widget.spec),
            mosaic: isMissing && widget.spec.style == CoverStyle.mosaic,
            hasPhoto: !isMissing,
            photo: photo,
            sets: _sets,
            target: widget.target,
            card: widget.card,
            gold: widget.gold,
            goldMark: context.z.goldMark,
            goldFrame: context.z.goldFrame,
            look: context.art.covers.looks[widget.spec.color.index],
            shadow: context.art.shadows.largeCover.single,
          ),
        ),
      ),
    );
  }
}

class _BuildPainter extends CustomPainter {
  _BuildPainter({
    required this.animation,
    required this.spec,
    required this.cover,
    required this.mosaic,
    required this.hasPhoto,
    required this.photo,
    required this.sets,
    required this.target,
    required this.card,
    required this.gold,
    required this.goldMark,
    required this.goldFrame,
    required this.look,
    required this.shadow,
  }) : super(repaint: animation);
  final CoverGold? gold;
  final Color goldMark;
  final Gradient goldFrame;

  /// The card whose colour fills the screen.
  final CoverLook look;
  final BoxShadow shadow;
  final AnimationController animation;
  final CoverSpec spec;
  final PreparedCover cover;
  final bool mosaic;

  /// An own picture takes the place of the drawn style.
  final bool hasPhoto;
  final ui.Image? photo;
  final int sets;
  final Rect target;
  final Rect? card;

  double _shrinkFrom() => _shrinkStart(sets, gold: gold != null);

  @override
  void paint(Canvas canvas, Size size) {
    final time = animation.value * animation.duration!.inMilliseconds;
    final moved = ((time - _shrinkFrom()) / ZMotion.coverShrink.inMilliseconds)
        .clamp(0.0, 1.0);
    final shrink = _shrinkCurve.transform(moved);
    _paintBackground(canvas, size, shrink);
    final side = math.min(
      _startSize,
      math.min(size.width - 60, size.height / 2),
    );
    final start = Rect.fromLTWH(
      (size.width - side) / 2,
      size.height * _startTop,
      side,
      side,
    );
    final rect = Rect.lerp(start, target, shrink)!;
    final corner = ui.lerpDouble(
      _startCorner,
      coverCorner(target.width),
      shrink,
    )!;
    paintCoverEdge(
      canvas,
      rect,
      corner,
      shadow: shadow,
      ring: CoverPalette.largeHairline,
    );
    // The gold goes while the cover moves into its card.
    final tint = 1 - shrink;
    if (hasPhoto) _paintFrame(canvas, rect, corner, time, tint);
    paintCoverSurface(
      canvas,
      rect,
      corner,
      // The empty places of a mosaic show while it is built. The other styles
      // are drawn for their own ground and would not be seen on any other.
      background: hasPhoto
          ? look.background
          : mosaic && moved == 0
          ? Color.alphaBlend(CoverPalette.emptyPlace, look.background)
          : cover.art.background,
      ghost: !hasPhoto && cover.art.ghost,
      content: (canvas) {
        if (!hasPhoto) return _paintSteps(canvas, time, tint);
        if (photo case final photo?) {
          paintCoverPhoto(canvas, photo, shown: _uncovered(time));
        }
      },
    );
  }

  /// A frame in the place of the gold piece, which a picture does not have.
  void _paintFrame(
    Canvas canvas,
    Rect rect,
    double corner,
    double time,
    double tint,
  ) {
    final gold = this.gold;
    if (gold == null || tint == 0) return;
    final before = cover.art.sets == 0 ? 0 : gold.set;
    final shown = ((time - _lead - before * _gap(sets)) / _pop).clamp(0.0, 1.0);
    final alpha = shown * tint;
    final inner = RRect.fromRectAndRadius(rect, Radius.circular(corner));
    final outer = inner.inflate(_goldFrame);
    final glow = ZShadows.goldGlow.single;
    canvas
      ..drawRRect(
        outer,
        Paint()
          ..color = goldMark.withValues(alpha: glow.color.a * alpha)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, glow.blurSigma * 2),
      )
      ..drawDRRect(
        outer,
        inner,
        Paint()
          ..shader = goldFrame.createShader(outer.outerRect)
          ..color = Color.fromRGBO(0, 0, 0, alpha),
      );
  }

  /// The part of an own picture that the sets up to [time] have uncovered.
  double _uncovered(double time) {
    if (cover.art.ghost) return 1;
    var shown = 0.0;
    for (var set = 0; set < sets; set++) {
      shown += ((time - _lead - set * _gap(sets)) / _pop).clamp(0.0, 1.0);
    }
    return shown / sets;
  }

  /// The colour of the card over the whole screen, which makes way for the
  /// page.
  void _paintBackground(Canvas canvas, Size size, double shrink) {
    final full = Offset.zero & size;
    final into = card;
    final rect = into == null ? full : Rect.lerp(full, into, shrink)!;
    final opacity = into == null
        ? 1 - shrink
        : 1 - const Interval(0.6, 1).transform(shrink);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        rect,
        Radius.circular(into == null ? 0 : ZSize.cardCorner * shrink),
      ),
      Paint()
        ..color = look.background.withValues(alpha: opacity)
        ..shader = look.gradient?.createShader(rect),
    );
  }

  late final Map<int, Color> _tints = switch (gold) {
    (:final exercise, :final set) => goldShapes(
      spec,
      exercise: exercise,
      set: set,
      gold: goldMark,
    ),
    null => const {},
  };

  void _paintSteps(Canvas canvas, double time, double tint) {
    for (final run in cover.runs) {
      final appears = _lead + cover.art.setOfStep(run.step) * _gap(sets);
      final progress = cover.art.ghost ? 1.0 : (time - appears) / _pop;
      void paintRun() => cover.paintRun(canvas, run, tints: _tints, tint: tint);
      if (progress >= 1) {
        paintRun();
      } else if (progress > 0 && cover.art.strands) {
        _paintDrawn(canvas, run.step, progress, paintRun);
      } else if (progress > 0) {
        _paintPopping(canvas, run.step, progress, paintRun);
      }
    }
  }

  /// A strand is drawn from left to right.
  void _paintDrawn(
    Canvas canvas,
    int step,
    double progress,
    VoidCallback paintRun,
  ) {
    // The bounds do not know the width of the strands.
    final around = cover.boundsOfStep(step).inflate(10);
    final eased = Curves.easeInOut.transform(progress);
    canvas
      ..save()
      ..clipRect(
        Rect.fromLTWH(
          around.left,
          around.top,
          around.width * eased,
          around.height,
        ),
      );
    paintRun();
    canvas.restore();
  }

  /// Grows from 0.3 past its size to 1.06 and settles, fading in on the way.
  void _paintPopping(
    Canvas canvas,
    int step,
    double progress,
    VoidCallback paintRun,
  ) {
    final growing = progress < 0.6;
    final eased = Curves.easeOut.transform(
      growing ? progress / 0.6 : (progress - 0.6) / 0.4,
    );
    final scale = growing ? 0.3 + 0.76 * eased : 1.06 - 0.06 * eased;
    final center = cover.boundsOfStep(step).center;
    canvas.saveLayer(
      null,
      Paint()
        ..color = cover.art.background.withValues(alpha: growing ? eased : 1),
    );
    canvas
      ..translate(center.dx, center.dy)
      ..scale(scale)
      ..translate(-center.dx, -center.dy);
    paintRun();
    canvas.restore();
  }

  @override
  bool shouldRepaint(_BuildPainter old) =>
      old.cover.key != cover.key ||
      old.gold != gold ||
      old.look != look ||
      old.shadow != shadow ||
      old.photo != photo ||
      old.hasPhoto != hasPhoto ||
      old.target != target ||
      old.card != card;
}
