import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import '../../theme/zenith_tokens.dart';

/// A column whose children may overlap, each painted above the ones before.
///
/// The first [piled] of them slide under each other: they stay near the top
/// while the page scrolls and the next one moves over them, as `pile` in the
/// prototype does. Only the paint changes while scrolling, so nothing is built
/// or laid out again.
class PileColumn extends MultiChildRenderObjectWidget {
  const PileColumn({
    required this.leads,
    this.piled = 0,
    super.children,
    super.key,
  });

  /// The room before each child, one for each. Negative overlaps the one
  /// before.
  final List<double> leads;
  final int piled;

  /// Scrolls back to the piled card around [context] when it is held at the
  /// top, so that what it shows once opened is not under the next ones.
  static void reveal(BuildContext context) {
    var child = context.findRenderObject();
    while (child != null && child.parent is! RenderPile) {
      child = child.parent;
    }
    if (child is RenderBox) (child.parent! as RenderPile)._reveal(child);
  }

  ScrollPosition? _scrollOf(BuildContext context) =>
      piled == 0 || ZMotion.calm(context)
      ? null
      : Scrollable.maybeOf(context)?.position;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      RenderPile(leads: leads, piled: piled, scroll: _scrollOf(context));

  @override
  void updateRenderObject(BuildContext context, RenderPile renderObject) =>
      renderObject
        ..leads = leads
        ..piled = piled
        ..scroll = _scrollOf(context);
}

class _PileData extends ContainerBoxParentData<RenderBox> {}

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
  }) : _leads = leads,
       _piled = piled,
       _scroll = scroll;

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

  void _moved() {
    markNeedsPaint();
    markNeedsSemanticsUpdate();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _scroll?.addListener(_moved);
  }

  @override
  void detach() {
    _scroll?.removeListener(_moved);
    super.detach();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _PileData) child.parentData = _PileData();
  }

  @override
  void performLayout() {
    var bottom = 0.0;
    var index = 0;
    var child = firstChild;
    while (child != null) {
      child.layout(
        BoxConstraints.tightFor(width: constraints.maxWidth),
        parentUsesSize: true,
      );
      final data = child.parentData! as _PileData;
      data.offset = Offset(0, bottom + _leads[index]);
      bottom = data.offset.dy + child.size.height;
      index++;
      child = data.nextSibling;
    }
    size = constraints.constrain(Size(constraints.maxWidth, bottom));
  }

  /// The top of a child while the page is scrolled.
  double _top(RenderBox child, int index) {
    final natural = (child.parentData! as _PileData).offset.dy;
    final scroll = _scroll;
    if (index >= _piled || scroll == null || !scroll.hasViewportDimension) {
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
      _paintChild(context, offset, child, placeOf(child, index++));
    }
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
