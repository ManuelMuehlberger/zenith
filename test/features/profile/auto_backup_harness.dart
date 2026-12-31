import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/dev/sample_auto_backup.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/domain/auto_backup.dart';
import 'package:zenith/domain/backup_contents.dart';
import 'package:zenith/features/profile/auto_backup_page.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/redesign_checks.dart';
import 'profile_harness.dart';

/// Data that another phone saved yesterday.
FoundData found({
  String id = 'theirs',
  bool needsPassword = false,
  bool isKnown = false,
}) => (
  id: id,
  phones: 2,
  savedAt: DateTime(2026, 12, 21, 7, 5),
  needsPassword: needsPassword,
  isKnown: isKnown,
);

const samplePreview = JoinPreview(
  contents: BackupContents(
    onlyInBackup: 12,
    onlyOnPhone: 214,
    plans: ['Push day'],
    bodyWeights: 5,
  ),
  phones: ['iPhone'],
  hasPassword: true,
  differs: DataDifferences(
    workouts: 2,
    plans: ['Legs'],
    hasOtherSettings: true,
  ),
);

/// On since today, with a second phone.
void on(SampleAutoBackup backup) => backup
  ..turnOn()
  ..hasPassword = true
  ..canGoBack = true
  ..phones = [
    (name: 'iPhone', savedAt: backup.savedAt, isThis: true),
    (
      name: 'Android phone',
      savedAt: DateTime(2026, 12, 21, 7, 5),
      isThis: false,
    ),
  ];

/// Opens the page of the automatic backup.
Future<SampleAutoBackup> pumpAutoBackup(
  WidgetTester tester, {
  void Function(SampleAutoBackup backup)? having,
  SampleStores? stores,
  Size size = const Size(390, 1180),
  double textScale = 1,
  bool calm = false,
}) async {
  final all = stores ?? sampleStores();
  having?.call(all.sampleAutoBackup);
  await pumpZ(
    tester,
    const AutoBackupPage(),
    stores: all,
    size: size,
    textScale: textScale,
    calm: calm,
  );
  await tester.pumpAndSettle();
  return all.sampleAutoBackup;
}

Future<void> press(WidgetTester tester, String text) async {
  final found = find.text(text).last;
  await tester.ensureVisible(found);
  await tester.pumpAndSettle();
  await tester.tap(found);
  await tester.pumpAndSettle();
}

/// Types [texts] into the fields of the sheet, from the first one on.
Future<void> type(WidgetTester tester, List<String> texts) async {
  for (final (index, text) in texts.indexed) {
    await tester.enterText(find.byType(EditableText).at(index), text);
  }
  await tester.pumpAndSettle();
}

/// Goes past the sheet of the server.
Future<void> connect(WidgetTester tester) async {
  await press(tester, 'Set up');
  await type(tester, ['cloud.example', 'sam', 'pass']);
  await press(tester, 'Connect');
}
