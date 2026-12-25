import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/domain/plan.dart';
import 'package:zenith/domain/stores.dart';
import 'package:zenith/features/plan/unsaved_sheets.dart';

import '../../helpers/redesign_checks.dart';
import 'plan_harness.dart';

WorkoutPlan _renamed(WorkoutPlan plan, {String? id, String? folderId}) =>
    WorkoutPlan(
      id: id ?? plan.id,
      name: 'Heavy push',
      style: plan.style,
      color: plan.color,
      exercises: plan.exercises,
      folderId: folderId,
    );

/// Keeps unsaved changes, but cannot save a workout.
class _NoSaving extends ChangeNotifier implements PlanStore {
  @override
  String? get coverFolder => null;

  @override
  Future<String> keepCoverPicture(String path) => throw UnimplementedError();

  _NoSaving(this.inner);
  final PlanStore inner;

  @override
  List<WorkoutPlan> get plans => inner.plans;
  @override
  List<PlanFolder> get folders => inner.folders;
  @override
  WorkoutPlan? get unsaved => inner.unsaved;
  @override
  Future<void> savePlan(WorkoutPlan plan) async => throw const SampleFailure();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Offers the unsaved changes and returns what comes back once it is closed.
Future<Future<WorkoutPlan?>> _offer(
  WidgetTester tester,
  AppStores stores, {
  bool mustChoose = false,
}) async {
  await pumpZ(tester, const SizedBox(key: Key('start')), stores: stores);
  final result = offerUnsaved(
    tester.element(find.byKey(const Key('start'))),
    mustChoose: mustChoose,
  );
  await tester.pumpAndSettle();
  return Future.value(result);
}

Future<SampleStores> _withChanges() async {
  final stores = sampleStores();
  await stores.plans.keepUnsaved(_renamed(pushDayOf(stores)));
  return stores;
}

void main() {
  testWidgets('without unsaved changes nothing is asked', (tester) async {
    await _offer(tester, sampleStores());

    expect(find.textContaining('unsaved'), findsNothing);
  });

  testWidgets('changes that are saved already are dropped', (tester) async {
    final stores = sampleStores();
    await stores.plans.keepUnsaved(pushDayOf(stores));

    await _offer(tester, stores);

    expect(find.textContaining('unsaved'), findsNothing);
    expect(stores.plans.unsaved, isNull);
  });

  testWidgets('saves them', (tester) async {
    final stores = await _withChanges();
    await _offer(tester, stores);
    expect(find.text('Heavy push has unsaved changes'), findsOneWidget);
    await expectAccessibleTargets(tester);

    await tap(tester, 'Save');

    expect(pushDayOf(stores).name, 'Heavy push');
    expect(stores.plans.unsaved, isNull);
  });

  testWidgets('saves a new workout that was never stored', (tester) async {
    final stores = sampleStores();
    await stores.plans.keepUnsaved(
      _renamed(pushDayOf(stores), id: 'new', folderId: 'gone'),
    );
    await _offer(tester, stores);

    await tap(tester, 'Save');

    final saved = stores.plans.plans.firstWhere((p) => p.id == 'new');
    expect((saved.name, saved.folderId), ('Heavy push', null));
  });

  testWidgets('saves a new workout into the folder it was begun in', (
    tester,
  ) async {
    final stores = sampleStores();
    final folder = stores.plans.folders.first.id;
    await stores.plans.keepUnsaved(
      _renamed(pushDayOf(stores), id: 'new', folderId: folder),
    );
    await _offer(tester, stores);

    await tap(tester, 'Save');

    final saved = stores.plans.plans.firstWhere((p) => p.id == 'new');
    expect(saved.folderId, folder);
  });

  testWidgets('discards them', (tester) async {
    final stores = await _withChanges();
    await _offer(tester, stores);

    expectDiscardButton(tester, 'Discard changes');
    await tap(tester, 'Discard changes');

    expect(pushDayOf(stores).name, 'Push day');
    expect(stores.plans.unsaved, isNull);
  });

  testWidgets('returns the workout to keep editing', (tester) async {
    final stores = await _withChanges();
    final result = await _offer(tester, stores);

    await tap(tester, 'Keep editing');

    expect((await result)!.name, 'Heavy push');
    expect(stores.plans.unsaved, isNotNull);
  });

  testWidgets('closed, it asks again another time', (tester) async {
    final stores = await _withChanges();
    final result = await _offer(tester, stores);

    await closeSheet(tester);

    expect(await result, isNull);
    expect(stores.plans.unsaved, isNotNull);
  });

  testWidgets('a save that fails keeps the changes', (tester) async {
    final sample = await _withChanges();
    final stores = AppStores(
      profile: sample.profile,
      exercises: sample.exercises,
      plans: _NoSaving(sample.plans),
      session: sample.session,
      history: sample.history,
      insights: sample.insights,
      backup: sample.backup,
      now: sample.now,
    );
    await _offer(tester, stores);

    await tap(tester, 'Save');

    expect(find.text("Couldn't save the workout"), findsOneWidget);
    expect(stores.plans.unsaved, isNotNull);
    await endNotes(tester);
  });

  testWidgets('a save that fails goes on with them when it has to', (
    tester,
  ) async {
    final sample = await _withChanges();
    final stores = AppStores(
      profile: sample.profile,
      exercises: sample.exercises,
      plans: _NoSaving(sample.plans),
      session: sample.session,
      history: sample.history,
      insights: sample.insights,
      backup: sample.backup,
      now: sample.now,
    );
    final result = await _offer(tester, stores, mustChoose: true);

    await tap(tester, 'Save');

    expect((await result)?.name, 'Heavy push');
    await endNotes(tester);
  });

  testWidgets('asks before a changed workout is left', (tester) async {
    await pumpZ(tester, const SizedBox(key: Key('start')));
    UnsavedChoice? choice;
    unawaited(
      askToSave(
        tester.element(find.byKey(const Key('start'))),
        'Push day',
      ).then((value) => choice = value),
    );
    await tester.pumpAndSettle();
    expect(find.text('Push day was changed.'), findsOneWidget);
    expectDiscardButton(tester, 'Discard changes');
    expect(
      tester.getTopLeft(find.text('Keep editing')).dy,
      lessThan(tester.getTopLeft(find.text('Discard changes')).dy),
    );

    await tap(tester, 'Discard changes');

    expect(choice, UnsavedChoice.discard);
  });
}
