import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../domain/cover.dart';
import '../theme/palettes.dart';
import '../theme/zenith_tokens.dart';
import 'controls.dart';
import 'icons.dart';

part 'surfaces/note.dart';
part 'surfaces/sheet.dart';

/// Page background plus header, scrolling content and an optional fixed
/// bottom. The content has the page margin on both sides and the gap between
/// cards between its [children]. A page adds neither itself.
class ZPage extends StatelessWidget {
  const ZPage({
    required this.header,
    required this.children,
    this.bottom,
    this.controller,
    super.key,
  });
  final Widget header;
  final List<Widget> children;
  final Widget? bottom;
  final ScrollController? controller;

  /// Room below the last card.
  static const double _end = 20;

  Widget _centred(Widget child) => Align(
    alignment: Alignment.topCenter,
    heightFactor: 1,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: ZSize.maxContentWidth),
      child: SizedBox(width: double.infinity, child: child),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    return Scaffold(
      backgroundColor: context.z.page,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _centred(header),
            Expanded(
              child: ListView.separated(
                controller: controller,
                padding: EdgeInsets.fromLTRB(
                  ZSize.margin,
                  0,
                  ZSize.margin,
                  bottom == null ? _end + safeBottom : _end,
                ),
                itemCount: children.length,
                separatorBuilder: (_, _) => const SizedBox(height: ZSize.gap),
                itemBuilder: (_, index) => _centred(children[index]),
              ),
            ),
            if (bottom case final bottom?)
              ZNoteFloor(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    border: Border(top: BorderSide(color: context.z.line)),
                  ),
                  child: _centred(
                    Padding(
                      padding: EdgeInsets.fromLTRB(
                        14,
                        11,
                        14,
                        math.max(18, safeBottom),
                      ),
                      child: bottom,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// 68 high. Tab pages have no back arrow.
class ZHeader extends StatelessWidget {
  const ZHeader({this.title, this.back = true, this.trailing, super.key});
  final String? title;
  final bool back;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minHeight: ZSize.header),
    padding: EdgeInsets.fromLTRB(back ? 6 : 20, 6, ZSize.margin, 6),
    child: Row(
      children: [
        if (back) ...[
          ZIconButton(
            ZIcon.back,
            label: 'Back',
            onPressed: () => unawaited(Navigator.of(context).maybePop()),
          ),
          const SizedBox(width: 2),
        ],
        Expanded(
          child: title == null
              ? const SizedBox.shrink()
              : Semantics(
                  header: true,
                  child: Text(
                    title!,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: ZText.title,
                    textScaler: MediaQuery.textScalerOf(
                      context,
                    ).clamp(maxScaleFactor: 1.3),
                  ),
                ),
        ),
        ?trailing,
      ],
    ),
  );
}

/// The look of a card. The colour roles follow from it.
enum ZSurface { white, orange, peach, steel, night }

/// Tells the content of a card or sheet what it lies on.
class _Surface extends InheritedWidget {
  const _Surface(this.surface, {required super.child});
  final ZSurface surface;

  /// Null on the page itself.
  static ZSurface? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_Surface>()?.surface;

  /// The colour of second text.
  static Color soft(BuildContext context) => switch (of(context)) {
    null || ZSurface.white => context.z.inkSoft,
    ZSurface.orange => context.z.onAccent,
    ZSurface.peach => context.z.onPeachSoft,
    ZSurface.steel => context.z.onSteelSoft,
    ZSurface.night => context.z.onNightSoft,
  };

  /// The colour of dividers.
  static Color line(BuildContext context) => switch (of(context)) {
    null || ZSurface.white => context.z.line,
    ZSurface.night => context.z.onNight.withValues(alpha: 0.2),
    _ => context.z.ink.withValues(alpha: 0.22),
  };

  @override
  bool updateShouldNotify(_Surface oldWidget) => surface != oldWidget.surface;
}

/// Shrinks while pressed and shows the outline of keyboard focus.
class _Press extends StatefulWidget {
  const _Press({
    required this.onTap,
    required this.corner,
    required this.child,
    this.onDark = false,
  });
  final VoidCallback onTap;
  final double corner;
  final bool onDark;
  final Widget child;

  @override
  State<_Press> createState() => _PressState();
}

class _PressState extends State<_Press> {
  var _pressed = false;
  var _focused = false;

  void _setPressed(bool pressed) => setState(() => _pressed = pressed);

  @override
  Widget build(BuildContext context) => FocusableActionDetector(
    mouseCursor: SystemMouseCursors.click,
    onShowFocusHighlight: (focused) => setState(() => _focused = focused),
    actions: {
      ActivateIntent: CallbackAction<ActivateIntent>(
        onInvoke: (_) {
          widget.onTap();
          return null;
        },
      ),
    },
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      onTapDown: (_) => _setPressed(true),
      onTapUp: (_) => _setPressed(false),
      onTapCancel: () => _setPressed(false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _pressed ? 0.95 : 1,
        duration: ZMotion.calm(context) ? Duration.zero : ZMotion.press,
        child: CustomPaint(
          foregroundPainter: _focused
              ? _FocusRing(
                  widget.onDark ? context.z.accent : context.z.ink,
                  widget.corner,
                )
              : null,
          child: widget.child,
        ),
      ),
    ),
  );
}

/// 3 wide, 2 away from the shape.
class _FocusRing extends CustomPainter {
  const _FocusRing(this.color, this.corner);
  final Color color;
  final double corner;

