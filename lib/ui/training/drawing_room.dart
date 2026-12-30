import 'dart:math';

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import '../../theme/zenith_tokens.dart';

/// The gap below a drawing and half of the control under it.
const _peek = 14 + ZSize.touch / 2;

/// A drawing with its controls below, which gets the height that is left of
/// [room], from [least] to [most].
///
/// Where not even [least] is left, the sheet scrolls, and the height is such
/// that the first control below is cut in half, as a sign that there is more.
/// The other parts are measured, so that every text size is right.
// policy: allow-public-api shared by the weight pickers
class DrawingRoom extends MultiChildRenderObjectWidget {
  DrawingRoom({
    required this.room,
    required this.least,
    required this.most,
    required Widget drawing,
    required Widget below,
    Widget? above,
    super.key,
  }) : super(children: [drawing, below, ?above]);
  final double room;
  final double least;
  final double most;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderDrawingRoom(room, least, most);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) =>
      (renderObject as _RenderDrawingRoom).change(room, least, most);
}

class _Part extends ContainerBoxParentData<RenderBox> {}

class _RenderDrawingRoom extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _Part>,
        RenderBoxContainerDefaultsMixin<RenderBox, _Part> {
  _RenderDrawingRoom(this._room, this._least, this._most);
  double _room;
  double _least;
  double _most;

  void change(double room, double least, double most) {
    if (room == _room && least == _least && most == _most) return;
    _room = room;
    _least = least;
    _most = most;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _Part) child.parentData = _Part();
  }

  double _height(double above, double below) {
    final free = _room - above - below;
    if (free >= _least) return min(free, _most);
    return (_room - above - _peek).clamp(_least, _most);
  }

  @override
  void performLayout() {
    final width = BoxConstraints.tightFor(width: constraints.maxWidth);
    final drawing = firstChild!;
    final below = childAfter(drawing)!;
    final above = childAfter(below);
    below.layout(width, parentUsesSize: true);
    above?.layout(width, parentUsesSize: true);
    final top = above?.size.height ?? 0;
    final high = _height(top, below.size.height);
    drawing.layout(width.tighten(height: high), parentUsesSize: true);
    (drawing.parentData! as _Part).offset = Offset(0, top);
    (below.parentData! as _Part).offset = Offset(0, top + high);
    size = constraints.constrain(
      Size(constraints.maxWidth, top + high + below.size.height),
    );
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);
}
