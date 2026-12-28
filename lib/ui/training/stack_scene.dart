import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../theme/palettes.dart';
import '../solid/light.dart';
import '../solid/mesh.dart';
import '../solid/solid_canvas.dart';
import '../solid/space.dart';
import 'plate_drawings.dart';
import 'solid_plates.dart';

/// How a weight stack moves: what hangs on the pin comes down, the pin comes
/// out, the plates run past it, the pin slides in, and what hangs on it lifts
/// off.
// policy: allow-public-api shared by the picker and its drawing
class StackMotion {
  StackMotion(int place) : _goal = place, _hung = place, at = place.toDouble();

  /// The place of the chosen plate, -1 for the head above the first one.
  int get goal => _goal;
  int _goal;

  /// The lowest plate that hangs on the pin. It stays the old one until that
  /// has come down and the pin is out.
  int get hung => _hung;
  int _hung;

  /// The place that the pin is at.
  double at;

  /// How far the pin is in, from 0 to 1.
  double pin = 1;

  /// How far the plates down to [hung] are lifted.
  double lift = _lifted;
  static const _lifted = .4;

  /// Whether a finger moves the stack. Then the pin stays out.
  bool held = false;

  void go(int place, {bool still = false}) {
    _goal = place;
    if (still) _rest();
  }

  void _rest() {
    _hung = _goal;
    at = _goal.toDouble();
    pin = 1;
    lift = _lifted;
  }

  /// Goes [share] of the way that is left. False once everything is in place.
  bool step(double share) {
    if (held || _hung != _goal || (_goal - at).abs() > .03) {
      _loosen(share);
    } else {
      pin += min(1 - pin, share * .42);
      if (pin > .97) lift += (_lifted - lift) * min(1, share * 1.1);
    }
    if (pin < .35 && lift == 0) _hung = _goal;
    final left = _goal - at;
    if (pin < .35 || left.abs() < .001) {
      at += left * min(1, share * 1.1);
      if (left.abs() < .004) at = _goal.toDouble();
    }
    // A held stack can sit still with the pin out. Moving or releasing
    // the finger starts the ticker again.
    if (held) return pin != 0 || lift != 0 || at != _goal;
    if (_hung != _goal || left.abs() > .03) return true;
    if (pin < 1 || (_lifted - lift).abs() >= .004) return true;
    _rest();
    return false;
  }

  /// Only a stack that lies lets the pin go.
  void _loosen(double share) {
    lift -= min(lift, max(share * .25, lift * share * 2.5));
    if (lift < .15) pin -= min(pin, share * .75);
  }
}

/// A weight stack close up, with the pin in the middle.
// policy: allow-public-api drawing of the machine picker
class StackScene extends PickerDrawing {
  StackScene({
    required this.motion,
    required this.count,
    required this.label,
    required this.numbers,
    this.tones = PickerTones.light,
    double height = 380,
    super.repaint,
  }) : super(height);
  final StackMotion motion;

  /// How many plates there are.
  final int count;

  /// What is written on the plate at a place.
  final String Function(int place) label;
  final SolidNumbers numbers;
  final PickerTones tones;

  /// The way from one plate to the next, in the drawing.
  static const pitch = _pitch * 659.8 / 15.6;
  static const _pitch = 1.12;
  static const _thick = 1.06;
  static const _hole = 1.3;
  static const _face = .8;

  late final _camera = Camera(
    eye: const Vec(0, .9, 16),
    target: const Vec(0, 0, 0),
    focus: 659.8,
    middle: Offset(195, height / 2),
  );
  static final _all = Pose.turnY(-.46);
  static final _block = Mesh.block(4.6, _thick, 1.6);
  static final _ring = Mesh.turned(const [
    (.27, -.03, 0),
    (.27, .03, .02),
    (.18, .03, 0),
  ], sides: 32);
  static final _knob = Mesh.turned(const [
    (.1, -.2, 0),
    (.34, -.2, .1),
    (.5, .05, .14),
    (.42, .34, .14),
    (0, .4, .1),
  ], sides: 40);
  static final _band = Mesh.ring(.485, .06);

  /// The place of the plate that is seen at [at].
  int placeAt(Offset at) {
    final high = (height / 2 - at.dy) / pitch * _pitch + .1;
    final hung = motion.hung;
    final lifted = (motion.at - (high - motion.lift) / _pitch).round();
    if (lifted <= hung) return max(-1, lifted);
    return max(hung + 1, (motion.at - high / _pitch).round());
  }