  @override
  void paint(Canvas canvas, Size size) => canvas.drawRRect(
    RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(corner),
    ).inflate(3.5),
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..color = color,
  );

  @override
  bool shouldRepaint(_FocusRing old) =>
      color != old.color || corner != old.corner;
}

/// The thin light along the top edge of a dark card.
class _TopLight extends CustomPainter {
  const _TopLight(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final edge = RRect.fromRectAndRadius(
      Offset.zero & size,
      const Radius.circular(ZSize.cardCorner),
    );
    canvas.drawDRRect(
      edge,
      edge.shift(const Offset(0, 1)),
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(_TopLight old) => color != old.color;
}

/// Turns a top to bottom gradient into the 160° of the design, which does not
/// depend on the proportions of the card the way alignments do.
class _SteelAngle extends GradientTransform {
  const _SteelAngle();

  static const double _turn = 20 * math.pi / 180;

  @override
  Matrix4 transform(Rect bounds, {TextDirection? textDirection}) {
    final length =
        bounds.width * math.sin(_turn) + bounds.height * math.cos(_turn);
    final scale = length / bounds.height;
    return Matrix4.translationValues(bounds.center.dx, bounds.center.dy, 0)
      ..rotateZ(-_turn)
      ..scaleByDouble(scale, scale, 1, 1)
      ..translateByDouble(-bounds.center.dx, -bounds.center.dy, 0, 1);
  }
}

/// Corner 28, padding 18.
class ZCard extends StatelessWidget {
  const ZCard({
    required this.child,
    this.surface = ZSurface.white,
    this.padding,
    this.onTap,
    this.semanticLabel,
    super.key,
  });
  final Widget child;
  final ZSurface surface;
  final EdgeInsets? padding;
  final VoidCallback? onTap;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final z = context.z;
    final (color, gradient, ink) = switch (surface) {
      ZSurface.white => (z.card, null, z.ink),
      ZSurface.orange => (z.accent, null, z.onAccent),
      ZSurface.peach => (z.peach, null, z.ink),
      ZSurface.steel => (
        null,
        LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: z.steel.colors,
          transform: const _SteelAngle(),
        ),
        z.ink,
      ),
      ZSurface.night => (null, z.night, z.onNight),
    };
    final night = surface == ZSurface.night;
    final card = Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: color,
        gradient: gradient,
        borderRadius: BorderRadius.circular(ZSize.cardCorner),
      ),
      child: CustomPaint(
        foregroundPainter: night
            ? _TopLight(z.onNight.withValues(alpha: 0.14))
            : null,
        child: Padding(
          padding: padding ?? const EdgeInsets.all(ZSize.cardPadding),
          child: _Surface(
            surface,
            child: DefaultTextStyle.merge(
              style: ZText.body.copyWith(color: ink),
              child: child,
            ),
          ),
        ),
      ),
    );
    return Semantics(
      container: true,
      button: onTap != null,
      label: semanticLabel,
      onTap: onTap,
      child: onTap == null
          ? card
          : _Press(
              onTap: onTap!,
              corner: ZSize.cardCorner,
              onDark: night,
              child: card,
            ),
    );
  }
}

/// The surface that belongs to a cover colour.
ZSurface surfaceOf(CoverColor color) => switch (color) {
  CoverColor.orange => ZSurface.orange,
  CoverColor.peach => ZSurface.peach,
  CoverColor.steel => ZSurface.steel,
  CoverColor.night => ZSurface.night,
  CoverColor.white => ZSurface.white,
};

/// What a row is for, which decides its text styles and height.
enum ZRowKind {
  /// Exercises, workouts, results: a strong name and a strong value.
  list,

  /// A setting or a choice: plain text, the value in grey, 56 high.
  setting,

  /// An action in a sheet: a strong name, a small grey value, 56 high.
  menu,
}

