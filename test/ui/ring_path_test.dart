import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/ui/ring_path.dart';

import '../helpers/oval.dart';

const _center = Offset(100, 100);

Future<List<int>> _alphas(WidgetTester tester, Path path) async {
  final recorder = ui.PictureRecorder();
  Canvas(recorder).drawPath(
    path,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 30,
  );
  final picture = recorder.endRecording();
  final bytes = (await tester.runAsync(() async {
    final image = await picture.toImage(200, 200);
    final data = await image.toByteData();
    image.dispose();
    return data!.buffer.asUint8List();
  }))!;
  picture.dispose();
  return [for (var i = 3; i < bytes.length; i += 4) bytes[i]];
}

void main() {
  final oval = Path()..addOval(Rect.fromCircle(center: _center, radius: 60));

  test('it is one closed line that the engine takes for no oval', () {
    final ring = ringPath(_center, 60);
    final line = ring.computeMetrics().single;

    expect(line.isClosed, isTrue);
    expect(line.length, closeTo(2 * math.pi * 60, 1));
    expect(drawnAsOval(ring), isFalse);
    // The check itself sees an oval.
    expect(drawnAsOval(oval), isTrue);
  });

  testWidgets('it looks like a circle, also where its halves meet', (
    tester,
  ) async {
    final ring = await _alphas(tester, ringPath(_center, 60));
    final circle = await _alphas(tester, oval);

    for (var i = 0; i < circle.length; i++) {
      expect(ring[i], closeTo(circle[i], 40), reason: '${i % 200} ${i ~/ 200}');
    }
    // Both meeting points, over the whole width of the line.
    for (var x = 27; x < 73; x++) {
      for (final y in [99, 100]) {
        expect(ring[y * 200 + x], closeTo(circle[y * 200 + x], 8));
        expect(ring[y * 200 + 199 - x], closeTo(circle[y * 200 + 199 - x], 8));
      }
    }
  });
}
