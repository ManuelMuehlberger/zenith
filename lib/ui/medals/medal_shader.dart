import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import 'medal_look.dart';
import 'medal_number.dart';

/// Loads the shader of a medal. Tests replace it to make loading fail.
@visibleForTesting
Future<ui.FragmentProgram> Function(String asset) loadMedalProgram =
    ui.FragmentProgram.fromAsset;

/// What it takes to draw one medal: its shader and its number.
// policy: allow-public-api part of the medal component.
class MedalDrawing {
  MedalDrawing._(this.look, this._shader, this._field);

  static Future<MedalDrawing> load(MedalLook look) async {
    final program = await loadMedalProgram(
      'shaders/medal_${look.shape.name}.frag',
    );
    final field = await medalNumberField(look.number);
    // The cache may drop its picture while this one is still in use.
    return MedalDrawing._(look, program.fragmentShader(), field.clone());
  }

  final MedalLook look;
  final ui.FragmentShader _shader;
  final ui.Image _field;
  final _slots = <String, List<ui.UniformFloatSlot>>{};

  /// Paints the medal into the square of [side] at the origin. A pixel of
  /// the screen is 1 / [pixelRatio] wide. A [zoom] below 1 leaves more room
  /// around it.
  void paint(
    Canvas canvas,
    MedalPose pose, {
    required double side,
    required double pixelRatio,
    double zoom = 1,
  }) {
    // The names keep the places of medal.glsl right.
    _set('uSize', [side, side]);
    _set('uTurn', [-pose.tip, pose.turn]);
    _set('uZoom', [look.zoom * zoom]);
    _set('uSoft', [.5 / pixelRatio]);
    _set('uLobes', [pose.lobes ?? look.lobes]);
    _set('uLayers', [look.layers.toDouble()]);
    _set('uNumber', [look.numberWidth, look.numberY]);
    _set('uGloss', [look.gloss]);
    _set('uShut', [pose.shut]);
    _set('uFly', [pose.fly]);
    _set('uWave', [pose.wave, pose.phase]);
    _set('uSunY', [pose.sunY]);
    _set('uInk', _rgb(look.ink));
    _set('uSun', _rgb(look.sun));
    _set('uNumberInk', _rgb(look.numberInk));
    for (var i = 0; i < 6; i++) {
      final tone = i < look.tones.length ? look.tones[i] : look.tones.last;
      _set('uTone$i', [..._rgb(tone), 1]);
    }
    // The only picture the shader reads.
    _shader.setImageSampler(0, _field, filterQuality: FilterQuality.low);
    canvas.drawRect(Offset.zero & Size.square(side), Paint()..shader = _shader);
  }

  List<double> _rgb(Color color) => [color.r, color.g, color.b];

  void _set(String name, List<double> values) {
    // Looked up once, a turning medal sets them in every frame.
    final slots = _slots[name] ??= [
      for (var i = 0; i < values.length; i++) _shader.getUniformFloat(name, i),
    ];
    for (final (index, value) in values.indexed) {
      slots[index].set(value);
    }
  }

  void dispose() {
    _shader.dispose();
    _field.dispose();
  }
}
