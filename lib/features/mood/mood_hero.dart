import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../domain/mood.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/icons.dart';
import '../../ui/mood_mouths.dart';
import '../../ui/press.dart';
import '../../ui/surfaces.dart';
import 'mood_art.dart';
import 'mood_gestures.dart';
import 'mood_layout.dart';
import 'mood_legend.dart';
import 'mood_texts.dart';
import 'mood_view.dart';

/// The orange card: headline, the mouths along time and the five moods with
/// their counts.
class MoodHero extends StatefulWidget {
  const MoodHero({
    required this.moods,
    required this.span,
    required this.view,
    super.key,
  });

  /// All rated workouts, oldest first.
  final List<MoodEntry> moods;
  final MoodSpan span;
  final MoodView view;

  @override
  State<MoodHero> createState() => _MoodHeroState();
}

class _MoodHeroState extends State<MoodHero>
    with SingleTickerProviderStateMixin {
  late final _motion = AnimationController(
    vsync: this,
    duration: MoodMotion.arrive,
  );

  /// Where the mouths come from and go to.
  List<Mouth>? _from;
  List<Mouth> _to = const [];
  MoodLayout? _layout;
  (Object, Object?, Object?, double)? _shown;
  var _arriving = true;
  Animation<double>? _route;

  /// False while only the dimming changes, so the line stays.
  var _moves = true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (ZMotion.calm(context)) {
      _motion.value = 1;
      _arriving = false;
    } else if (_arriving && _route == null) {
      _waitForPage();
    }
  }

  /// The mouths start to fly once the page is there.
  void _waitForPage() {
    final route = ModalRoute.of(context)?.animation;
    if (route == null || route.isCompleted) return _start();
    _route = route..addStatusListener(_onRoute);
  }

  void _onRoute(AnimationStatus status) {
    if (status != AnimationStatus.completed) return;
    _route?.removeStatusListener(_onRoute);
    _start();
  }

  void _start() => unawaited(_motion.forward(from: 0));

  @override
  void dispose() {
    _route?.removeStatusListener(_onRoute);
    _motion.dispose();
    super.dispose();
  }

  List<Mouth> get _current => movedMouths(_from ?? _to, _to, _motion.value);

  /// Sets the goal of the mouths, and sets them off when it changed.
  void _aim(double width) {
    final view = widget.view;
    final span = widget.span;
    final key = (span.frame, view.pick?.from, view.only, width);
    final pickedTo = view.pick?.to;
    final lit = pickedMoods(widget.moods, span, view).toSet();
    final layout = floatLayout(span, widget.moods, width);
    final target = [
      for (final (i, mouth) in layout.mouths.indexed)
        mouth.opacity == 0 ||
                (lit.contains(i) &&
                    (view.only == null || view.only == mouth.mood))
            ? mouth
            : mouth.faded(0.22),
    ];
    final old = _shown;
    _layout = layout;
    _shown = (key.$1, (key.$2, pickedTo), key.$3, key.$4);
    if (old == null) {
      _from = wovenMouths([for (final m in widget.moods) m.mood], width);
      _to = target;
      return;
    }
    if (old == _shown) {
      _to = target;
      return;
    }
    _from = _current;
    _to = target;
    _moves = old.$1 != key.$1 || old.$4 != width;
    _arriving = false;
    if (ZMotion.calm(context)) {
      _motion.value = 1;
      return;
    }
    _motion.duration = _moves
        ? MoodMotion.timeframe
        : view.only != null || view.pick?.change != null
        ? MoodMotion.filter
        : MoodMotion.pick;
    unawaited(_motion.forward(from: 0));
  }

  @override
  Widget build(BuildContext context) => ZCard(
    surface: ZSurface.orange,
    padding: EdgeInsets.zero,
    child: LayoutBuilder(
      builder: (context, constraints) {
        _aim(constraints.maxWidth);
        return AnimatedBuilder(
          animation: _motion,
          builder: (context, _) => Stack(
            children: [
              _content(context, constraints.maxWidth),
              if (widget.view.picked)
                Positioned(top: 12, right: 10, child: _close(context)),
            ],
          ),
        );
      },
    ),
  );

  Widget _content(BuildContext context, double width) {
    final t = _motion.value;
    final arriving = _arriving && !ZMotion.calm(context);
    final words = arriving ? (t * 2.5 - 1.5).clamp(0.0, 1.0) : 1.0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Opacity(opacity: words, child: _headline(context)),
        _picture(context, width, arriving ? words : null),
        Opacity(
          opacity: words,
          child: MoodLegend(
            moods: [
              for (final i in pickedMoods(
                widget.moods,
                widget.span,
                widget.view,
              ))
                widget.moods[i].mood,
            ],
            only: widget.view.only,
            onTap: widget.view.toggle,
          ),
        ),
        const SizedBox(height: 10),
      ],
    );
  }

  Widget _headline(BuildContext context) {
    final head = moodHeadline(widget.moods, widget.span, widget.view);
    final long = head.title.length > (widget.view.picked ? 12 : 17);
    return Semantics(
      liveRegion: true,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: moodArtTop),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 18, 62, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                head.title,
                style: long ? ZText.title : ZText.total,
                textScaler: MediaQuery.textScalerOf(
                  context,
                ).clamp(maxScaleFactor: 1.3),
              ),
              const SizedBox(height: 4),
              Text(head.note, style: ZText.small),
            ],
          ),
        ),
      ),
    );
  }

  /// The line under the mouths fades in once they have moved.
  Widget _picture(BuildContext context, double width, double? arriving) {
    final t = _motion.value;
    final under = arriving ?? (_moves ? (t * 3 - 2).clamp(0.0, 1.0) : 1.0);
    final layout = _layout!;
    final painter = MoodArtPainter(
      mouths: _current,
      layout: layout,
      span: widget.span,
      under: under,
      scaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3),
      ink: context.z.ink,
    );
    return MoodGestures(
      layout: layout,
      view: widget.view,
      enabled: widget.moods.length > 1,
      label: _describe(),
      child: CustomPaint(size: Size(width, moodArtHeight), painter: painter),
    );
  }

  String _describe() {
    final head = moodHeadline(widget.moods, widget.span, widget.view);
    return 'Mood over time, ${head.title}, ${head.note}';
  }

  Widget _close(BuildContext context) => ZTap(
    label: 'Clear',
    corner: ZSize.headerButton / 2,
    onTap: widget.view.clear,
    child: Container(
      width: ZSize.headerButton,
      height: ZSize.headerButton,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: context.z.selected,
        shape: BoxShape.circle,
      ),
      child: ZGlyph(ZIcon.close, color: context.z.onSelected),
    ),
  );
}
