import 'dart:async';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/dumbbells.dart';
import '../../domain/profile.dart';
import '../../domain/wording.dart';
import '../../theme/palettes.dart';
import '../../theme/zenith_tokens.dart';
import '../press.dart';
import 'dumbbell_scene.dart';
import 'solid_motion.dart';
import 'solid_plates.dart';

const _shortest = 190.0;

/// What stands below the drawing.
const _below = 6 + ZSize.touch;

/// A dumbbell that rolls along a ruler. It stops only at the sizes of the gym.
class DumbbellPicker extends StatefulWidget {
  const DumbbellPicker({
    required this.kg,
    required this.unit,
    required this.onChanged,
    this.dumbbells,
    this.onSizes,
    this.room = double.infinity,
    super.key,
  });
  final double kg;
  final WeightUnit unit;
  final ValueChanged<double> onChanged;

  /// The sizes of the gym, or the usual ones.
  final Dumbbells? dumbbells;

  /// Opens the sizes of the gym.
  final VoidCallback? onSizes;

  /// The height there is for the picker.
  final double room;

  @override
  State<DumbbellPicker> createState() => _DumbbellPickerState();
}

class _DumbbellPickerState extends State<DumbbellPicker>
    with SingleTickerProviderStateMixin {
  final _numbers = SolidNumbers();
  final _drag = PlaceDrag(DumbbellScene.pitch);
  late List<DumbbellMark> _marks = _marksOf(widget);
  late double _at = _chosen.toDouble();
  late final _motion = SolidMotion(this, _step);

  static double _shown(DumbbellPicker of) => shownWeight(of.kg, of.unit);

  /// The sizes, with the weight that is shown among them also when it is none
  /// of them.
  static List<DumbbellMark> _marksOf(DumbbellPicker of) {
    final dumbbells = of.dumbbells ?? Dumbbells.usual(of.unit);
    return [
      for (final size in {
        ...dumbbells.sizes(of.unit),
        _shown(of),
      }.toList()..sort())
        (
          shown: size,
          kg: size / weightIn(1, of.unit),
          own: dumbbells.own.contains(size),
        ),
    ];
  }

  int get _chosen {
    final shown = _shown(widget);
    return max(0, _marks.indexWhere((mark) => mark.shown == shown));
  }

  bool _step() {
    final left = _chosen - _at;
    if (left.abs() < .002) {
      _at = _chosen.toDouble();
      return false;
    }
    _at += left * SolidMotion.share;
    return true;
  }

  @override
  void didUpdateWidget(DumbbellPicker old) {
    super.didUpdateWidget(old);
    final before = _marks;
    _marks = _marksOf(widget);
    if (old.unit != widget.unit || ZMotion.calm(context)) {
      _at = _chosen.toDouble();
      _motion.redraw();
      return;
    }
    if (before.length != _marks.length) _at = _sameSpot(before);
    _motion.start();
  }

  /// Where the dumbbell lies among the new marks when one came or went.
  double _sameSpot(List<DumbbellMark> before) {
    final near = before[_at.round().clamp(0, before.length - 1)].shown;
    final place = _marks.where((mark) => mark.shown < near).length;
    return min(place + _at - _at.round(), _marks.length - 1);
  }

  @override
  void dispose() {
    _motion.dispose();
    _numbers.dispose();
    super.dispose();
  }

  void _pick(int place) {
    final next = place.clamp(0, _marks.length - 1);
    if (next == _chosen) return;
    unawaited(HapticFeedback.lightImpact());
    widget.onChanged(_marks[next].kg);
  }

  /// The dumbbell goes against the finger: to the left leads to the heavier
  /// ones.
  void _go(int places) {
    if (places != 0) _pick(_chosen - places);
  }

  void _tap(Offset at) => _pick(
    (_at + (at.dx - DumbbellScene.middle) / DumbbellScene.pitch).round(),
  );

  Widget _ruler() {
    final chosen = _chosen;
    String weight(int place) {
      final shown = _marks[place.clamp(0, _marks.length - 1)].shown;
      return '${numberText(shown)} ${widget.unit.name}';
    }

    final scene = DumbbellScene(
      marks: _marks,
      at: () => _at,
      numbers: _numbers,
      tones: context.art.pickers,
      ink: context.z.ink,
      repaint: _motion,
    );
    return Semantics(
      container: true,
      slider: true,
      label: 'Dumbbell',
      value: weight(chosen),
      increasedValue: weight(chosen + 1),
      decreasedValue: weight(chosen - 1),
      onIncrease: () => _pick(chosen + 1),
      onDecrease: () => _pick(chosen - 1),
      excludeSemantics: true,
      child: SizedBox(
        height: (widget.room - _below).clamp(_shortest, DumbbellScene.high),
        child: LayoutBuilder(
          builder: (context, room) => GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapUp: (tap) =>
                _tap(scene.inside(tap.localPosition, room.biggest)),
            onHorizontalDragStart: (_) => _drag
              ..pitch = DumbbellScene.pitch * scene.scaleIn(room.biggest)
              ..start(),
            onHorizontalDragUpdate: (way) => _go(_drag.move(way.delta.dx)),
            onHorizontalDragEnd: (end) =>
                _go(_drag.flick(end.primaryVelocity ?? 0)),
            child: RepaintBoundary(
              child: CustomPaint(size: Size.infinite, painter: scene),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _ruler(),
      const SizedBox(height: 6),
      ConstrainedBox(
        constraints: const BoxConstraints(minHeight: ZSize.touch),
        child: Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          children: [
            Text(
              'For one dumbbell',
              style: ZText.small.copyWith(color: context.z.inkSoft),
            ),
            if (widget.onSizes case final open?) _SizesButton(onTap: open),
          ],
        ),
      ),
    ],
  );
}

class _SizesButton extends StatelessWidget {
  const _SizesButton({required this.onTap});
  final VoidCallback onTap;

  static const _label = 'Your dumbbells';

  @override
  Widget build(BuildContext context) => ZTap(
    label: _label,
    corner: ZSize.touch / 2,
    onTap: onTap,
    child: Container(
      constraints: const BoxConstraints(minHeight: ZSize.touch),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: ShapeDecoration(
        color: context.z.fill,
        shape: const StadiumBorder(),
      ),
      child: Center(
        widthFactor: 1,
        heightFactor: 1,
        child: Text(
          _label,
          style: ZText.smallStrong.copyWith(color: context.z.ink),
        ),
      ),
    ),
  );
}
