import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/auto_backup.dart';

import 'auto_backup_harness.dart';
import 'profile_harness.dart';

final SavedDay _day = (
  id: 'one',
  savedAt: DateTime(2026, 12, 19, 9, 5),
  phone: 'iPhone',
  isBeforeJoin: false,
);

void main() {
  testWidgets('a chosen day is compared like a backup', (tester) async {
    final backup = await pumpAutoBackup(tester, having: on);
    backup.saved = [
      _day,
      (
        id: 'two',
        savedAt: DateTime(2026, 12, 1, 20),
        phone: null,
        isBeforeJoin: true,
      ),
    ];
    await press(tester, 'Earlier days');
    expect(find.text('Sat 19 Dec at 09:05'), findsOneWidget);
    expect(find.text('Before a phone joined'), findsOneWidget);
    await press(tester, 'Sat 19 Dec at 09:05');
    expect(backup.calls, ['openDay one']);
    expect(find.text('214 workouts come back'), findsOneWidget);
    await press(tester, 'Add them');
    expect(find.text('214 workouts are back'), findsOneWidget);
    await passNote(tester);
  });

  testWidgets('replacing says that the automatic backup stops', (tester) async {
    final backup = await pumpAutoBackup(tester, having: on);
    backup.saved = [_day];
    await press(tester, 'Earlier days');
    await press(tester, 'Sat 19 Dec at 09:05');
    await press(tester, 'Replace everything instead');
    expect(
      find.textContaining('The automatic backup stops until you say'),
      findsOneWidget,
    );
  });

  testWidgets('says that the server cannot be reached', (tester) async {
    final backup = await pumpAutoBackup(tester, having: on);
    backup.saved = null;
    await press(tester, 'Earlier days');
    expect(find.text("Couldn't reach the server"), findsOneWidget);
    await passNote(tester);
  });

  testWidgets('names the place that cannot be reached', (tester) async {
    final backup = await pumpAutoBackup(tester, having: on);
    backup
      ..place = BackupPlace.folder
      ..saved = null;
    await press(tester, 'Earlier days');
    expect(find.text("Couldn't reach the folder"), findsOneWidget);
    await passNote(tester);
  });

  testWidgets('the list can be left', (tester) async {
    final backup = await pumpAutoBackup(tester, having: on);
    backup.saved = [_day];
    await press(tester, 'Earlier days');
    await press(tester, 'Cancel');
    expect(backup.calls, isEmpty);
  });
}
