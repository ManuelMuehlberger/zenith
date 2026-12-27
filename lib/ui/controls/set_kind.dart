part of '../controls.dart';

const _markSize = 28.0;
const _itemMark = 32.0;
const _menuWidth = 300.0;
const _menuEdge = 12.0;

/// What of a set of [kind] counts.
String _kindEffect(SetKind kind) => switch (kind) {
  SetKind.warmUp => 'Does not count',
  SetKind.normal => 'Counts for everything',
  SetKind.windDown => 'Counts as volume only',
};

/// The circle of a set: its number, or the curve of its kind.
// policy: allow-public-api part of every row of a set
class ZSetCircle extends StatelessWidget {
  const ZSetCircle({
    required this.kind,
    required this.number,
    required this.ink,
    this.fill,
    this.ring,
    this.size = _markSize,
    super.key,
  });
  final SetKind kind;

  /// Shown for a normal set.
  final int number;
  final Color ink;
  final Color? fill;
  final Color? ring;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: fill,
      border: ring == null ? null : Border.all(color: ring!, width: 2),
    ),
    child: switch (kind) {
      SetKind.normal => FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          '$number',
          style: ZText.smallStrong.copyWith(
            color: ink,
            fontVariations: ZText.label.fontVariations,
          ),
        ),
      ),
      SetKind.warmUp => ZGlyph(
        ZIcon.warmUp,
        size: size * 0.75,
        color: ink,
        stroke: 2.4,
      ),
      SetKind.windDown => ZGlyph(
        ZIcon.windDown,
        size: size * 0.75,
        color: ink,
        stroke: 2.4,
      ),
    },
  );
}

/// The circle of a set as a button that opens the menu of the kinds. [name]
/// says which set it is, `Set 2` or `Warm-up`, and [number] the one it has as
/// a normal set.
// policy: allow-public-api the running workout, the plan and past workouts
class ZSetKindButton extends StatelessWidget {
  const ZSetKindButton({
    required this.kind,
    required this.number,
    required this.name,
    required this.onChanged,
    this.onDark = false,
    this.onRemove,
    super.key,
  });
  final SetKind kind;
  final int number;
  final String name;
  final ValueChanged<SetKind> onChanged;

  /// Adds "Remove set" to the menu, for the plan, which has no other way to
  /// remove one set among others.
  final VoidCallback? onRemove;

  /// On the card of the running workout, where the circle of the open set is
  /// orange. On white only that of a warm-up or wind-down is.
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    final z = context.z;
    final filled = onDark || kind != SetKind.normal;
    return ZTap(
      label: '$name, change the kind of set',
      corner: ZSize.touch / 2,
      onDark: onDark,
      onTap: () => unawaited(_open(context)),
      child: SizedBox.square(
        dimension: ZSize.touch,
        child: Center(
          child: ZSetCircle(
            kind: kind,
            number: number,
            ink: filled ? z.onAccent : z.inkSoft,
            fill: filled ? z.accent : null,
            ring: filled ? null : z.dashed,
          ),
        ),
      ),
    );
  }

  Future<void> _open(BuildContext context) async {
    final chosen = await _showKindMenu(
      context,
      kind,
      number,
      removes: onRemove != null,
    );
    if (chosen == null) return;
    final next = chosen.kind;
    if (next == null) {
      onRemove!();
    } else if (next != kind) {
      onChanged(next);
    }
  }
}

/// A kind, or without one "Remove set".
typedef _Chosen = ({SetKind? kind});

/// The menu of the kinds below the widget of [anchor]. A tap outside and back
/// close it, and give null.
Future<_Chosen?> _showKindMenu(
  BuildContext anchor,
  SetKind current,
  int number, {
  required bool removes,
}) {
  final navigator = Navigator.of(anchor);
  final box = anchor.findRenderObject()! as RenderBox;
  final at =
      box.localToGlobal(
        Offset.zero,
        ancestor: navigator.overlay!.context.findRenderObject(),
      ) &
      box.size;
  return navigator.push(
    _KindMenuRoute(
      anchor: at,
      current: current,
      number: number,
      removes: removes,
      duration: ZMotion.calm(anchor) ? Duration.zero : ZMotion.press,
    ),
  );
}

class _KindMenuRoute extends PopupRoute<_Chosen> {
  _KindMenuRoute({
    required this.anchor,
    required this.current,
    required this.number,
    required this.removes,
    required this.duration,
  });
  final bool removes;
  final Rect anchor;
  final SetKind current;
  final int number;
  final Duration duration;

  @override
  Duration get transitionDuration => duration;

  @override
  Color? get barrierColor => null;

  @override
  bool get barrierDismissible => true;

  @override
  String get barrierLabel => 'Close';

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) => CustomSingleChildLayout(
    delegate: _MenuPlace(anchor, MediaQuery.paddingOf(context)),
    child: FadeTransition(
      opacity: animation,
      child: _KindMenu(current: current, number: number, removes: removes),
    ),
  );
}

/// Below the circle, or above it where there is no room below.
class _MenuPlace extends SingleChildLayoutDelegate {
  _MenuPlace(this.anchor, this.padding);
  final Rect anchor;
  final EdgeInsets padding;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      BoxConstraints(
        maxWidth: math.min(_menuWidth, constraints.maxWidth - 2 * _menuEdge),
        maxHeight: constraints.maxHeight - padding.vertical - 2 * _menuEdge,
      );

