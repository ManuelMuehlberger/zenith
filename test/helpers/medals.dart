import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/ui/medals.dart';
import 'package:zenith/ui/medals/medal_number.dart';

/// Lets the medals on screen load and draw, which takes real time. On a busy
/// computer it can take longer than [rounds], so it goes on until each medal
/// that turns is there.
Future<void> drawMedals(WidgetTester tester, {int rounds = 12}) async {
  for (var round = 0; round < rounds || _waiting(round); round++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 60)),
    );
    await tester.pump();
  }
}

/// Up to about ten seconds.
bool _waiting(int round) =>
    round < 160 &&
    find
        .descendant(
          of: find.byType(TurningMedal),
          matching: find.byType(CustomPaint),
        )
        .evaluate()
        .any((e) => _isEmpty((e.widget as CustomPaint).painter));

/// The painter is private to the medal, its drawing is null until loaded.
bool _isEmpty(CustomPainter? painter) =>
    painter.runtimeType.toString() == '_LivePainter' &&
    // ignore: avoid_dynamic_calls
    (painter as dynamic).drawing.value == null;

/// Call once in main, so that no test waits for the fields of another.
void forgetMedalsAfterEach() => tearDown(forgetMedalNumbers);
