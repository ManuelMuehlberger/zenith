import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/cover.dart';
import '../theme/palettes.dart';
import '../theme/zenith_tokens.dart';
import 'controls.dart';
import 'filled_column.dart';
import 'icons.dart';
import 'press.dart';
import 'text_scale.dart';

part 'surfaces/note.dart';
part 'surfaces/sheet.dart';

/// A child of [ZPage] that reaches the screen edges and brings its own margin,
/// like cards side by side. Drawn beyond the page margin instead, it would not
/// notice a touch there.
// policy: allow-public-api the decks of Home and of an exercise
abstract interface class ZEdgeToEdge implements Widget {}

/// Page background plus header, scrolling content and an optional fixed
/// bottom. The content has the page margin on both sides and the gap between
/// cards between its [children]. A page adds neither itself.
class ZPage extends StatelessWidget {
  const ZPage({
    required this.header,
    required this.children,
    this.bottom,
    this.controller,
    this.inTab = false,
    this.fills = false,
    super.key,
  }) : _inOneCard = false;

  /// All [children] are rows of one white card. For long lists: a row is built
  /// when it scrolls in.
  const ZPage.oneCard({required this.header, required this.children, super.key})
    : bottom = null,
      controller = null,
      inTab = false,
      fills = false,
      _inOneCard = true;

  final Widget header;
  final List<Widget> children;
  final Widget? bottom;
  final ScrollController? controller;

  /// The page of a tab, which ends closer above the bar below it.
  final bool inTab;
  final bool _inOneCard;

  /// Whether the first child takes the room that the others leave, so that the
  /// last one stands at the bottom, where a thumb reaches it.
  final bool fills;

  Widget _centred(Widget child, {double margins = 0}) => Align(
    alignment: Alignment.topCenter,
    heightFactor: 1,
    child: ConstrainedBox(
      constraints: BoxConstraints(maxWidth: ZSize.maxContentWidth + margins),
      child: SizedBox(width: double.infinity, child: child),
    ),
  );

  Widget _inList(Widget child) => child is ZEdgeToEdge
      ? _centred(child, margins: 2 * ZSize.margin)
      : Padding(
          padding: const EdgeInsets.symmetric(horizontal: ZSize.margin),
          child: _centred(child),
        );

  Widget _card(BuildContext context, double end) => LayoutBuilder(
    builder: (context, box) {
      final side = math.max(
        ZSize.margin,
        (box.maxWidth - ZSize.maxContentWidth) / 2,
      );
      return CustomScrollView(
        slivers: [
          SliverPadding(
            padding: EdgeInsets.fromLTRB(side, 0, side, end),
            sliver: DecoratedSliver(
              decoration: BoxDecoration(
                color: context.z.card,
                borderRadius: BorderRadius.circular(ZSize.cardCorner),
              ),
              sliver: SliverPadding(
                padding: const EdgeInsets.all(ZSize.cardPadding),
                sliver: SliverList.separated(
                  itemCount: children.length,
                  separatorBuilder: (_, _) =>
                      const SizedBox(height: ZSize.cardPadding),
                  itemBuilder: (_, index) => children[index],
                ),
              ),
            ),
          ),
        ],
      );
    },
  );

