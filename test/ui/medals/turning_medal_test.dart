import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/ui/medals.dart';
import 'package:zenith/ui/medals/medal_shader.dart';
import 'package:zenith/ui/medals/turning_medal.dart';

import '../../helpers/medals.dart';
import '../../helpers/redesign_checks.dart';

TurningMedalState _state(WidgetTester tester) =>
    tester.state(find.byType(TurningMedal));

Future<void> _show(
  WidgetTester tester,
  MedalLook look, {
  MedalLook? before,
  bool calm = false,
}) async {
  await pumpZ(
    tester,
    TurningMedal(look, size: 200, label: '70 kg', before: before),
    calm: calm,
  );
  await drawMedals(tester);
}

/// The middle of the dark number in the drawn medal.
Future<Offset> _numberAt(WidgetTester tester) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.descendant(
      of: find.byType(TurningMedal),
      matching: find.byType(RepaintBoundary),
    ),
  );
  final image = await tester.runAsync(boundary.toImage);
  final data = await tester.runAsync(image!.toByteData);
  final width = image.width;
  image.dispose();
  var sum = Offset.zero;
  var count = 0;
  for (var i = 0; i < data!.lengthInBytes; i += 4) {
    if (data.getUint8(i + 3) < 250 || data.getUint8(i) > 90) continue;
    sum += Offset((i ~/ 4 % width).toDouble(), (i ~/ 4 ~/ width).toDouble());
    count++;
  }
  expect(count, greaterThan(100));
  return sum / count.toDouble();
}

void main() {
  forgetMedalsAfterEach();

  testWidgets('every entrance ends at rest and stops', (tester) async {
    for (final look in [
      MedalLook.newBest('70', count: 13),
      MedalLook.weeks(7),
      MedalLook.workouts(50),
      MedalLook.bodyWeight(4),
      MedalLook.lifted('100', step: 2),
    ]) {
      await tester.pumpWidget(const SizedBox());
      await _show(tester, look);
      await tester.pumpAndSettle();

      final pose = _state(tester).pose;
      expect((pose.tip, pose.turn), (look.rest.tip, look.rest.turn));
      expect((pose.shut, pose.fly, pose.sunY), (0, 0, .36));
      expect(tester.hasRunningAnimations, isFalse, reason: '${look.shape}');
    }
  });

  testWidgets('the number falls after the medal before', (tester) async {
    await _show(
      tester,
      MedalLook.newBest('70', count: 8),
      before: MedalLook.newBest('67.5', count: 7),
    );
    await tester.pumpAndSettle();

    expect(_state(tester).pose.fly, 0);
  });

  testWidgets('a drag turns it, then it settles back', (tester) async {
    final look = MedalLook.weeks(7);
    await _show(tester, look);
    await tester.pumpAndSettle();

    final finger = await tester.startGesture(
      tester.getCenter(find.byType(TurningMedal)),
    );
    await finger.moveBy(const Offset(50, -200));
    expect(_state(tester).pose.turn, closeTo(look.rest.turn - .6, 1e-9));
    expect(_state(tester).pose.tip, 1.3);
    await finger.up();
    await tester.pumpAndSettle();

    final turns = (_state(tester).pose.turn - look.rest.turn) / (2 * math.pi);
    expect(turns, closeTo(turns.roundToDouble(), 1e-9));
    expect(_state(tester).pose.tip, look.rest.tip);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('the number goes where the finger goes', (tester) async {
    for (final way in const [
      Offset(30, 0),
      Offset(-30, 0),
      Offset(0, 25),
      Offset(0, -25),
    ]) {
      await tester.pumpWidget(const SizedBox());
      await _show(tester, MedalLook.newBest('70', count: 1));
      await tester.pumpAndSettle();
      final before = await _numberAt(tester);

      final finger = await tester.startGesture(
        tester.getCenter(find.byType(TurningMedal)),
      );
      await finger.moveBy(way);
      await tester.pump();
      final moved = await _numberAt(tester) - before;
      await finger.up();
      await tester.pumpAndSettle();

      final along = (moved.dx * way.dx + moved.dy * way.dy) / way.distance;
      // Upwards it goes least, as it already leans back at rest.
      expect(along, greaterThan(1), reason: 'dragged by $way, went $moved');
    }
  });

  testWidgets('a tap plays the entrance again', (tester) async {
    await _show(tester, MedalLook.bodyWeight(4));
    await tester.pumpAndSettle();

    await tester.tap(find.byType(TurningMedal));
    await tester.pump();
    expect(_state(tester).pose.shut, 1);
    await tester.pumpAndSettle();
    expect(_state(tester).pose.shut, 0);
  });

  testWidgets('with reduced motion it only follows the finger', (tester) async {
    final look = MedalLook.bodyWeight(4);
    await _show(tester, look, calm: true);
    expect(tester.hasRunningAnimations, isFalse);
    expect(_state(tester).pose.shut, 0);

    await tester.fling(find.byType(TurningMedal), const Offset(90, 0), 2000);
    final left = _state(tester).pose.turn;
    expect(left, lessThan(look.rest.turn));
    expect(tester.hasRunningAnimations, isFalse);

    await tester.tap(find.byType(TurningMedal));
    expect(_state(tester).pose.turn, closeTo(left + math.pi, 1e-9));
  });

  testWidgets('is a button for screen readers', (tester) async {
    final semantics = tester.ensureSemantics();
    await _show(tester, MedalLook.weeks(3), calm: true);

    tester.semantics.tap(find.semantics.byLabel('70 kg, turn it'));
    expect(_state(tester).pose.turn, closeTo(math.pi, 1e-9));
    await expectAccessibleTargets(tester);
    semantics.dispose();
  });

  testWidgets('is a flat disc without its shader', (tester) async {
    loadMedalProgram = (_) async => throw Exception('no shader');
    addTearDown(() => loadMedalProgram = ui.FragmentProgram.fromAsset);

    await _show(tester, MedalLook.weeks(3));

    expect(find.byType(FlatMedal), findsOneWidget);
  });

  testWidgets('without its entrance it is at rest at once', (tester) async {
    final look = MedalLook.newBest('70', count: 2);
    await pumpZ(
      tester,
      TurningMedal(look, size: 176, label: 'New best', entrance: false),
    );
    await drawMedals(tester);

    final state = tester.state<TurningMedalState>(find.byType(TurningMedal));
    expect(state.pose.tip, look.rest.tip);
    expect(tester.hasRunningAnimations, isFalse);
  });
}
