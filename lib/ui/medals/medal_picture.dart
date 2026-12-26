import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:logging/logging.dart';
import 'package:material_ui/material_ui.dart';

import '../../theme/palettes.dart';
import 'medal_look.dart';
import 'medal_shader.dart';

final _log = Logger('MedalPicture');

/// The medal is drawn this much larger and scaled down, for smooth edges.
const _over = 2;

/// A medal at rest as a picture, so that the image cache holds it.
// policy: allow-public-api part of the medal component.
@immutable
class MedalPicture extends ImageProvider<MedalPicture> {
  const MedalPicture(
    this.look, {
    required this.size,
    required this.pixelRatio,
    this.shadow = true,
    this.shadows = ShadowTones.light,
  });
  final MedalLook look;

  /// The side of the medal. The picture is [marginFor] larger on every side.
  final double size;
  final double pixelRatio;
  final bool shadow;

  /// Of the appearance the medal is shown in.
  final ShadowTones shadows;

  /// The room the shadow needs around the medal.
  static double marginFor({required bool shadow}) {
    if (!shadow) return 0;
    // As far in both appearances.
    final cast = ShadowTones.light.medal.single;
    return cast.offset.dy + cast.blurRadius;
  }

  @override
  Future<MedalPicture> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(
    MedalPicture key,
    ImageDecoderCallback decode,
  ) => OneFrameImageStreamCompleter(_load());

  Future<ImageInfo> _load() async {
    try {
      final drawing = await MedalDrawing.load(look);
      final medal = await _medal(drawing);
      drawing.dispose();
      final image = shadow ? await _withShadow(medal) : medal;
      return ImageInfo(image: image, scale: pixelRatio);
    } catch (error, stack) {
      _log.warning('A medal could not be drawn', error, stack);
      // So that the next one tries again.
      scheduleMicrotask(() => PaintingBinding.instance.imageCache.evict(this));
      rethrow;
    }
  }

  int get _pixels => (size * pixelRatio).round();

  Future<ui.Image> _medal(MedalDrawing drawing) async {
    final large = await _picture(_pixels * _over, (canvas) {
      canvas.scale(_pixels * _over / size);
      drawing.paint(
        canvas,
        look.rest,
        side: size,
        pixelRatio: _pixels * _over / size,
      );
    });
    final small = await _picture(_pixels, (canvas) {
      _place(canvas, large, Offset.zero & Size.square(_pixels.toDouble()));
    });
    large.dispose();
    return small;
  }

  Future<ui.Image> _withShadow(ui.Image medal) async {
    final cast = shadows.medal.single;
    final margin = (marginFor(shadow: true) * pixelRatio).round();
    final at =
        Offset(margin.toDouble(), margin.toDouble()) &
        Size.square(_pixels.toDouble());
    final sigma = cast.blurSigma * pixelRatio;
    final image = await _picture(_pixels + 2 * margin, (canvas) {
      _place(
        canvas,
        medal,
        at.shift(cast.offset * pixelRatio),
        Paint()
          ..colorFilter = ColorFilter.mode(cast.color, BlendMode.srcIn)
          ..imageFilter = ui.ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
      );
      _place(canvas, medal, at);
    });
    medal.dispose();
    return image;
  }

  void _place(Canvas canvas, ui.Image image, Rect area, [Paint? paint]) {
    canvas.drawImageRect(
      image,
      Offset.zero & Size(image.width.toDouble(), image.height.toDouble()),
      area,
      (paint ?? Paint())..filterQuality = FilterQuality.low,
    );
  }

  Future<ui.Image> _picture(int side, void Function(Canvas) draw) async {
    final recorder = ui.PictureRecorder();
    draw(Canvas(recorder));
    final picture = recorder.endRecording();
    final image = await picture.toImage(side, side);
    picture.dispose();
    return image;
  }

  @override
  bool operator ==(Object other) =>
      other is MedalPicture &&
      other.look == look &&
      other.size == size &&
      other.pixelRatio == pixelRatio &&
      other.shadow == shadow &&
      other.shadows == shadows;

  @override
  int get hashCode => Object.hash(look, size, pixelRatio, shadow, shadows);
}
