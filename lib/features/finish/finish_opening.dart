import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/cover.dart';
import '../../theme/palettes.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/cover.dart';

/// Where the opening ends: the parts of the card on the page.
typedef OpeningKeys = ({
  GlobalKey card,
  GlobalKey cover,
  GlobalKey title,
  GlobalKey stats,
});

typedef _Targets = ({Rect card, Rect cover, Rect title, Rect stats});

/// The cover is built in the middle of the screen with the name and counters
/// under it, then everything moves into the card. It lies over the whole page
/// and measures the card there.
class FinishOpening extends StatefulWidget {
  const FinishOpening({
    required this.spec,
    required this.sets,
    required this.keys,
    required this.title,
    required this.stats,
    required this.onReveal,
    required this.onDone,
    this.gold,
    this.jump,
    super.key,
  });
  final CoverSpec spec;
  final CoverGold? gold;

  /// Takes the place of the name once the cover is complete.
  final Widget? jump;
  final int sets;
  final OpeningKeys keys;

  /// The name, [shrink] of the way into the card.
  final Widget Function(double shrink) title;

  /// The counters after [sets] sets. [moving] once the page shows.
  final Widget Function(int sets, {required bool moving}) stats;

  /// The cover starts to move into its card.
  final VoidCallback onReveal;

  /// The card can take over. [skipped] when a tap ended it early.
  final void Function({required bool skipped}) onDone;

  @override
  State<FinishOpening> createState() => _FinishOpeningState();
}

class _FinishOpeningState extends State<FinishOpening>
    with SingleTickerProviderStateMixin {
  /// The same curve as the cover takes.
  static const _curve = Cubic(.2, .8, .2, 1);

  late final _start = CoverBuildAnimation.shrinkStartOf(
    widget.spec,
    gold: widget.gold,
  );
  late final _built = CoverBuildAnimation.builtAfter(widget.spec);
  late final _time = AnimationController(
    vsync: this,
    duration: _start + ZMotion.coverShrink,
  )..addListener(_move);

  final _shrink = ValueNotifier(0.0);
  final _shown = ValueNotifier(0);
  final _naming = ValueNotifier(false);
  _Targets? _targets;
  Size? _screen;
  var _revealed = false;

  void _move() {
    final gone =
        _time.value * _time.duration!.inMicroseconds - _start.inMicroseconds;
    final moved = gone / ZMotion.coverShrink.inMicroseconds;
    _shrink.value = _curve.transform(moved.clamp(0.0, 1.0));
    _naming.value =
        widget.jump != null &&
        moved < 0 &&
        _time.value * _time.duration!.inMicroseconds >= _built.inMicroseconds;
    if (moved >= 0 && !_revealed) {
      _revealed = true;
      widget.onReveal();
    }
  }

  /// Again when the screen changes its size, for example when turned.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final screen = MediaQuery.sizeOf(context);
    if (screen == _screen) return;
    _screen = screen;
    WidgetsBinding.instance.addPostFrameCallback((_) => _measure());
  }

  Rect? _rectOf(GlobalKey key, Offset origin) {
    final box = key.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return null;
    return (box.localToGlobal(Offset.zero) - origin) & box.size;
  }

  void _measure() {
    if (!mounted) return;
    final origin = (context.findRenderObject()! as RenderBox).localToGlobal(
      Offset.zero,
    );
    final card = _rectOf(widget.keys.card, origin);
    final cover = _rectOf(widget.keys.cover, origin);
    final title = _rectOf(widget.keys.title, origin);
    final stats = _rectOf(widget.keys.stats, origin);
    if (card == null || cover == null || title == null || stats == null) {
      return;
    }
    final first = _targets == null;
    setState(
      () => _targets = (card: card, cover: cover, title: title, stats: stats),
    );
    // Starts in the same frame as the cover, which this build adds.
    if (first) _time.forward();
  }

  void _count(int sets) {
    // The workout is complete (MO4).
    if (sets == widget.sets && _shown.value != sets) {
      HapticFeedback.heavyImpact();
    }
    _shown.value = sets;
  }

  void _done() {
    final skipped = _time.value < 0.99;
    _time.stop();
    widget.onDone(skipped: skipped);
  }

  @override
  void dispose() {
    _time.dispose();
    _shrink.dispose();
    _shown.dispose();
    _naming.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final targets = _targets;
    final look = context.art.covers.looks[widget.spec.color.index];
    // Hides the page until it is measured.
    if (targets == null) {
      return DecoratedBox(
        decoration: BoxDecoration(
          color: look.background,
          gradient: look.gradient,
        ),
        child: const SizedBox.expand(),
      );
    }
    return Material(
      type: MaterialType.transparency,
      child: Stack(
        fit: StackFit.expand,
        children: [
          CoverBuildAnimation(
            spec: widget.spec,
            target: targets.cover,
            card: targets.card,
            gold: widget.gold,
            onSet: _count,
            onDone: _done,
          ),
          // A tap on the words skips too, and they are read on the page.
          IgnorePointer(child: ExcludeSemantics(child: _words(targets))),
        ],
      ),
    );
  }

  Widget _words(_Targets targets) => CustomMultiChildLayout(
    delegate: _Flight(_shrink, title: targets.title, stats: targets.stats),
    children: [
      LayoutId(
        id: _Part.title,
        child: ListenableBuilder(
          listenable: Listenable.merge([_shrink, _naming]),
          builder: (context, _) => AnimatedSwitcher(
            duration: ZMotion.note,
            // As wide as the box, so that the name stays at its left.
            layoutBuilder: (current, previous) => Stack(
              fit: StackFit.passthrough,
              children: [...previous, ?current],
            ),
            child: _naming.value ? widget.jump! : widget.title(_shrink.value),
          ),
        ),
      ),
      LayoutId(
        id: _Part.stats,
        child: ListenableBuilder(
          listenable: Listenable.merge([_shown, _shrink]),
          builder: (context, _) =>
              widget.stats(_shown.value, moving: _shrink.value > 0),
        ),
      ),
    ],
  );
}

