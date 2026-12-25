import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/features/finish/new_medal_view.dart';
import 'package:zenith/ui/awards.dart';
import 'package:zenith/ui/medals.dart';

import '../../helpers/medals.dart';
import '../../helpers/redesign_checks.dart';

void main() {
  forgetMedalsAfterEach();

  Award award(AwardKind kind, {String about = '', String big = ''}) => Award(
    kind: kind,
    title: 'A medal',
    value: '1',
    caption: '',
    about: about,
    big: big,
    look: MedalLook.workouts(100),
  );

  testWidgets('names the medal and continues by button and back', (
    tester,
  ) async {
    var continued = 0;
    await pumpZ(
      tester,
      NewMedalView(
        award: award(AwardKind.workouts, about: 'Since August'),
        onContinue: () => continued++,
      ),
    );
    await drawMedals(tester);
    await tester.pumpAndSettle();

    expect(find.text('A medal'), findsOneWidget);
    expect(find.text('since August'), findsOneWidget);
    expect(tester.widget<TurningMedal>(find.byType(TurningMedal)).size, 325);
    await tester.tap(find.bySemanticsLabel('Continue'));
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(continued, 2);
  });

  testWidgets('a body weight medal names exercise and weight', (tester) async {
    await pumpZ(
      tester,
      NewMedalView(
        award: award(
          AwardKind.bodyWeight,
          about: 'Romanian deadlift',
          big: '80 kg',
        ),
        onContinue: () {},
      ),
      textScale: 2,
      size: const Size(360, 640),
    );
    await drawMedals(tester);
    await tester.pumpAndSettle();

    expect(find.text('Romanian deadlift, 80 kg'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
