part of '../controls.dart';

/// main: the one main button. second: beside or below it. training: orange,
/// only while a workout runs. quiet: no fill. dashed: nothing there yet.
enum ZButtonKind { main, second, training, quiet, dashed }

/// 56 high, dashed 60. With [onPressed] null, [label] says what is missing.
/// [onColor] is for a button on a coloured card, [onDark] for one on dark. A
/// main button with both stays black, with a light edge.
class ZButton extends StatelessWidget {
  const ZButton(
    this.label, {
    required this.onPressed,
    this.kind = ZButtonKind.main,
    this.icon,
    this.onColor = false,
    this.onOrange = false,
    this.onDark = false,
    this.danger = false,
    super.key,
  });
  final String label;
  final VoidCallback? onPressed;
  final ZButtonKind kind;
  final ZIcon? icon;
  final bool onColor;

  /// On an orange card, where buttons are black and white in both appearances.
  final bool onOrange;
  final bool onDark;
  final bool danger;

  static const double _corner = 28;
  static const double _dashedHeight = 60;

  (Color?, Color) _colors(ZColors z) => switch (kind) {
    _ when onPressed == null && onDark => (z.trainingRaised, z.onNightSoft),
    _ when onPressed == null => (z.line, z.inkSoft),
    ZButtonKind.main when onOrange => (z.onPaper, z.paper),
    ZButtonKind.main when onDark && !onColor => (z.paper, z.onPaper),
    ZButtonKind.main => (z.ink, z.onSelected),
    ZButtonKind.second when onDark => (z.noteButton, z.onNight),
    ZButtonKind.quiet when onDark => (null, z.onNight),
    ZButtonKind.second when onOrange => (
      z.paper.withValues(alpha: 0.92),
      z.onPaper,
    ),
    ZButtonKind.second => (onColor ? z.secondOnColour : z.fill, z.ink),
    ZButtonKind.training => (z.accent, z.onAccent),
    ZButtonKind.quiet || ZButtonKind.dashed => (null, z.ink),
  };

  /// The thin edge that sets a button off from a coloured card.
  BorderSide _edge(ZColors z) => switch (kind) {
    _ when !onColor || onPressed == null => BorderSide.none,
    ZButtonKind.main => BorderSide(color: z.paper.withValues(alpha: 0.22)),
    ZButtonKind.second => BorderSide(
      color: (onOrange ? z.onPaper : z.ink).withValues(alpha: 0.12),
    ),
    _ => BorderSide.none,
  };

  TextStyle get _style => switch (kind) {
    ZButtonKind.dashed => ZText.name,
    ZButtonKind.second || ZButtonKind.quiet when icon != null => ZText.name,
    _ => ZText.label,
  };

  @override
  Widget build(BuildContext context) {
    final z = context.z;
    final (background, foreground) = _colors(z);
    final color = danger ? z.danger : foreground;
    final dashed = kind == ZButtonKind.dashed && onPressed != null;
    return ZTap(
      label: label,
      onTap: onPressed,
      corner: _corner,
      onDark: onDark,
      ring: onOrange ? z.onAccent : null,
      child: CustomPaint(
        foregroundPainter: dashed ? _Dashes(z.dashed, _corner) : null,
        child: Container(
          constraints: BoxConstraints(
            minHeight: kind == ZButtonKind.dashed
                ? _dashedHeight
                : ZSize.button,
          ),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: ShapeDecoration(
            color: background,
            shape: RoundedRectangleBorder(
              side: _edge(z),
              borderRadius: BorderRadius.circular(_corner),
            ),
          ),
          child: Center(heightFactor: 1, child: _content(color)),
        ),
      ),
    );
  }

  Widget _content(Color color) => Row(
    mainAxisSize: MainAxisSize.min,
    spacing: 8,
    children: [
      if (icon case final icon?) ZGlyph(icon, size: 20, color: color),
      Flexible(
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: _style.copyWith(color: color),
        ),
      ),
    ],
  );
}

/// filled: a quiet fill. raised: the colour of a card with a shadow, such as Finish. quiet:
/// no fill, such as +30 s.
enum ZSmallKind { filled, raised, quiet }

/// 44 high, for Finish, Skip, +30 s, Remove and Add.
class ZSmallButton extends StatelessWidget {
  const ZSmallButton(
    this.label, {
    required this.onPressed,
    this.kind = ZSmallKind.filled,
    this.onDark = false,
    this.dashed = false,
    this.onFill = false,
    super.key,
  });
  final String label;
  final VoidCallback? onPressed;
  final ZSmallKind kind;
  final bool onDark;
  final bool dashed;

  /// For a raised one on a quiet area instead of the page.
  final bool onFill;

