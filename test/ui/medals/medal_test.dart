import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:logging/logging.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/ui/medals.dart';
import 'package:zenith/ui/medals/medal_picture.dart';
import 'package:zenith/ui/medals/medal_shader.dart';

import '../../helpers/medals.dart';
import '../../helpers/redesign_checks.dart';

void main() {
  forgetMedalsAfterEach();

  testWidgets('takes its size and says its label', (tester) async {
    await pumpZ(tester, Medal(MedalLook.weeks(3), size: 104, label: '3 weeks'));
    expect(tester.getSize(find.byType(Medal)), const Size(104, 104));
    await drawMedals(tester);

    final image = tester.widget<RawImage>(find.byType(RawImage)).image!;
    // The shadow hangs over: 24 on every side.
    expect(image.width, 152);
    expect(find.bySemanticsLabel('3 weeks'), findsOneWidget);
  });

  testWidgets('without a label it says nothing', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpZ(tester, Medal(MedalLook.weeks(3), size: 104, shadow: false));
    await drawMedals(tester);

    expect(tester.widget<RawImage>(find.byType(RawImage)).image!.width, 104);
    expect(find.bySemanticsLabel(RegExp('.')), findsNothing);
    semantics.dispose();
  });

  testWidgets('a drawn medal appears at once the next time', (tester) async {
    Widget medal(Key key) =>
        Medal(MedalLook.weeks(3), size: 104, key: key, label: 'm');
    await pumpZ(tester, medal(const Key('first')));
    await drawMedals(tester);

    await pumpZ(tester, medal(const Key('second')));

    expect(tester.widget<RawImage>(find.byType(RawImage)).image, isNotNull);
  });

  testWidgets('is a flat disc without its shader', (tester) async {
    final logs = <LogRecord>[];
    final listening = Logger.root.onRecord.listen(logs.add);
    addTearDown(listening.cancel);
    loadMedalProgram = (_) async => throw Exception('no shader');
    addTearDown(() => loadMedalProgram = ui.FragmentProgram.fromAsset);

    await pumpZ(
      tester,
      Medal(MedalLook.workouts(10), size: 104, label: '10 workouts'),
    );
    await drawMedals(tester, rounds: 3);

    expect(tester.getSize(find.byType(FlatMedal)), const Size(104, 104));
    expect(find.text('10'), findsOneWidget);
    expect(logs.map((log) => log.loggerName), contains('MedalPicture'));
  });

  test('pictures differ by look, size and shadow', () {
    MedalPicture picture({double size = 104, bool shadow = true}) =>
        MedalPicture(
          MedalLook.weeks(3),
          size: size,
          pixelRatio: 3,
          shadow: shadow,
        );

    expect(picture(), picture());
    expect(picture(), isNot(picture(size: 96)));
    expect(picture(), isNot(picture(shadow: false)));
    expect(MedalPicture.marginFor(shadow: false), 0);
  });
}
