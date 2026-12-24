import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/domain/stores.dart';
import 'package:zenith/features/profile/debug_section.dart';
import 'package:zenith/features/profile/profile_page.dart';
import 'package:zenith/ui/controls.dart';

import '../../helpers/redesign_checks.dart';
import 'profile_harness.dart';

class _Debug implements DebugStore {
  var generated = 0;
  var cleared = 0;
  Completer<void>? gate;
  var fails = false;

  @override
  Future<void> generateHistory() async {
    await gate?.future;
    if (fails) throw StateError('no space');
    generated++;
  }

  @override
  Future<void> clearAll() async => cleared++;
}

AppStores _with(
  DebugStore debug, [
  SampleVariant variant = SampleVariant.full,
]) {
  final sample = sampleStores(variant);
  return AppStores(
    profile: sample.profile,
    exercises: sample.exercises,
    plans: sample.plans,
    session: sample.session,
    history: sample.history,
    insights: sample.insights,
    backup: sample.backup,
    now: sample.now,
    debug: debug,
  );
}

Future<void> _open(WidgetTester tester, AppStores stores) async {
  await pumpProfile(tester, stores, const Size(390, 1300));
}

Future<void> _tapText(WidgetTester tester, String text) async {
  await tester.tap(find.text(text).last);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('is only there with a debug store', (tester) async {
    await pumpProfile(tester);
    expect(find.byType(DebugSection), findsNothing);

    await _open(tester, _with(_Debug()));
    expect(find.text('Debug'), findsOneWidget);
    expect(find.text('Generate history'), findsOneWidget);
    expect(find.text('Clear all data'), findsOneWidget);
  });

  testWidgets('asks before adding to workouts that are there', (tester) async {
    final debug = _Debug();
    await _open(tester, _with(debug));

    await _tapText(tester, 'Generate history');
    expect(find.text('Add test data?'), findsOneWidget);
    expect(find.text('It is added to your own workouts.'), findsOneWidget);
    await _tapText(tester, 'Cancel');
    expect(debug.generated, 0);
    await _tapText(tester, 'Generate history');
    await _tapText(tester, 'Add');

    expect(debug.generated, 1);
    expect(find.text('Test data added'), findsOneWidget);
    await passNote(tester);
  });

  testWidgets('shows that it works and runs only once', (tester) async {
    final debug = _Debug()..gate = Completer<void>();
    await _open(tester, _with(debug, SampleVariant.empty));

    // Without workouts there is nothing to ask.
    await tester.tap(find.text('Generate history'));
    await tester.pump();

    expect(find.text('Working'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await tester.tap(find.text('Generate history'));
    await tester.tap(find.text('Clear all data'));
    await tester.pump();
    expect(find.byType(ZButton), findsNothing);
    debug.gate!.complete();
    await tester.pumpAndSettle();
    expect(debug.generated, 1);
    expect(debug.cleared, 0);
    await passNote(tester);
  });

  testWidgets('says when it did not work', (tester) async {
    await _open(tester, _with(_Debug()..fails = true, SampleVariant.empty));

    await _tapText(tester, 'Generate history');

    expect(find.text("Couldn't add the test data"), findsOneWidget);
    await passNote(tester);
  });

  testWidgets('clears after asking and leaves the page', (tester) async {
    final debug = _Debug();
    final stores = _with(debug);
    await pumpZ(
      tester,
      Builder(
        builder: (context) => TextButton(
          onPressed: () => unawaited(
            Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const ProfilePage()),
            ),
          ),
          child: const Text('open'),
        ),
      ),
      stores: stores,
      size: const Size(390, 1300),
    );
    await _tapText(tester, 'open');

    await _tapText(tester, 'Clear all data');
    expect(find.text('Clear all data?'), findsOneWidget);
    expect(debug.cleared, 0);
    await _tapText(tester, 'Clear all data');

    expect(debug.cleared, 1);
    expect(find.byType(ProfilePage), findsNothing);
    await passNote(tester);
  });

  testWidgets('does not clear while a workout runs', (tester) async {
    final debug = _Debug();
    final stores = _with(debug, SampleVariant.empty);
    await stores.session.startEmpty();
    await _open(tester, stores);

    await _tapText(tester, 'Clear all data');

    expect(find.text('Finish your workout first'), findsOneWidget);
    expect(find.text('Clear all data?'), findsNothing);
    expect(debug.cleared, 0);
    await passNote(tester);
  });
}
