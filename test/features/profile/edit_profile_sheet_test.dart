import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/domain/muscle.dart';
import 'package:zenith/features/body_weight/body_weight_page.dart';
import 'package:zenith/ui/figure.dart';

import '../../helpers/redesign_checks.dart';
import 'profile_harness.dart';

Future<void> _open(WidgetTester tester) => tap(tester, RegExp('Edit profile'));

Future<void> _type(WidgetTester tester, String text) async {
  await tester.enterText(find.byType(TextField), text);
  await tester.pumpAndSettle();
}

Future<void> _back(WidgetTester tester) async {
  await tester.binding.handlePopRoute();
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('writes the name at once, without spaces around', (tester) async {
    final stores = sampleStores();
    await pumpProfile(tester, stores);
    await _open(tester);

    await _type(tester, ' Sam ');

    expect(stores.profile.profile!.name, 'Sam');
    await _back(tester);
    expect(find.text('Sam'), findsOneWidget);
    expect(find.text('S'), findsOneWidget);
  });

  testWidgets('an emptied name keeps the old one', (tester) async {
    final stores = sampleStores();
    await pumpProfile(tester, stores);
    await _open(tester);

    await _type(tester, 'A');
    await _type(tester, '');
    await tap(tester, 'Done');

    expect(stores.profile.profile!.name, 'Alex');
  });

  testWidgets('a failed write puts the stored name back', (tester) async {
    final store = TestProfileStore()..fails = true;
    await pumpProfile(tester, storesWith(profile: store));
    await _open(tester);

    await _type(tester, 'Sam');

    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      'Alex',
    );
    expect(find.text("Couldn't save the change"), findsOneWidget);
    await passNote(tester);
  });

  testWidgets('offers undo once after the sheet is closed', (tester) async {
    final stores = sampleStores();
    await pumpProfile(tester, stores);
    await _open(tester);
    final figure = stores.profile.profile!.figure;
    await _type(tester, 'Sam');
    await tap(tester, 'Male');

    await tap(tester, 'Done');
    expect(find.text('Profile changed'), findsOneWidget);
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();

    expect(stores.profile.profile!.name, 'Alex');
    expect(stores.profile.profile!.figure, figure);
  });

  testWidgets('says nothing when nothing was changed', (tester) async {
    await pumpProfile(tester);
    await _open(tester);

    await tap(tester, 'Done');

    expect(find.text('Profile changed'), findsNothing);
  });

  testWidgets('changes the figure', (tester) async {
    final stores = sampleStores();
    await pumpProfile(tester, stores);
    await _open(tester);

    await tap(tester, 'Male');

    expect(stores.profile.profile!.figure, FigureShape.male);
    expect(
      tester.widget<BodyFigure>(find.byType(BodyFigure)).shape,
      FigureShape.male,
    );
  });

  testWidgets('opens the body weight in place of the sheet', (tester) async {
    await pumpProfile(tester);
    await _open(tester);
    expect(find.text('78.4 kg'), findsOneWidget);

    await tap(tester, RegExp('^Body weight'));

    expect(find.byType(BodyWeightPage), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
  });

  testWidgets('has no body weight before the first entry', (tester) async {
    await pumpProfile(tester, sampleStores(SampleVariant.empty));
    await _open(tester);

    expect(find.text('Body weight'), findsOneWidget);
    expect(find.textContaining(' kg'), findsNothing);
  });

  testWidgets('has accessible targets and fits large text', (tester) async {
    await pumpProfile(tester);
    await _open(tester);
    await expectAccessibleTargets(tester);

    await tester.pumpWidget(const SizedBox.shrink());
    await pumpProfile(tester, null, smallSize, 2, true);
    await _open(tester);

    expect(tester.takeException(), isNull);
    expect(find.text('Done'), findsOneWidget);
  });
}