  /// How high the middle of the plate at [place] stands.
  double heightOf(int place) =>
      -(place - motion.at) * _pitch +
      (place <= motion.hung ? motion.lift : 0) -
      .1;

  /// Where the rails are seen: from below what hangs on the pin to the top of
  /// the next plate. Null while the plates lie on each other.
  (double, double)? get rails {
    if (motion.lift < .01) return null;
    final from = heightOf(motion.hung) - _thick / 2;
    // Below the last plate nothing covers them.
    if (motion.hung >= count - 1) return (from, from - 9);
    return (from, heightOf(motion.hung + 1) + _thick / 2);
  }

  @override
  void draw(Canvas canvas, double end) {
    final solid = SolidCanvas(canvas, _camera);
    final reach = height / 2 / pitch + 1;
    final first = max(-1, (motion.at - reach).floor());
    final last = min(count - 1, (motion.at + reach).ceil());
    // Seen from above are the plates below the eye, from below those above it.
    // What is further away from the eye is covered by its neighbour.
    final above = [
      for (var place = first; place <= last; place++)
        if (_seenFromBelow(place)) place,
    ];
    final hung = motion.hung;
    if (first == -1) _cable(solid);
    for (final place in above) {
      _plate(solid, place);
      if (place == hung && _seenFromBelow(hung + 1)) _rails(solid);
    }
    for (var place = last; place >= first + above.length; place--) {
      if (place == hung) _rails(solid);
      _plate(solid, place);
    }
    // They hang from a plate seen from below onto one seen from above.
    if (_seenFromBelow(hung) && !_seenFromBelow(hung + 1)) _rails(solid);
    _pin(solid);
  }

  bool _seenFromBelow(int place) => heightOf(place) > _camera.eye.y;

  /// What pulls the head up.
  void _cable(SolidCanvas solid) => solid.solid(
    Parts.rod,
    _all.moved(0, heightOf(-1), 0) * Pose.turnX(-pi / 2) * Pose.size(.14, 9),
    Parts.steel,
  );

  void _rails(SolidCanvas solid) {
    final seen = rails;
    if (seen == null) return;
    final (from, to) = seen;
    for (final x in const [-1.85, 1.85]) {
      solid.solid(
        Parts.rod,
        _all.moved(x, from, -.2) *
            Pose.turnX(pi / 2) *
            Pose.size(.13, from - to),
        Parts.steel,
      );
    }
  }

  /// What is chosen has the accent. While the pin is out it is not sure yet.
  double _chosen(int place) {
    if (motion.pin > .55) return place <= motion.hung ? 1 : 0;
    return place <= motion.at + .01 ? .5 : 0;
  }

  void _plate(SolidCanvas solid, int place) {
    final pose = _all.moved(0, heightOf(place), 0);
    final head = place < 0;
    final face = pose.moved(0, 0, _face + .006);
    final colour = head
        ? tones.solidDark
        : Color.lerp(
            PlatePalette.solidIdle,
            PlatePalette.solidAccent,
            _chosen(place),
          )!;
    solid
      ..solid(_block, pose, Stuff(colour))
      ..flat(
        face,
        (canvas) => canvas.drawCircle(
          const Offset(_hole, 0),
          .22,
          Paint()..color = PlatePalette.solidInk,
        ),
      )
      ..solid(_ring, pose.moved(_hole, 0, _face + .01), Parts.steel);
    if (head) return;
    numbers.paint(
      solid,
      face,
      label(place),
      high: .74,
      colour: PlatePalette.solidInk,
      at: const Offset(-2.02, 0),
      fromLeft: true,
    );
  }

  void _pin(SolidCanvas solid) {
    final out = 1 - motion.pin * motion.pin * (3 - 2 * motion.pin);
    final y = motion.lift - .1 + out * .12;
    final middle = .62 + out * 2.15;
    final pose = _all.moved(_hole, y, 0) * Pose.turnZ(out * 1.2);
    final from = max(_face, middle - 1.25);
    solid.canvas.drawPath(
      _camera.disc(_all.moved(_hole + .12, y - .22, _face + .02), .5),
      Paint()
        ..color = tones.solidContact
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
    );
    solid
      ..solid(
        Parts.rod,
        pose.moved(0, 0, from) * Pose.size(.135, middle + 1.2 - from),
        Parts.steel,
      )
      ..solid(_knob, pose.moved(0, 0, middle + 1.3), Parts.rubber(tones))
      ..solid(_band, pose.moved(0, 0, middle + 1.33), Parts.accent);
  }

  @override
  bool shouldRepaint(StackScene old) => true;
}