  @override
  Offset getPositionForChild(Size size, Size child) {
    final top = padding.top + _menuEdge;
    final bottom = size.height - padding.bottom - _menuEdge;
    var y = anchor.bottom + 4;
    if (y + child.height > bottom) y = anchor.top - 4 - child.height;
    return Offset(
      anchor.left.clamp(_menuEdge, size.width - _menuEdge - child.width),
      y.clamp(top, math.max(top, bottom - child.height)),
    );
  }

  @override
  bool shouldRelayout(_MenuPlace old) =>
      anchor != old.anchor || padding != old.padding;
}

class _KindMenu extends StatelessWidget {
  const _KindMenu({
    required this.current,
    required this.number,
    required this.removes,
  });
  final SetKind current;
  final int number;
  final bool removes;

  @override
  Widget build(BuildContext context) => Semantics(
    scopesRoute: true,
    explicitChildNodes: true,
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: context.z.card,
        border: Border.all(
          color: context.art.shadows.menuEdge,
          strokeAlign: BorderSide.strokeAlignOutside,
        ),
        borderRadius: BorderRadius.circular(ZSize.cardCorner),
        boxShadow: context.art.shadows.note,
      ),
      child: Material(
        type: MaterialType.transparency,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(6),
          child: IntrinsicWidth(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final kind in SetKind.values) _item(context, kind),
                if (removes) ..._remove(context),
              ],
            ),
          ),
        ),
      ),
    ),
  );

  List<Widget> _remove(BuildContext context) {
    final danger = context.z.danger;
    return [
      Divider(height: 9, thickness: 1, color: context.z.line),
      ZTap(
        label: 'Remove set',
        corner: ZSize.fieldCorner,
        onTap: () => Navigator.of(context).pop((kind: null)),
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: Row(
            spacing: 14,
            children: [
              SizedBox(
                width: _itemMark,
                child: ZGlyph(ZIcon.delete, size: 22, color: danger),
              ),
              Flexible(
                child: Text(
                  'Remove set',
                  style: ZText.name.copyWith(color: danger),
                ),
              ),
            ],
          ),
        ),
      ),
    ];
  }

  Widget _item(BuildContext context, SetKind kind) {
    final z = context.z;
    return ZTap(
      label: '${kind.label}, ${_kindEffect(kind)}',
      selected: kind == current,
      corner: ZSize.fieldCorner,
      onTap: () => Navigator.of(context).pop((kind: kind)),
      child: Container(
        constraints: const BoxConstraints(minHeight: 56),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: kind == current ? z.fill : null,
          borderRadius: BorderRadius.circular(ZSize.fieldCorner),
        ),
        child: Row(
          spacing: 14,
          children: [
            ZSetCircle(
              kind: kind,
              number: number,
              ink: z.ink,
              ring: z.inkSoft,
              size: _itemMark,
            ),
            Flexible(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(kind.label, style: ZText.name.copyWith(color: z.ink)),
                  Text(
                    _kindEffect(kind),
                    style: ZText.small.copyWith(color: z.inkSoft),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The kinds of a set in one small line, the chosen one filled, and a bin at its
/// end. A screen reader also hears what of each kind counts. [name] says which
/// set it is, `Set 3` or `Warm-up`.
// policy: allow-public-api an open set of a plan and of the running workout
class ZSetKinds extends StatelessWidget {
  const ZSetKinds({
    required this.kind,
    required this.name,
    required this.onChanged,
    this.onRemove,
    this.onDark = false,
    super.key,
  });
  final SetKind kind;
  final String name;
  final ValueChanged<SetKind> onChanged;

  /// Null where the set cannot be removed, which leaves out the bin.
  final VoidCallback? onRemove;

  /// On the card of the running workout.
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    final z = context.z;
    final soft = onDark ? z.onNightSoft : z.inkSoft;
    return Row(
      children: [
        Expanded(
          child: Wrap(
            spacing: 2,
            children: [for (final each in SetKind.values) _choice(z, each)],
          ),
        ),
        if (onRemove case final remove?)
          ZTap(
            label: 'Remove ${name.toLowerCase()}',
            corner: ZSize.touch / 2,
            onDark: onDark,
            onTap: remove,
            child: SizedBox.square(
              dimension: ZSize.touch,
              child: Center(child: ZGlyph(ZIcon.delete, size: 20, color: soft)),
            ),
          ),
      ],
    );
  }

  Widget _choice(ZColors z, SetKind each) {
    final chosen = each == kind;
    final (:fill, :ink) = onDark
        ? (fill: z.paper, ink: z.onPaper)
        : (fill: z.ink, ink: z.card);
    return ZTap(
      label: '${each.label}, ${_kindEffect(each).toLowerCase()}',
      selected: chosen,
      corner: ZSize.touch / 2,
      onDark: onDark,
      onTap: () {
        if (chosen) return;
        unawaited(Haptics.lightImpact());
        onChanged(each);
      },
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          minHeight: ZSize.touch,
          minWidth: ZSize.touch,
        ),
        child: Center(
          widthFactor: 1,
          heightFactor: 1,
          child: Container(
            constraints: const BoxConstraints(minHeight: 36),
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
            decoration: ShapeDecoration(
              color: chosen ? fill : null,
              shape: const StadiumBorder(),
            ),
            child: Text(
              each.label,
              style: ZText.smallStrong.copyWith(
                color: chosen
                    ? ink
                    : onDark
                    ? z.onNightSoft
                    : z.inkSoft,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
