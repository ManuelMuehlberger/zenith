import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/stores.dart';
import 'package:zenith/features/profile/health_sheet.dart';
import 'package:zenith/features/profile/settings_section.dart';

import '../../helpers/redesign_checks.dart';
import 'profile_harness.dart';

const _where =
    'You can allow it in the Health app: your picture, Apps, Zenith.';

Future<void> _open(WidgetTester tester, TestHealthStore health) async {
  await pumpProfile(tester, storesWith(health: health));
  await tap(tester, RegExp('^${health.name}'));
  expect(find.byType(HealthSheet), findsOneWidget);
}

void main() {
  test('says for each state what goes where', () {
    final health = TestHealthStore();
    final texts = {
      healthText(health),
      healthText(health..isOn = true),
      healthText(health..hasRead = true),
      for (final issue in HealthIssue.values) healthText(health..issue = issue),
    };

    expect(texts, hasLength(7));
  });

  testWidgets('switches on, and the page says so', (tester) async {
    final health = TestHealthStore();
    await _open(tester, health);
    // Nothing is there that could go along.
    expect(
      find.descendant(
        of: find.byType(HealthSheet),
        matching: find.byType(SwitchRow),
      ),
      findsNothing,
    );

    await tap(tester, 'Turn on');

    expect(health.asked, [false]);
    expect(find.byType(HealthSheet), findsNothing);
    expect(find.text('Apple Health is on'), findsOneWidget);
    expect(find.text('On'), findsOneWidget);
    await passNote(tester);
  });

  testWidgets('older weights go along only when wanted', (tester) async {
    final health = TestHealthStore()..ownWeights = 12;
    await _open(tester, health);

    await tester.tap(find.text('Also add your 12 weights from before'));
    await tester.pumpAndSettle();
    await tap(tester, 'Turn on');

    expect(health.asked, [true]);
    await passNote(tester);
  });

  testWidgets('a single older weight has no number', (tester) async {
    await _open(tester, TestHealthStore()..ownWeights = 1);

    expect(find.text('Also add your weight from before'), findsOneWidget);
  });

  testWidgets('asks once, however often it is tapped', (tester) async {
    final health = TestHealthStore()..gate = Completer();
    await _open(tester, health);

    await tester.tap(find.text('Turn on'));
    await tester.pump();
    await tester.tap(find.text('Turn on'), warnIfMissed: false);
    await tester.pump();
    health.gate!.complete();
    await tester.pumpAndSettle();

    expect(health.asked, hasLength(1));
    await passNote(tester);
  });

  testWidgets('stays open when nothing is allowed', (tester) async {
    final health = TestHealthStore()..allows = false;
    await _open(tester, health);

    await tap(tester, 'Turn on');

    expect(find.byType(HealthSheet), findsOneWidget);
    expect(find.text(healthText(health)), findsOneWidget);
    expect(find.text(_where), findsOneWidget);
    expect(find.text('Open Apple Health'), findsNothing);
  });

  testWidgets('an iPhone without any weight says where to look', (
    tester,
  ) async {
    final health = TestHealthStore()..isOn = true;
    await _open(tester, health);
    expect(find.text(_where), findsOneWidget);

    health.change(() => health.hasRead = true);
    await tester.pumpAndSettle();
    expect(find.text(_where), findsNothing);
  });

  testWidgets('Android leads to the permissions', (tester) async {
    final health = TestHealthStore(name: 'Health Connect')
      ..isOn = true
      ..issue = HealthIssue.readRefused;
    await _open(tester, health);
    expect(find.text(_where), findsNothing);
    const there = 'You can allow it there, in the list of apps.';
    expect(find.text(there), findsOneWidget);

    await tap(tester, 'Open Health Connect');
    expect(health.opened, 1);

    health.change(() => health.issue = null);
    await tester.pumpAndSettle();
    expect(find.text(there), findsNothing);
    expect(find.text('Open Health Connect'), findsNothing);
    expect(find.text('Done'), findsOneWidget);
  });

  testWidgets('switches off', (tester) async {
    final health = TestHealthStore()
      ..isOn = true
      ..hasRead = true;
    await _open(tester, health);

    await tap(tester, 'Turn off');

    expect(health.isOn, isFalse);
    expect(find.text('Turn on'), findsOneWidget);
  });

  testWidgets('has accessible targets and fits large text', (tester) async {
    final health = TestHealthStore(name: 'Health Connect')
      ..ownWeights = 12
      ..issue = HealthIssue.refused;
    await pumpProfile(tester, storesWith(health: health), smallSize, 2);
    await scrollAndTap(tester, 'Health Connect');

    expect(tester.takeException(), isNull);
    await expectAccessibleTargets(tester);
  });
}
