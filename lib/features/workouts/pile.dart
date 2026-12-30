import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import '../../theme/zenith_tokens.dart';

/// Room for a child that is on its way: [lead] below what is before the child
/// at [index], as if it lay there.
typedef PileSlot = ({int index, double lead, double height});

/// A column whose children may overlap, each painted above the ones before.
///
/// The first [piled] of them slide under each other: they stay near the top
/// while the page scrolls and the next one moves over them, as `pile` in the
/// prototype does. Only the paint changes while scrolling, so nothing is built
/// or laid out again.
class PileColumn extends StatefulWidget {
  const PileColumn({
    required this.leads,
    this.piled = 0,
    this.hidden,
    this.slot,
    this.turn = 0,
    this.children = const [],
    super.key,
  });

  /// The room before each child, one for each. Negative overlaps the one
  /// before. The first one that shows has none.
  final List<double> leads;
  final int piled;

  /// The child that is carried: it takes no room and does not show, but stays
  /// where it is in the tree.
  final int? hidden;

  /// Room that is held open.
  final PileSlot? slot;

  /// With another number, the children slide to their new places.
  final int turn;
  final List<Widget> children;

  /// Scrolls back to the piled card around [context] when it is held at the
  /// top, so that what it shows once opened is not under the next ones.
  static void reveal(BuildContext context) {
    var child = context.findRenderObject();
    while (child != null && child.parent is! RenderPile) {
      child = child.parent;
    }
    if (child is RenderBox) (child.parent! as RenderPile)._reveal(child);
  }

  @override
  State<PileColumn> createState() => _PileColumnState();
}