/// The exercise of a great jump and how far it went, centred under the cover.
class JumpWords extends StatelessWidget {
  // policy: allow-public-api built by the page, shown by the opening
  const JumpWords({
    required this.exercise,
    required this.gain,
    required this.look,
    super.key,
  });
  final String exercise;
  final String gain;
  final CoverLook look;

  @override
  Widget build(BuildContext context) => Padding(
    // The box of the name reaches 20 further right than the cover.
    padding: const EdgeInsets.only(right: 20),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      spacing: 6,
      children: [
        Text(
          exercise,
          textAlign: TextAlign.center,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: ZText.title.copyWith(color: look.ink),
          textScaler: MediaQuery.textScalerOf(
            context,
          ).clamp(maxScaleFactor: 1.3),
        ),
        Text(
          gain,
          textAlign: TextAlign.center,
          style: ZText.small.copyWith(color: look.sub),
        ),
      ],
    ),
  );
}

enum _Part { title, stats }

/// The name and the counters, from under the large cover into the card.
class _Flight extends MultiChildLayoutDelegate {
  _Flight(this.shrink, {required this.title, required this.stats})
    : super(relayout: shrink);
  final ValueListenable<double> shrink;
  final Rect title;
  final Rect stats;

  /// The places on the reference screen of 390 × 844.
  static const _coverSize = 270.0;
  static const _coverTop = 148 / 844;
  static const _statsTop = 570 / 844;

  @override
  void performLayout(Size size) {
    final t = shrink.value;
    // As large as the cover is while it is built.
    final side = math.min(
      _coverSize,
      math.min(size.width - 60, size.height / 2),
    );
    final left = (size.width - side) / 2;
    final titleSize = layoutChild(
      _Part.title,
      BoxConstraints.tightFor(width: ui.lerpDouble(side + 20, title.width, t)),
    );
    final statsSize = layoutChild(
      _Part.stats,
      BoxConstraints.tightFor(width: ui.lerpDouble(side, stats.width, t)),
    );
    final titleTop = size.height * _coverTop + side + 28;
    // On the screen if there is room, but never over the name.
    final statsTop = math.max(
      titleTop + titleSize.height + 16,
      math.min(size.height * _statsTop, size.height - statsSize.height - 16),
    );
    positionChild(
      _Part.title,
      Offset.lerp(Offset(left, titleTop), title.topLeft, t)!,
    );
    positionChild(
      _Part.stats,
      Offset.lerp(Offset(left, statsTop), stats.topLeft, t)!,
    );
  }

  @override
  bool shouldRelayout(_Flight old) =>
      old.title != title || old.stats != stats || old.shrink != shrink;
}