  static const double _corner = 22;

  Color? _fill(ZColors z) => switch (kind) {
    _ when dashed || kind == ZSmallKind.quiet => null,
    ZSmallKind.raised when onDark => z.paper,
    _ when onDark => z.trainingRaised,
    _ when onPressed == null => z.line,
    ZSmallKind.raised => onFill ? z.raised : z.card,
    _ => z.fill,
  };

  @override
  Widget build(BuildContext context) {
    final z = context.z;
    final raised = kind == ZSmallKind.raised && !onDark;
    final color = onPressed == null
        ? (onDark ? z.onNightSoft : z.inkSoft)
        : switch (kind) {
            ZSmallKind.raised when onDark => z.onPaper,
            _ => onDark ? z.onNight : z.ink,
          };
    return ZTap(
      label: label,
      onTap: onPressed,
      corner: _corner,
      onDark: onDark,
      child: CustomPaint(
        foregroundPainter: dashed ? _Dashes(z.dashed, _corner) : null,
        child: Container(
          constraints: const BoxConstraints(
            minHeight: ZSize.touch,
            minWidth: ZSize.touch,
          ),
          padding: EdgeInsets.symmetric(
            horizontal: kind == ZSmallKind.quiet ? 14 : 16,
          ),
          decoration: BoxDecoration(
            color: _fill(z),
            boxShadow: raised ? context.art.shadows.header : null,
            borderRadius: BorderRadius.circular(_corner),
          ),
          child: Center(
            widthFactor: 1,
            heightFactor: 1,
            child: Text(
              label,
              style: ZText.smallStrong.copyWith(
                color: color,
                fontVariations: raised ? ZText.label.fontVariations : null,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 48 circle. [label] is read out.
class ZIconButton extends StatelessWidget {
  const ZIconButton(
    this.icon, {
    required this.label,
    required this.onPressed,
    this.filled = false,
    this.onDark = false,
    super.key,
  });
  final ZIcon icon;
  final String label;
  final VoidCallback? onPressed;
  final bool filled;
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    final z = context.z;
    return ZTap(
      label: label,
      onTap: onPressed,
      corner: ZSize.headerButton / 2,
      onDark: onDark,
      child: Container(
        width: ZSize.headerButton,
        height: ZSize.headerButton,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: !filled
              ? null
              : onDark
              ? z.trainingRaised
              : z.card,
          boxShadow: filled && !onDark ? context.art.shadows.header : null,
        ),
        child: ZGlyph(
          icon,
          color: onPressed == null
              ? z.dashed
              : onDark
              ? z.onNight
              : z.ink,
        ),
      ),
    );
  }
}

/// The one sign for what else can be done or chosen (BT11): three dots side by
/// side. [label] says what it opens. In the header of a page it is [filled].
class ZMoreButton extends StatelessWidget {
  const ZMoreButton({
    required this.label,
    required this.onPressed,
    this.filled = false,
    this.onDark = false,
    super.key,
  });
  final String label;
  final VoidCallback? onPressed;
  final bool filled;
  final bool onDark;

  @override
  Widget build(BuildContext context) => ZIconButton(
    ZIcon.more,
    label: label,
    filled: filled,
    onDark: onDark,
    onPressed: onPressed,
  );
}

/// The one sign that explains something (BT10): the thin ring with an i, small
/// and soft, without a fill. [label] is the title of the sheet it opens.
class ZInfoButton extends StatelessWidget {
  const ZInfoButton({
    required this.label,
    required this.onPressed,
    this.onDark = false,
    super.key,
  });
  final String label;
  final VoidCallback onPressed;
  final bool onDark;

  @override
  Widget build(BuildContext context) => ZTap(
    label: label,
    onTap: onPressed,
    corner: ZSize.headerButton / 2,
    onDark: onDark,
    child: SizedBox.square(
      dimension: ZSize.headerButton,
      child: Center(
        child: ZGlyph(
          ZIcon.info,
          size: 20,
          color: onDark ? context.z.onNightSoft : context.z.inkSoft,
        ),
      ),
    ),
  );
}

/// The dashed outline of BT6: 2 wide, dashes of 4 with gaps of 2.
class _Dashes extends CustomPainter {
  const _Dashes(this.color, this.corner);
  final Color color;
  final double corner;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = color;
    final outline = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          Offset.zero & size,
          Radius.circular(corner),
        ).deflate(1),
      );
    for (final line in outline.computeMetrics()) {
      for (var at = 0.0; at < line.length; at += 6) {
        canvas.drawPath(
          line.extractPath(at, math.min(at + 4, line.length)),
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_Dashes old) => color != old.color || corner != old.corner;
}