class _PileColumnState extends State<PileColumn>
    with SingleTickerProviderStateMixin {
  /// At 1 every child is in its place.
  late final _slide = AnimationController(
    vsync: this,
    duration: ZMotion.sheet,
    value: 1,
  );

  @override
  void didUpdateWidget(PileColumn old) {
    super.didUpdateWidget(old);
    if (widget.turn == old.turn) return;
    if (ZMotion.calm(context)) {
      _slide.value = 1;
    } else {
      unawaited(_slide.forward(from: 0));
    }
  }

  @override
  void dispose() {
    _slide.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _Pile(widget, _slide);
}

class _Pile extends MultiChildRenderObjectWidget {
  _Pile(this.pile, this.slide) : super(children: pile.children);
  final PileColumn pile;
  final Animation<double> slide;

  ScrollPosition? _scrollOf(BuildContext context) =>
      pile.piled == 0 || ZMotion.calm(context)
      ? null
      : Scrollable.maybeOf(context)?.position;

  @override
  RenderObject createRenderObject(BuildContext context) => RenderPile(
    leads: pile.leads,
    piled: pile.piled,
    scroll: _scrollOf(context),
    slide: slide,
  )..arrange(hidden: pile.hidden, slot: pile.slot, turn: pile.turn);

  @override
  void updateRenderObject(BuildContext context, RenderPile renderObject) =>
      renderObject
        ..leads = pile.leads
        ..piled = pile.piled
        ..scroll = _scrollOf(context)
        ..arrange(hidden: pile.hidden, slot: pile.slot, turn: pile.turn);
}

/// With [whole], the child is not held where that would hide its end at the end
/// of the scroll. For the open card, whose buttons are at its end.
class PileKeepEnd extends ParentDataWidget<ContainerBoxParentData<RenderBox>> {
  const PileKeepEnd({required this.whole, required super.child, super.key});
  final bool whole;

  @override
  void applyParentData(RenderObject renderObject) {
    final data = renderObject.parentData! as _PileData;
    if (data.whole == whole) return;
    data.whole = whole;
    renderObject.parent!.markNeedsPaint();
  }

  @override
  Type get debugTypicalAncestorWidgetClass => PileColumn;
}

class _PileData extends ContainerBoxParentData<RenderBox> {
  /// Where its top was last painted, null when it did not show.
  double? painted;

  /// See [PileKeepEnd].
  var whole = false;

  /// How far from its place it starts to slide.
  var from = 0.0;
}

/// Where a child is painted right now.
typedef PilePlace = ({
  /// The top of the child, in the column.
  double top,
  double scale,

  /// How much of the child shows, or null when nothing covers it.
  double? seen,

  /// Whether what covers it is not a piled card. Its cut end is then round.
  bool round,
});

class RenderPile extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _PileData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _PileData> {
  RenderPile({
    required List<double> leads,
    required int piled,
    required ScrollPosition? scroll,
    this.slide = kAlwaysCompleteAnimation,
  }) : _leads = leads,
       _piled = piled,
       _scroll = scroll;

  /// At 1 every child is in its place.
  final Animation<double> slide;

  /// Cards stay this far apart at the top, for the first few of them.
  static const _step = 7.0;
  static const _steps = 4;

  /// Room left below a card that is higher than the page.
  static const _foot = 12.0;

  /// How far a card reaches under the next one, its corner.
  static const _under = ZSize.cardCorner;

  /// The gap above what follows the pile.
  static const _gap = 14.0;
  static const _shrink = 0.06;

  /// Room for the shadow of a card that is cut off.
  static const _shadow = 16.0;

  List<double> _leads;
  set leads(List<double> value) {
    if (listEquals(value, _leads)) return;
    _leads = value;
    markNeedsLayout();
  }

  int _piled;
  set piled(int value) {
    if (value == _piled) return;
    _piled = value;
    markNeedsPaint();
  }

  ScrollPosition? _scroll;
  set scroll(ScrollPosition? value) {
    if (value == _scroll) return;
    if (attached) _scroll?.removeListener(_moved);
    _scroll = value;
    if (attached) _scroll?.addListener(_moved);
    _moved();
  }

  int? _hidden;
  PileSlot? _slot;
  int? _turn;

  /// The children slide to where the next layout puts them.
  var _slides = false;

  /// See [PileColumn.hidden], [PileColumn.slot] and [PileColumn.turn].
  void arrange({
    required int? hidden,
    required PileSlot? slot,
    required int turn,
  }) {
    if (_turn != null && turn != _turn) {
      _slides = true;
      markNeedsLayout();
    }
    if (hidden != _hidden || slot != _slot) markNeedsLayout();
    _turn = turn;
    _hidden = hidden;
    _slot = slot;
  }

  void _moved() {
    markNeedsPaint();
    markNeedsSemanticsUpdate();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _scroll?.addListener(_moved);
    slide.addListener(_moved);
  }

  @override
  void detach() {
    slide.removeListener(_moved);
    _scroll?.removeListener(_moved);
    super.detach();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _PileData) child.parentData = _PileData();
  }

  @override
  void performLayout() {
    double? bottom;
    var index = 0;
    slotTop = null;
    var child = firstChild;
    while (child != null) {
      if (_slot case final slot? when slot.index == index) {
        final top = bottom == null ? 0.0 : bottom + slot.lead;
        slotTop = top;
        bottom = top + slot.height;
      }
      child.layout(
        BoxConstraints.tightFor(width: constraints.maxWidth),
        parentUsesSize: true,
      );
      final data = child.parentData! as _PileData;
      if (index == _hidden) {
        data.offset = Offset(0, bottom ?? 0);
      } else {
        data.offset = Offset(0, bottom == null ? 0 : bottom + _leads[index]);
        bottom = data.offset.dy + child.size.height;
      }
      if (_slides) _slideFrom(child, index);
      index++;
      child = data.nextSibling;
    }
    _slides = false;
    size = constraints.constrain(Size(constraints.maxWidth, bottom ?? 0));
  }

  /// Where [PileColumn.slot] is, from the top of the column.
  double? slotTop;

  /// The place of the child at [index], from the top of the column, without
  /// any slide or pile.
  ({double top, double height}) spotOf(int index) {
    var child = firstChild!;
    for (var i = 0; i < index; i++) {
      child = childAfter(child)!;
    }
    final top = (child.parentData! as _PileData).offset.dy;
    return (top: top, height: child.size.height);
  }

  void _slideFrom(RenderBox child, int index) {
    final data = child.parentData! as _PileData;
    final painted = data.painted;
    data.from = painted == null ? 0 : painted - _place(child, index);
  }

  /// The top of a child on its way to its place.
  double _top(RenderBox child, int index) {
    final place = _place(child, index);
    final from = (child.parentData! as _PileData).from;
    return slide.value == 1 || from == 0
        ? place
        : place + from * (1 - ZMotion.settle.transform(slide.value));
  }

  /// The top of a child while the page is scrolled.
  double _place(RenderBox child, int index) {
    final data = child.parentData! as _PileData;
    final natural = data.offset.dy;
    final scroll = _scroll;
    if (index >= _piled || scroll == null || !scroll.hasViewportDimension) {
      return natural;
    }
    // Held, what follows would still lie over its end when the page stops.
    if (data.whole &&
        scroll.hasContentDimensions &&
        natural + child.size.height > scroll.maxScrollExtent) {
      return natural;
    }
    final pin = math.min(
      math.min(index, _steps) * _step,
      scroll.viewportDimension - child.size.height - _foot,
    );
    return math.max(natural, scroll.pixels + pin);
  }

  void _reveal(RenderBox child) {
    final scroll = _scroll;
    final index = _indexOf(child);
    // A column inside a card of the pile, such as a folder, has no pile.
    if (scroll == null || index >= _piled) return;
    final natural = (child.parentData! as _PileData).offset.dy;
    final target = natural - math.min(index, _steps) * _step;
    if (scroll.pixels <= target) return;
    unawaited(
      scroll.animateTo(target, duration: ZMotion.card, curve: ZMotion.settle),
    );
  }

  /// Where the child at [index] is painted.
  @visibleForTesting
  PilePlace placeOf(RenderBox child, int index) {
    final top = _top(child, index);
    final next = childAfter(child);
    if (index >= _piled || _scroll == null || next == null) {
      return (top: top, scale: 1, seen: null, round: false);
    }
    final card = index + 1 < _piled;
    final height = child.size.height;
    final gap = _top(next, index + 1) - top;
    final rest = card ? height - _under : height + _gap;
    if (gap >= rest - 1) {
      return (top: top, scale: 1, seen: null, round: false);
    }
    return (
      top: top,
      scale: 1 - _shrink * (1 - gap / rest).clamp(0, 1),
      seen: math.max(0, gap + (card ? _under : -_gap)),
      round: !card,
    );
  }

  Matrix4 _transformOf(RenderBox child, PilePlace place) {
    final centre = child.size.width / 2;
    return Matrix4.translationValues(centre, place.top, 0)
      ..scaleByDouble(place.scale, place.scale, 1, 1)
      ..translateByDouble(-centre, 0, 0, 1);
  }

  int _indexOf(RenderBox child) {
    var index = 0;
    for (var other = firstChild; other != child; other = childAfter(other!)) {
      index++;
    }
    return index;
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) =>
      transform.multiply(_transformOf(child, placeOf(child, _indexOf(child))));

  @override
  void paint(PaintingContext context, Offset offset) {
    var index = 0;
    for (var child = firstChild; child != null; child = childAfter(child)) {
      final data = child.parentData! as _PileData;
      if (index == _hidden) {
        data.painted = null;
        index++;
        continue;
      }
      final place = placeOf(child, index++);
      data.painted = place.top;
      _paintChild(context, offset, child, place);
    }
  }

  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) {
    var index = 0;
    visitChildren((child) {
      if (index++ != _hidden) visitor(child);
    });
  }

  void _paintChild(
    PaintingContext context,
    Offset offset,
    RenderBox child,
    PilePlace place,
  ) {
    final seen = place.seen;
    if (seen == null) {
      context.paintChild(child, offset + Offset(0, place.top));
      return;
    }
    if (seen < 1) return;
    context.pushTransform(
      needsCompositing,
      offset,
      _transformOf(child, place),
      (context, offset) {
        void content(PaintingContext context, Offset offset) =>
            context.paintChild(child, offset);
        final width = child.size.width;
        if (place.round) {
          final cut = Rect.fromLTWH(0, 0, width, seen);
          context.pushClipRRect(
            needsCompositing,
            offset,
            cut,
            RRect.fromRectAndRadius(
              cut,
              Radius.circular(math.min(_under, seen / 2)),
            ),
            content,
          );
        } else {
          context.pushClipRect(
            needsCompositing,
            offset,
            Rect.fromLTRB(-_shadow, -_shadow, width + _shadow, seen),
            content,
          );
        }
      },
    );
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    var index = childCount;
    for (var child = lastChild; child != null; child = childBefore(child)) {
      final place = placeOf(child, --index);
      if (index == _hidden) continue;
      final seen = place.seen;
      final hit = result.addWithPaintTransform(
        transform: _transformOf(child, place),
        position: position,
        hitTest: (result, local) =>
            (seen == null || local.dy < seen) &&
            child!.hitTest(result, position: local),
      );
      if (hit) return true;
    }
    return false;
  }
}
