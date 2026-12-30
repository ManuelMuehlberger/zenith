import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/ui/training/drawing_room.dart';

import '../../helpers/redesign_checks.dart';

const _drawing = Key('drawing');
const _below = Key('below');

Future<double> _height(
  WidgetTester tester,
  double room, {
  double above = 0,
  bool endsInControl = false,
}) async {
  await pumpZ(
    tester,
    SingleChildScrollView(
      child: DrawingRoom(
        room: room,
        least: 100,
        most: 300,
        above: above == 0 ? null : SizedBox(height: above),
        endsInControl: endsInControl,
        drawing: const SizedBox.expand(key: _drawing),
        below: const SizedBox(key: _below, height: 120),
      ),
    ),
  );
  expect(
    tester.getTopLeft(find.byKey(_below)).dy,
    tester.getBottomLeft(find.byKey(_drawing)).dy,
  );
  return tester.getSize(find.byKey(_drawing)).height;
}

void main() {
  testWidgets('the drawing takes what the other parts leave', (tester) async {
    expect(await _height(tester, 500), 300);
    expect(await _height(tester, 320), 200);
    expect(await _height(tester, 320, above: 50), 150);
  });

  testWidgets('with too little room the first control below is cut in half', (
    tester,
  ) async {
    // 14 of gap and half of a control under the drawing.
    expect(await _height(tester, 180), 144);
    expect(await _height(tester, 230, above: 50), 144);
    expect(await _height(tester, 100), 100);
  });

  testWidgets('rather the last row of buttons is cut in half', (tester) async {
    expect(await _height(tester, 230, endsInControl: true), 110);
    expect(await _height(tester, 200, endsInControl: true), 102);
    // That would leave too little for the drawing.
    expect(await _height(tester, 180, endsInControl: true), 144);
  });
}
