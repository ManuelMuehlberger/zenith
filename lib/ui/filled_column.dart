import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

/// Children below each other, as wide as there is room. When they are less high
/// than the least height that is asked for, the one at [fills] takes the rest.
/// Unlike with `Expanded` they may be higher, so that a page can scroll.
// policy: allow-public-api shared by pages and cards
class FilledColumn extends MultiChildRenderObjectWidget {
  const FilledColumn({
    required super.children,
    this.fills = 0,
    this.gap = 0,
    super.key,
  });
  final int fills;
  final double gap;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderFilledColumn(fills, gap);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) {
    if (renderObject case final _RenderFilledColumn column) {
      column
        ..fills = fills
        ..gap = gap;
    }
  }
}

class _Place extends ContainerBoxParentData<RenderBox> {}

class _RenderFilledColumn extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _Place>,
        RenderBoxContainerDefaultsMixin<RenderBox, _Place> {
  _RenderFilledColumn(this._fills, this._gap);

  int _fills;
  set fills(int value) {
    if (value == _fills) return;
    _fills = value;
    markNeedsLayout();
  }

  double _gap;
  set gap(double value) {
    if (value == _gap) return;
    _gap = value;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _Place) child.parentData = _Place();
  }

  @override
  void performLayout() {
    final width = constraints.maxWidth;
    final children = getChildrenAsList();
    var others = _gap * math.max(0, children.length - 1);
    for (final (index, child) in children.indexed) {
      if (index == _fills) continue;
      child.layout(BoxConstraints.tightFor(width: width), parentUsesSize: true);
      others += child.size.height;
    }
    var top = 0.0;
    for (final (index, child) in children.indexed) {
      if (index == _fills) {
        child.layout(
          BoxConstraints(
            minWidth: width,
            maxWidth: width,
            minHeight: math.max(0, constraints.minHeight - others),
          ),
          parentUsesSize: true,
        );
      }
      if (child.parentData case final _Place place) {
        place.offset = Offset(0, top);
      }
      top += child.size.height + _gap;
    }
    size = constraints.constrain(
      Size(width, children.isEmpty ? 0 : top - _gap),
    );
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);
}