/// 68 high with a picture, 52 without. The whole row is the button.
class ZRow extends StatelessWidget {
  const ZRow({
    required this.title,
    this.subtitle,
    this.leading,
    this.trailing,
    this.value,
    this.arrow = false,
    this.divider = true,
    this.danger = false,
    this.kind = ZRowKind.list,
    this.onTap,
    super.key,
  });
  final String title;
  final String? subtitle;
  final Widget? leading;
  final Widget? trailing;
  final String? value;
  final bool arrow;
  final bool divider;
  final bool danger;
  final ZRowKind kind;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final soft = _Surface.soft(context);
    final picture = leading != null && kind == ZRowKind.list;
    final height = switch (kind) {
      ZRowKind.list => picture ? ZSize.rowWithPicture : ZSize.row,
      // Sheet and settings rows.
      _ => ZSize.button,
    };
    // From 130% text on, the value moves below the name (TY7).
    final stacked = MediaQuery.textScalerOf(context).scale(100) >= 130;
    final valueText = value == null
        ? null
        : Text(
            value!,
            style: switch (kind) {
              ZRowKind.list => ZText.label,
              ZRowKind.setting => ZText.body.copyWith(color: soft),
              ZRowKind.menu => ZText.small.copyWith(color: soft),
            },
          );
    Widget content = ConstrainedBox(
      // The divider is part of the height, except below a picture.
      constraints: BoxConstraints(
        minHeight: height - (divider && !picture ? 1 : 0),
      ),
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: picture ? 10 : 6),
        child: Row(
          children: [
            if (leading case final leading?) ...[
              leading,
              const SizedBox(width: 12),
            ],
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: kind == ZRowKind.setting ? ZText.body : ZText.name,
                  ),
                  if (subtitle case final subtitle?)
                    Text(subtitle, style: ZText.small.copyWith(color: soft)),
                  if (stacked) ?valueText,
                ],
              ),
            ),
            if (!stacked && valueText != null) ...[
              const SizedBox(width: 12),
              valueText,
            ],
            if (trailing case final trailing?) ...[
              const SizedBox(width: 12),
              trailing,
            ],
            if (arrow) ...[
              SizedBox(width: kind == ZRowKind.setting ? 6 : 12),
              ZGlyph(ZIcon.next, size: 18, color: soft),
            ],
          ],
        ),
      ),
    );
    if (danger) {
      content = DefaultTextStyle.merge(
        style: ZText.name.copyWith(color: context.z.danger),
        child: content,
      );
    }
    if (onTap case final onTap?) {
      content = _Press(
        onTap: onTap,
        corner: ZSize.iconCorner,
        onDark: _Surface.of(context) == ZSurface.night,
        child: content,
      );
    }
    if (divider) {
      content = DecoratedBox(
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: _Surface.line(context))),
        ),
        child: Padding(
          padding: const EdgeInsets.only(bottom: 1),
          child: content,
        ),
      );
    }
    if (onTap == null) return content;
    return Semantics(
      container: true,
      button: true,
      onTap: onTap,
      child: content,
    );
  }
}

/// The title of a card, or on the page the title of a group of rows.
class ZSectionTitle extends StatelessWidget {
  const ZSectionTitle(this.title, {this.note, this.line = false, super.key});
  final String title;
  final String? note;

  /// A divider below, for a card whose rows follow.
  final bool line;

  @override
  Widget build(BuildContext context) {
    final soft = _Surface.soft(context);
    final onPage = _Surface.of(context) == null;
    return Container(
      padding: onPage
          // With the gap between cards this leaves 26 above.
          ? const EdgeInsets.fromLTRB(8, 16, 8, 4)
          : const EdgeInsets.fromLTRB(2, 0, 2, 6),
      decoration: line
          ? BoxDecoration(
              border: Border(bottom: BorderSide(color: _Surface.line(context))),
            )
          : null,
      child: SizedBox(
        width: double.infinity,
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.end,
          spacing: 8,
          children: [
            Semantics(
              header: true,
              child: Text(
                title,
                style: onPage
                    ? ZText.smallStrong.copyWith(
                        fontVariations: const [FontVariation('wght', 750)],
                        color: soft,
                      )
                    : ZText.label,
              ),
            ),
            if (note case final note?)
              Text(note, style: ZText.small.copyWith(color: soft)),
          ],
        ),
      ),
    );
  }
}

/// Peach for an improvement, grey for everything else.
class ZChangePill extends StatelessWidget {
  const ZChangePill(this.text, {this.better = false, super.key});
  final String text;
  final bool better;

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minHeight: 32),
    padding: const EdgeInsets.symmetric(horizontal: 12),
    decoration: ShapeDecoration(
      color: better ? context.z.peach : context.z.page,
      shape: const StadiumBorder(),
    ),
    child: Center(
      widthFactor: 1,
      heightFactor: 1,
      child: Text(
        text,
        style: ZText.smallStrong.copyWith(
          fontVariations: const [FontVariation('wght', 750)],
          color: context.z.ink,
        ),
      ),
    ),
  );
}

/// Shown where content could not be loaded.
class ZProblemCard extends StatelessWidget {
  const ZProblemCard({required this.text, required this.onRetry, super.key});
  final String text;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => ZCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        Text(text),
        ZButton('Try again', kind: ZButtonKind.second, onPressed: onRetry),
      ],
    ),
  );
}
