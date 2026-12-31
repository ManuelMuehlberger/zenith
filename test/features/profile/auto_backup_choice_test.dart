import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/dev/sample_auto_backup.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/domain/auto_backup.dart';
import 'package:zenith/features/profile/auto_backup_choice.dart';

import '../../helpers/redesign_checks.dart';
import 'auto_backup_harness.dart';
import 'profile_harness.dart';

void main() {
  late SampleAutoBackup backup;
  Object? answer;

  Future<void> open(
    WidgetTester tester,
    Future<Object?> Function(BuildContext context) show,
  ) async {
    final stores = sampleStores();
    backup = stores.sampleAutoBackup;
    answer = 'open';
    await pumpZ(
      tester,
      Builder(
        builder: (context) => TextButton(
          onPressed: () async => answer = await show(context),
          child: const Text('Open'),
        ),
      ),
      stores: stores,
    );
    await press(tester, 'Open');
  }

  testWidgets('only what a phone can do is offered', (tester) async {
    await open(
      tester,
      (context) => showPlaceSheet(
        context,
        backup.setUp(),
        [BackupPlace.server],
        issue: (place: BackupPlace.server, issue: AutoBackupIssue.refused),
      ),
    );
    expect(find.text('iCloud Drive or another folder'), findsNothing);
    expect(find.textContaining('iCloud Drive'), findsNothing);
    expect(find.text('Wrong name or password.'), findsOneWidget);
    await press(tester, 'Your own server');
    expect(answer, (place: BackupPlace.server, reached: null));
    expect(backup.calls, isEmpty);
  });

  testWidgets('a place that fails is said, and another one can be tried', (
    tester,
  ) async {
    await open(
      tester,
      (context) => showPlaceSheet(context, backup.setUp(), BackupPlace.values),
    );
    backup.answered = const ServerFailed(AutoBackupIssue.full);
    await press(tester, 'iCloud Drive or another folder');
    expect(find.text('No room left for the folder.'), findsOneWidget);
    backup.isPicked = false;
    await press(tester, 'iCloud Drive or another folder');
    expect(find.text('No room left for the folder.'), findsNothing);
    expect(answer, 'open');
    await press(tester, 'Cancel');
    expect(answer, isNull);
  });

  testWidgets('an empty place is only used after a yes', (tester) async {
    for (final (isMove, label) in [
      (false, 'Start here'),
      (true, 'Save there'),
    ]) {
      Future<bool?> show(BuildContext context) =>
          showEmptySheet(context, text: 'What it means', isMove: isMove);
      await open(tester, show);
      expect(find.text('What it means'), findsOneWidget);
      await press(tester, 'Cancel');
      expect(answer, isNull);
      await press(tester, 'Open');
      await press(tester, label);
      expect(answer, isTrue);
    }
  });
}