  Widget _filled(EdgeInsets padding) => LayoutBuilder(
    builder: (context, box) => SingleChildScrollView(
      controller: controller,
      padding: padding,
      child: _centred(
        ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: math.max(0, box.maxHeight - padding.vertical),
          ),
          child: FilledColumn(gap: ZSize.gap, children: children),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    // Room below the last card.
    final end = inTab ? 16.0 : 20.0;
    final padding = EdgeInsets.fromLTRB(
      ZSize.margin,
      0,
      ZSize.margin,
      bottom == null ? end + safeBottom : end,
    );
    return Scaffold(
      backgroundColor: context.z.page,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _centred(header),
            Expanded(
              child: _inOneCard
                  ? _card(context, padding.bottom)
                  : fills
                  ? _filled(padding)
                  : ListView.separated(
                      controller: controller,
                      padding: EdgeInsets.only(bottom: padding.bottom),
                      itemCount: children.length,
                      separatorBuilder: (_, _) =>
                          const SizedBox(height: ZSize.gap),
                      itemBuilder: (_, index) => _inList(children[index]),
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
  const ZHeader({
    this.title,
    this.back = true,
    this.trailing,
    this.small = false,
    super.key,
  });
  final String? title;

  /// Sets the title one size down, for a name below which the page speaks.
  final bool small;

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
                    style: small ? ZText.heading : ZText.title,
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

  /// The colour of first text.
  static Color ink(BuildContext context) => switch (of(context)) {
    null || ZSurface.white || ZSurface.steel => context.z.ink,
    ZSurface.orange => context.z.onAccent,
    ZSurface.peach => context.z.onPeach,
    ZSurface.night => context.z.onNight,
  };

  /// The colour of dividers.
  static Color line(BuildContext context) => switch (of(context)) {
    null || ZSurface.white => context.z.line,
    ZSurface.night => context.z.onNight.withValues(alpha: 0.2),
    _ => ink(context).withValues(alpha: 0.22),
  };

  @override
  bool updateShouldNotify(_Surface oldWidget) => surface != oldWidget.surface;
}

/// What the content of a card or sheet lies on, null on the page itself.
// policy: allow-public-api a chart takes its colours from the card around it.
ZSurface? surfaceAround(BuildContext context) => _Surface.of(context);

/// The thin light along the top edge of a card.
class ZTopLight extends CustomPainter {
  const ZTopLight(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final edge = RRect.fromRectAndRadius(
      // Higher than the corners, so that they keep their shape on a short edge.
      Offset.zero & Size(size.width, 2 * ZSize.cardCorner),
      const Radius.circular(ZSize.cardCorner),
    );
    // Not drawDRRect: Impeller only draws it right when the inner shape lies
    // fully inside the outer one.
    canvas.drawPath(
      Path.combine(
        PathOperation.difference,
        Path()..addRRect(edge),
        Path()..addRRect(edge.shift(const Offset(0, 1))),
      ),
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(ZTopLight old) => color != old.color;
}

/// Corner 28, padding 18.
class ZCard extends StatelessWidget {
  const ZCard({
    required this.child,
    ZSurface surface = ZSurface.white,
    this.workout,
    this.padding,
    this.onTap,
    this.semanticLabel,
    this.actions,
    super.key,
  }) : _surface = surface;
  final Widget child;
  final ZSurface _surface;

  /// Set for the card of a workout, which has the surface of this colour.
  final CoverColor? workout;
  ZSurface get surface => switch (workout) {
    final color? => surfaceOf(color),
    null => _surface,
  };
  final EdgeInsets? padding;
  final VoidCallback? onTap;
  final String? semanticLabel;

  /// What a screen reader can do with it besides a tap.
  final Map<CustomSemanticsAction, VoidCallback>? actions;

  @override
  Widget build(BuildContext context) {
    final z = context.z;
    final (color, gradient, ink) = switch (surface) {
      ZSurface.white => (z.card, null, z.ink),
      ZSurface.orange => (z.accent, null, z.onAccent),
      ZSurface.peach => (z.peach, null, z.onPeach),
      ZSurface.steel => (null, z.steel, z.ink),
      ZSurface.night => (null, z.night, z.onNight),
    };
    final look = context.art.covers.cardOf(workout);
    final night = surface == ZSurface.night;
    final card = Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: look?.background ?? color,
        gradient: look == null ? gradient : look.gradient,
        borderRadius: BorderRadius.circular(ZSize.cardCorner),
      ),
      child: CustomPaint(
        foregroundPainter: night
            ? ZTopLight(z.onNight.withValues(alpha: 0.14))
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
      customSemanticsActions: actions,
      child: onTap == null
          ? card
          : ZPress(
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
    final stacked = hasLargeText(context);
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
      content = ZPress(
        onTap: onTap,
        corner: ZSize.iconCorner,
        onDark: _Surface.of(context) == ZSurface.night,
        ring: _Surface.ink(context),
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

/// Peach for an improvement, grey for everything else. With [compact] it is
/// lower, at least as wide as its neighbours, and [outlined] sets apart what
/// is less.
class ZChangePill extends StatelessWidget {
  const ZChangePill(
    this.text, {
    this.better = false,
    this.outlined = false,
    this.compact = false,
    super.key,
  });
  final String text;
  final bool better;
  final bool outlined;
  final bool compact;

  @override
  Widget build(BuildContext context) => Container(
    constraints: compact
        ? const BoxConstraints(minHeight: 28, minWidth: 68)
        : const BoxConstraints(minHeight: 32),
    padding: EdgeInsets.symmetric(horizontal: compact ? 10 : 12),
    decoration: ShapeDecoration(
      color: better
          ? context.z.peach
          : outlined
          ? context.z.card
          : context.z.fill,
      shape: StadiumBorder(
        side: outlined
            ? BorderSide(color: context.z.dashed, width: 1.5)
            : BorderSide.none,
      ),
    ),
    child: Center(
      widthFactor: 1,
      heightFactor: 1,
      child: Text(
        text,
        style: ZText.smallStrong.copyWith(
          fontVariations: const [FontVariation('wght', 750)],
          color: better ? context.z.onPeach : context.z.ink,
        ),
      ),
    ),
  );
}

/// Shown where content could not be loaded. [others] are further, quieter ways
/// out below "Try again".
class ZProblemCard extends StatelessWidget {
  const ZProblemCard({
    required this.text,
    required this.onRetry,
    this.others = const [],
    super.key,
  });
  final String text;
  final VoidCallback onRetry;
  final List<({String label, VoidCallback onPressed})> others;

  @override
  Widget build(BuildContext context) => ZCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        Text(text),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 4,
          children: [
            ZButton('Try again', kind: ZButtonKind.second, onPressed: onRetry),
            for (final (:label, :onPressed) in others)
              ZButton(label, kind: ZButtonKind.quiet, onPressed: onPressed),
          ],
        ),
      ],
    ),
  );
}
