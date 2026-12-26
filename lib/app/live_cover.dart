import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/cover.dart';
import '../theme/palettes.dart';
import '../ui/cover/cover_painting.dart';
import '../ui/cover/cover_photo.dart';

/// The side of the picture in pixels. An iPhone refuses a live card with a
/// picture larger than its place, 48 points of three pixels each.
int get liveCoverPixels =>
    defaultTargetPlatform == TargetPlatform.android ? 216 : 144;

/// The cover as a square PNG without round corners, which the phone cuts. An own
/// picture lies in [folder]. A missing one gives the drawn style.
Future<Uint8List?> drawLiveCover(CoverSpec spec, String? folder) async {
  final photo = await _photoOf(spec, folder);
  final cover = PreparedCover.of(spec);
  final side = liveCoverPixels.toDouble();
  final recorder = ui.PictureRecorder();
  paintCoverSurface(
    Canvas(recorder),
    Rect.fromLTWH(0, 0, side, side),
    0,
    background: photo == null
        ? cover.art.background
        // The phone draws the card around it, in light and dark.
        : CoverTones.light.looks[spec.color.index].background,
    ghost: photo == null && cover.art.ghost,
    content: (canvas) {
      if (photo != null) return paintCoverPhoto(canvas, photo);
      for (var step = 0; step < cover.art.steps; step++) {
        cover.paintStep(canvas, step);
      }
    },
  );
  final picture = recorder.endRecording();
  final image = await picture.toImage(liveCoverPixels, liveCoverPixels);
  picture.dispose();
  photo?.dispose();
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return data?.buffer.asUint8List();
}

Future<ui.Image?> _photoOf(CoverSpec spec, String? folder) async {
  final name = spec.image;
  if (name == null || folder == null) return null;
  try {
    final codec = await CoverPhoto(
      '$folder/$name',
      pixels: liveCoverPixels,
    ).decode();
    final frame = await codec.getNextFrame();
    codec.dispose();
    return frame.image;
  } on Object {
    return null;
  }
}
