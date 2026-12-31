import 'dart:ui';

int _bytes(void Function(Canvas canvas) draw) {
  final recorder = PictureRecorder();
  draw(Canvas(recorder));
  final picture = recorder.endRecording();
  final bytes = picture.approximateBytesUsed;
  picture.dispose();
  return bytes;
}

/// Whether the engine takes [path] for an oval and, stroked, records it as one
/// instead of as a path. Only the size of the recording tells the two apart.
bool drawnAsOval(Path path) {
  final paint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 4;
  return _bytes((canvas) => canvas.drawPath(path, paint)) ==
      _bytes((canvas) => canvas.drawOval(path.getBounds(), paint));
}
