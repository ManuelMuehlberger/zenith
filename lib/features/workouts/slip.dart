import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

/// A card in a folder. At 0 only its upper edge shows, without any content,
/// at 1 all of it, and in between it grows.
class Slip extends StatelessWidget {
  const Slip({required this.reveal, required this.child, super.key});
  final Animation<double> reveal;
  final Widget child;

  /// What shows of a card in a closed folder.
  static const edge = 42.0;

  /// How many cards peek out of a closed folder, so that a full one stays
  /// small.
  static const peeks = 4;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: reveal,
    child: child,
    builder: (context, child) => reveal.value == 0
        ? const SizedBox(height: edge)
        : _Grow(reveal.value, child: child),
  );
}

class _Grow extends SingleChildRenderObjectWidget {
  const _Grow(this.amount, {super.child});
  final double amount;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderGrow(amount);

  @override
  void updateRenderObject(BuildContext context, _RenderGrow renderObject) =>
      renderObject.amount = amount;
}

/// As high as [Slip.edge] and [amount] of the way to the height of the child,
/// which is cut off there.
class _RenderGrow extends RenderProxyBox {
  _RenderGrow(this._amount);

  double _amount;
  set amount(double value) {
    if (value == _amount) return;
    _amount = value;
    markNeedsLayout();
  }

  @override
  void performLayout() {
    child!.layout(constraints.loosen(), parentUsesSize: true);
    final full = child!.size.height;
    size = constraints.constrain(
      Size(constraints.maxWidth, Slip.edge + (full - Slip.edge) * _amount),
    );
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    layer = context.pushClipRect(
      needsCompositing,
      offset,
      Offset.zero & size,
      super.paint,
      oldLayer: layer as ClipRectLayer?,
    );
  }

  @override
  Rect describeApproximatePaintClip(RenderObject child) => Offset.zero & size;

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) =>
      size.contains(position) && super.hitTest(result, position: position);
}
