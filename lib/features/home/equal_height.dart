import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

/// Children side by side, equally wide and as high as the highest. It lays
/// them out twice instead of asking for intrinsic sizes, which the muscle
/// figure must not be asked for.
class EqualHeightRow extends MultiChildRenderObjectWidget {
  const EqualHeightRow({required this.gap, required super.children, super.key});
  final double gap;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderRow(gap);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) =>
      (renderObject as _RenderRow).gap = gap;
}

class _Place extends ContainerBoxParentData<RenderBox> {}

class _RenderRow extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _Place>,
        RenderBoxContainerDefaultsMixin<RenderBox, _Place> {
  _RenderRow(this._gap);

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
    final width = (constraints.maxWidth - _gap * (childCount - 1)) / childCount;
    var height = 0.0;
    for (var child = firstChild; child != null; child = childAfter(child)) {
      child.layout(BoxConstraints.tightFor(width: width), parentUsesSize: true);
      height = math.max(height, child.size.height);
    }
    var x = 0.0;
    for (var child = firstChild; child != null; child = childAfter(child)) {
      // Not a tight height: then a child that changes would keep its old one
      // instead of asking the row to measure again.
      child.layout(
        BoxConstraints(minWidth: width, maxWidth: width, minHeight: height),
        parentUsesSize: true,
      );
      (child.parentData! as _Place).offset = Offset(x, 0);
      x += width + _gap;
    }
    size = constraints.constrain(Size(constraints.maxWidth, height));
  }

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}
