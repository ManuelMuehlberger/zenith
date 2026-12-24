import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/domain/plan.dart';
import 'package:zenith/domain/stores.dart';
import 'package:zenith/features/workouts/sheets.dart';
import 'package:zenith/ui/controls.dart';
import 'package:zenith/ui/surfaces.dart';

import '../../helpers/redesign_checks.dart';
import 'workouts_harness.dart';

/// Shows a page with one button that opens the sheet.
Future<void> _open(
  WidgetTester tester,
  void Function(BuildContext context) open, {
  AppStores? stores,
  double textScale = 1,
}) async {
  await pumpZ(
    tester,
    Builder(
      builder: (context) => Center(
        child: TextButton(
          onPressed: () => open(context),
          child: const Text('open'),
        ),
      ),
    ),
    stores: stores ?? sampleStores(),
    size: textScale == 1 ? referenceSize : const Size(360, 780),
    textScale: textScale,
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

const _travel = PlanFolder(id: 'travel', name: 'Travel');

void main() {
  testWidgets('create offers a workout and a folder', (tester) async {
    final actions = <String>[];
    void open(BuildContext context) => showCreateSheet(
      context,
      onWorkout: () => actions.add('workout'),
      onFolder: () => actions.add('folder'),
    );
    await _open(tester, open);
    expect(find.text('Create'), findsOneWidget);
    await expectAccessibleTargets(tester);
    await tap(tester, 'Folder');
    await tap(tester, 'Workout');

    expect(actions, ['folder', 'workout']);
    expect(find.text('Create'), findsNothing);
  });

  testWidgets('a new folder needs a name', (tester) async {
    final stores = sampleStores();
    final created = <String>[];
    await _open(
      tester,
      (context) => showFolderSheet(
        context,
        stores.plans,
        onCreated: (folder) => created.add(folder.name),
      ),
      stores: stores,
    );
    expect(find.text('New folder'), findsOneWidget);
    expect(control('Remove folder'), findsNothing);
    expect(tester.widget<ZTextField>(find.byType(ZTextField)).bold, isTrue);
    await tap(tester, 'Save');
    expect(find.text('New folder'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'Winter');
    await tester.pumpAndSettle();
    await tap(tester, 'Save');

    expect(created, ['Winter']);
    expect(stores.plans.folders.last.name, 'Winter');
    expect(find.text('New folder'), findsNothing);
  });

  testWidgets('a folder is renamed', (tester) async {
    final stores = sampleStores();
    void open(BuildContext context) =>
        showFolderSheet(context, stores.plans, folder: _travel);
    await _open(tester, open, stores: stores);
    await tester.enterText(find.byType(TextField), 'Trips');
    await tester.pumpAndSettle();
    await tap(tester, 'Save');

    expect(stores.plans.folders.first.name, 'Trips');
    expect(find.byType(TextField), findsNothing);
  });

  testWidgets('failures keep the sheet and what was typed', (tester) async {
    final stores = sampleStores(SampleVariant.failing);
    void open(BuildContext context) =>
        showFolderSheet(context, stores.plans, folder: _travel);
    await _open(tester, open, stores: stores);
    await tester.enterText(find.byType(TextField), 'Trips');
    await tester.pumpAndSettle();

    await tap(tester, 'Save');
    expect(find.text("Couldn't save the folder"), findsOneWidget);
    expect(find.text('Trips'), findsOneWidget);
    await endNotes(tester);

    await tap(tester, 'Remove folder');
    expect(find.text("Couldn't remove the folder"), findsOneWidget);
    expect(find.text('Trips'), findsOneWidget);
    await endNotes(tester);
  });

  testWidgets('an undo that fails says so', (tester) async {
    final stores = sampleStores();
    await _open(
      tester,
      (context) =>
          showFolderSheet(context, _NoUndo(stores.plans), folder: _travel),
      stores: stores,
    );
    await tap(tester, 'Remove folder');
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();

    expect(find.text("Couldn't undo"), findsOneWidget);
    await endNotes(tester);
  });

  testWidgets('ready-made workouts are added', (tester) async {
    final stores = sampleStores(SampleVariant.empty);
    await _open(
      tester,
      (context) => showReadyMadeSheet(context, stores.plans),
      stores: stores,
    );
    expect(find.text('3 workouts ready to use'), findsOneWidget);
    await expectAccessibleTargets(tester);
    await tap(tester, 'Full body\n2 workouts ready to use');

    expect(stores.plans.plans, hasLength(2));
    expect(find.text('Ready-made workouts'), findsNothing);
  });

  testWidgets('adding that fails says so', (tester) async {
    final stores = sampleStores(SampleVariant.failing);
    await _open(
      tester,
      (context) => showReadyMadeSheet(context, stores.plans),
      stores: stores,
    );
    await tester.tap(find.text('Full body'));
    await tester.pumpAndSettle();

    expect(find.text("Couldn't add the workouts"), findsOneWidget);
    expect(find.byType(ZRow), findsNWidgets(3));
    await endNotes(tester);
  });

  testWidgets('the sheets fit large text', (tester) async {
    final stores = sampleStores();
    await _open(
      tester,
      (context) => showFolderSheet(context, stores.plans, folder: _travel),
      stores: stores,
      textScale: 2,
    );
    expect(tester.takeException(), isNull);
  });
}

/// A store whose removal cannot be taken back.
class _NoUndo implements PlanStore {
  @override
  String? get coverFolder => null;

  @override
  Future<String> keepCoverPicture(String path) => throw UnimplementedError();

  _NoUndo(this.inner);
  final PlanStore inner;

  @override
  Future<Undo> removeFolder(String id) async =>
      () async => throw const SampleFailure();

  @override
  Object? noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
