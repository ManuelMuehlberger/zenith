import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../domain/cover.dart';
import '../theme/palettes.dart';
import '../theme/zenith_tokens.dart';
import 'controls.dart';
import 'icons.dart';

// Shells from F2 with the final sizes, labels and callbacks. C2 draws them.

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

  Widget _centred(Widget child) => Align(
    alignment: Alignment.topCenter,
    heightFactor: 1,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: ZSize.maxContentWidth),
      child: SizedBox(width: double.infinity, child: child),
    ),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: context.z.page,
    body: SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _centred(header),
          Expanded(
            child: ListView.separated(
              controller: controller,
              padding: const EdgeInsets.fromLTRB(
                ZSize.margin,
                0,
                ZSize.margin,
                16,
              ),
              itemCount: children.length,
              separatorBuilder: (_, _) => const SizedBox(height: ZSize.gap),
              itemBuilder: (_, index) => _centred(children[index]),
            ),
          ),
          if (bottom case final bottom?)
            DecoratedBox(
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: context.z.line)),
              ),
              child: _centred(
                Padding(
                  padding: const EdgeInsets.all(ZSize.margin),
                  child: bottom,
                ),
              ),
            ),
        ],
      ),
    ),
  );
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
    padding: EdgeInsets.only(left: back ? 8 : 20, right: ZSize.margin),
    child: Row(
      children: [
        if (back)
          ZIconButton(
            ZIcon.back,
            label: 'Back',
            onPressed: () => unawaited(Navigator.of(context).maybePop()),
          ),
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
      ZSurface.steel => (null, z.steel, z.ink),
      ZSurface.night => (null, z.night, z.onNight),
    };
    final card = Container(
      clipBehavior: Clip.antiAlias,
      padding: padding ?? const EdgeInsets.all(ZSize.cardPadding),
      decoration: BoxDecoration(
        color: color,
        gradient: gradient,
        borderRadius: BorderRadius.circular(ZSize.cardCorner),
      ),
      child: DefaultTextStyle.merge(
        style: ZText.body.copyWith(color: ink),
        child: child,
      ),
    );
    return Semantics(
      container: true,
      button: onTap != null,
      label: semanticLabel,
      onTap: onTap,
      child: onTap == null
          ? card
          : GestureDetector(
              behavior: HitTestBehavior.opaque,
              excludeFromSemantics: true,
              onTap: onTap,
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
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final color = danger ? context.z.danger : null;
    final row = Container(
      constraints: BoxConstraints(
        minHeight: leading == null ? ZSize.row : ZSize.rowWithPicture,
      ),
      padding: const EdgeInsets.symmetric(vertical: 6),
      decoration: divider
          ? BoxDecoration(
              border: Border(bottom: BorderSide(color: context.z.line)),
            )
          : null,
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
                  style: ZText.name.copyWith(color: color),
                ),
                if (subtitle case final subtitle?)
                  Text(subtitle, style: ZText.small),
              ],
            ),
          ),
          if (value case final value?) ...[
            const SizedBox(width: 8),
            Text(value, style: ZText.label),
          ],
          ?trailing,
          if (arrow) const ZGlyph(ZIcon.next, size: 18),
        ],
      ),
    );
    if (onTap == null) return row;
    return Semantics(
      container: true,
      button: true,
      onTap: onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onTap: onTap,
        child: row,
      ),
    );
  }
}

class ZSectionTitle extends StatelessWidget {
  const ZSectionTitle(this.title, {this.note, super.key});
  final String title;
  final String? note;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 8),
    child: Row(
      children: [
        Expanded(
          child: Semantics(
            header: true,
            child: Text(title, style: ZText.label),
          ),
        ),
        if (note case final note?)
          Text(note, style: ZText.small.copyWith(color: context.z.inkSoft)),
      ],
    ),
  );
}

/// Peach for an improvement, grey for everything else.
class ZChangePill extends StatelessWidget {
  const ZChangePill(this.text, {this.better = false, super.key});
  final String text;
  final bool better;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: ShapeDecoration(
      color: better ? context.z.peach : context.z.page,
      shape: const StadiumBorder(),
    ),
    child: Text(text, style: ZText.smallStrong.copyWith(color: context.z.ink)),
  );
}

/// Opens a bottom sheet with grabber, title and content. Closes with a tap
/// outside, a swipe down, the back gesture, or by popping.
Future<T?> showZSheet<T>(
  BuildContext context, {
  required String title,
  required WidgetBuilder builder,
}) => showModalBottomSheet<T>(
  context: context,
  useRootNavigator: true,
  useSafeArea: true,
  isScrollControlled: true,
  backgroundColor: context.z.card,
  barrierColor: context.z.backdrop,
  shape: const RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(top: Radius.circular(ZSize.cardCorner)),
  ),
  builder: (context) => SafeArea(
    top: false,
    child: Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        10,
        20,
        24 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: context.z.grabber,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 14),
          Semantics(header: true, child: Text(title, style: ZText.heading)),
          const SizedBox(height: 12),
          Flexible(
            child: SingleChildScrollView(child: Builder(builder: builder)),
          ),
        ],
      ),
    ),
  ),
);

OverlayEntry? _note;

/// The note above the tab bar. With [onUndo] it stays 5 seconds, else 3.5.
/// A new note replaces the old one.
void showZNote(BuildContext context, String text, {VoidCallback? onUndo}) {
  _removeNote();
  final entry = OverlayEntry(
    builder: (_) => _Note(text: text, onUndo: onUndo),
  );
  _note = entry;
  Overlay.of(context, rootOverlay: true).insert(entry);
}

void _removeNote() {
  final note = _note;
  _note = null;
  note?.remove();
}

class _Note extends StatefulWidget {
  const _Note({required this.text, required this.onUndo});
  final String text;
  final VoidCallback? onUndo;

  @override
  State<_Note> createState() => _NoteState();
}

class _NoteState extends State<_Note> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(
      Duration(milliseconds: widget.onUndo == null ? 3500 : 5000),
      _removeNote,
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final z = context.z;
    return Positioned(
      left: ZSize.margin,
      right: ZSize.margin,
      bottom: MediaQuery.paddingOf(context).bottom + ZSize.tabBar + ZSize.gap,
      child: Center(
        child: Semantics(
          container: true,
          liveRegion: true,
          child: Material(
            type: MaterialType.transparency,
            child: Container(
              constraints: const BoxConstraints(minHeight: ZSize.button),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
              decoration: ShapeDecoration(
                color: z.ink,
                shape: const StadiumBorder(),
                shadows: ZShadows.note,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 12,
                children: [
                  Flexible(
                    child: Text(
                      widget.text,
                      style: ZText.smallStrong.copyWith(color: z.onNight),
                    ),
                  ),
                  if (widget.onUndo case final undo?)
                    ZSmallButton(
                      'Undo',
                      onDark: true,
                      onPressed: () {
                        _removeNote();
                        undo();
                      },
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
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
        Text(text, style: ZText.body),
        ZButton('Try again', kind: ZButtonKind.second, onPressed: onRetry),
      ],
    ),
  );
}
