part of '../navigation.dart';

/// Sits on the tab bar while a workout runs, in one piece with it: [tint] at the
/// top fades into the colour of the tab bar. On the right it shows "Go" when
/// [restOver], which also turns it orange, else the [rest] left, else the
/// workout time [elapsed].
class ZRunningBar extends StatelessWidget {
  const ZRunningBar({
    required this.workoutName,
    required this.title,
    required this.subtitle,
    required this.cover,
    required this.tint,
    this.rest,
    this.restShare = 0,
    this.restOver = false,
    this.elapsed,
    required this.onTap,
    super.key,
  });
  final String workoutName;
  final String title;
  final String subtitle;

  /// 48 × 48.
  final Widget cover;

  /// The colour of the cover of the workout.
  final Color tint;
  final Duration? rest;

  /// How much of the line at the bottom is filled, 0 to 1. Shown while resting.
  final double restShare;
  final bool restOver;
  final Duration? elapsed;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final z = context.z;
    final resting = !restOver && rest != null;
    return Semantics(
      container: true,
      button: true,
      // Read once when the rest ends. The countdown itself is not read.
      liveRegion: restOver,
      label: 'Back to $workoutName',
      value: restOver ? 'Rest is over' : '$title, $subtitle',
      onTap: onTap,
      excludeSemantics: true,
      // It does not shrink, so that it stays on the tab bar.
      child: ZPress.still(
        onTap: onTap,
        builder: (focused, pressed) => CustomPaint(
          foregroundPainter: focused
              ? ZFocusRing(
                  restOver ? z.onAccent : z.ink,
                  ZSize.cardCorner,
                  inside: true,
                )
              : null,
          child: AnimatedContainer(
            duration: ZMotion.calm(context) ? Duration.zero : _fade,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              // Two colours also when orange, so that one fades into the other.
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: restOver ? [z.accent, z.accent] : [tint, z.card],
              ),
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(ZSize.cardCorner),
              ),
              // The one shadow of the piece it makes with the tab bar.
              boxShadow: context.art.shadows.runningBar,
            ),
            child: Stack(
              children: [
                _shade(context, pressed),
                _content(context),
                if (resting) _restLine(context),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static const _fade = Duration(milliseconds: 300);

  /// The line moves on from one second to the next.
  static const _tick = Duration(seconds: 1);

  /// Tints the card or the orange behind the content while pressed. On its own,
  /// so that it is quicker than the change to orange.
  Widget _shade(BuildContext context, bool pressed) => Positioned.fill(
    child: AnimatedOpacity(
      opacity: pressed ? 1 : 0,
      duration: ZMotion.calm(context) ? Duration.zero : ZMotion.press,
      child: ColoredBox(
        color: (restOver ? context.z.onAccent : context.z.ink).withValues(
          alpha: 0.08,
        ),
      ),
    ),
  );

  Widget _content(BuildContext context) {
    final z = context.z;
    final ink = restOver ? z.onAccent : z.ink;
    return Center(
      heightFactor: 1,
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          minHeight: ZSize.runningBar,
          maxWidth: ZSize.maxContentWidth,
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 8, 20, 8),
          child: Row(
            children: [
              cover,
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: ZText.label.copyWith(color: ink),
                    ),
                    Text(
                      subtitle,
                      style: ZText.small.copyWith(
                        color: restOver ? ink : z.inkSoft,
                      ),
                    ),
                  ],
                ),
              ),
              ?_clock(context),
            ],
          ),
        ),
      ),
    );
  }

  Widget? _clock(BuildContext context) {
    final z = context.z;
    final time = rest ?? elapsed;
    if (!restOver && time == null) return null;
    final style = restOver
        ? ZText.heading.copyWith(color: z.onAccent)
        : rest != null
        ? ZText.title.copyWith(color: context.art.running.restInk)
        : ZText.name.copyWith(color: z.ink);
    return Padding(
      padding: const EdgeInsets.only(left: 12),
      child: Text(
        restOver ? 'Go' : clockText(time!),
        softWrap: false,
        textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3),
        style: style.copyWith(
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }

  Widget _restLine(BuildContext context) => Positioned(
    left: 20,
    right: 20,
    bottom: 0,
    child: ClipRRect(
      borderRadius: const BorderRadius.all(Radius.circular(2)),
      child: ColoredBox(
        color: context.z.line,
        child: AnimatedFractionallySizedBox(
          duration: ZMotion.calm(context) ? Duration.zero : _tick,
          alignment: Alignment.centerLeft,
          widthFactor: restShare.clamp(0, 1),
          child: SizedBox(
            height: 4,
            child: ColoredBox(color: context.z.accent),
          ),
        ),
      ),
    ),
  );
}
