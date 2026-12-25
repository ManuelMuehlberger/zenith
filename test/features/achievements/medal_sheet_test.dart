import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/features/achievements/achievement_data.dart';
import 'package:zenith/features/achievements/medal_sheet.dart';
import 'package:zenith/ui/medals.dart';

import '../../helpers/medals.dart';
import '../../helpers/redesign_checks.dart';

final _award = Award(
  kind: AwardKind.record,
  title: 'Front squat',
  value: '70',
  unit: 'kg',
  caption: 'Front squat',
  look: MedalLook.newBest('70', count: 8),
  before: MedalLook.newBest('67.5', count: 7),
  about: '8 new bests since August',
  big: '70 kg',
  under: 'Yesterday',
  gain: '+2.5 kg',
);

Future<void> _open(
  WidgetTester tester, {
  bool calm = false,
  double textScale = 1,
  Size size = referenceSize,
}) async {
  await pumpZ(
    tester,
    Builder(
      builder: (context) => TextButton(
        onPressed: () => showMedalSheet(context, _award),
        child: const Text('Open'),
      ),
    ),
    calm: calm,
    textScale: textScale,
    size: size,
  );
  await tester.tap(find.text('Open'));
  await tester.pumpAndSettle();
  await drawMedals(tester);
  await tester.pumpAndSettle();
}

/// The pixels of the medal.
Future<Uint8List> _picture(WidgetTester tester) async {
  final element = tester.element(
    find
        .descendant(
          of: find.byType(TurningMedal),
          matching: find.byType(CustomPaint),
        )
        .last,
  );
  final bytes = await tester.runAsync(() async {
    final image = await captureImage(element);
    final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    image.dispose();
    return data!.buffer.asUint8List();
  });
  return bytes!;
}

void main() {
  forgetMedalsAfterEach();

  testWidgets('shows the medal large with its words', (tester) async {
    await _open(tester);

    final medal = tester.widget<TurningMedal>(find.byType(TurningMedal));
    expect((medal.size, medal.label), (320, '70 kg'));
    for (final text in [
      'Front squat',
      '8 new bests since August',
      '70 kg',
      'Yesterday',
      '+2.5 kg',
    ]) {
      expect(find.text(text), findsOneWidget);
    }
    expect(medal.before, _award.before);
    await expectAccessibleTargets(tester);
  });

  testWidgets('turns by dragging and keeps the sheet open', (tester) async {
    await _open(tester);
    final before = await _picture(tester);

    await tester.drag(find.byType(TurningMedal), const Offset(90, 0));
    await tester.pumpAndSettle();

    expect(listEquals(await _picture(tester), before), isFalse);
    expect(find.text('Done'), findsOneWidget);
  });

  testWidgets('turns by screen reader', (tester) async {
    // With reduced motion a tap turns it over instead of playing again.
    await _open(tester, calm: true);
    final semantics = tester.ensureSemantics();
    final before = await _picture(tester);

    tester.semantics.tap(find.semantics.byLabel('70 kg, turn it'));
    await tester.pumpAndSettle();

    expect(listEquals(await _picture(tester), before), isFalse);
    semantics.dispose();
  });

  testWidgets('does not spin on its own with reduced motion', (tester) async {
    await _open(tester, calm: true);
    expect(tester.hasRunningAnimations, isFalse);

    await tester.fling(find.byType(TurningMedal), const Offset(90, 0), 2000);
    await tester.pump(const Duration(milliseconds: 100));

    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('fits large text', (tester) async {
    await _open(tester, textScale: 2, size: const Size(360, 780));

    expect(tester.takeException(), isNull);
  });
}
