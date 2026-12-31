import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/auto_backup.dart';
import 'package:zenith/ui/controls.dart';

import 'auto_backup_harness.dart';

void main() {
  testWidgets('the button says what is missing', (tester) async {
    final backup = await pumpAutoBackup(tester);
    await press(tester, 'Set up');
    for (final (texts, label) in [
      (<String>[], 'Enter the address'),
      (['cloud.example'], 'Enter the name'),
      (['cloud.example', 'sam'], 'Enter the password'),
    ]) {
      await type(tester, texts);
      final button = tester.widget<ZButton>(
        find.widgetWithText(ZButton, label),
      );
      expect(button.onPressed, isNull);
    }
    await type(tester, ['cloud.example', 'sam', 'pass']);
    final secret = tester.widget<TextField>(find.byType(TextField).last);
    expect(secret.obscureText, isTrue);
    await press(tester, 'Connect');
    expect(backup.calls, ['connect cloud.example sam pass false']);
  });

  testWidgets('what is wrong stands below what was typed', (tester) async {
    final backup = await pumpAutoBackup(tester);
    await press(tester, 'Set up');
    await type(tester, ['cloud.example', 'sam', 'pass']);
    for (final (answer, text) in const [
      (AddressUnreadable(), 'This is not the address of a folder.'),
      (AddressNotSafe(), 'The address has to begin with https.'),
      (ServerFailed(AutoBackupIssue.refused), 'Wrong name or password.'),
      (ServerFailed(AutoBackupIssue.offline), 'No connection to the server.'),
      (
        ServerFailed(AutoBackupIssue.unsupported),
        'This server is not supported. It asks for the password in a way that '
            'Zenith does not know.',
      ),
    ]) {
      backup.answered = answer;
      await press(tester, 'Connect');
      expect(find.text(text), findsOneWidget);
      expect(find.text('sam'), findsOneWidget);
    }
    await type(tester, ['cloud.example/dav']);
    expect(find.textContaining('not supported'), findsNothing);
  });

  testWidgets('an open way is only used after a clear yes', (tester) async {
    final backup = await pumpAutoBackup(tester);
    backup.answered = const AddressIsOpen();
    await press(tester, 'Set up');
    await type(tester, ['http://nas.local', 'sam', 'pass']);
    await press(tester, 'Connect');
    expect(find.textContaining('is not encrypted'), findsOneWidget);

    // Another address is a new question.
    await type(tester, ['http://nas2.local']);
    expect(find.text('Connect anyway'), findsNothing);
    await press(tester, 'Connect');
    await press(tester, 'Connect anyway');
    expect(backup.calls, [
      'connect http://nas.local sam pass false',
      'connect http://nas2.local sam pass false',
      'connect http://nas2.local sam pass true',
    ]);
    expect(find.text('Protect your data?'), findsOneWidget);
  });

  testWidgets('a new password is typed twice', (tester) async {
    final backup = await pumpAutoBackup(tester);
    await connect(tester);
    await press(tester, 'Choose a password');
    // A folder has no password that this one could be mixed up with.
    expect(find.textContaining('A new one, only for this.'), findsOneWidget);
    expect(find.text('At least 8 characters'), findsOneWidget);
    await type(tester, ['correct horse', 'correct hose']);
    expect(find.text('Enter it twice'), findsOneWidget);
    await type(tester, ['correct horse', 'correct horse']);
    await press(tester, 'Go on');
    expect(backup.calls.last, 'protect correct horse');
  });

  testWidgets('a wrong password can be typed again', (tester) async {
    final backup = await pumpAutoBackup(tester);
    backup.answered = ServerReached([found(needsPassword: true)]);
    await connect(tester);
    expect(find.text('Enter the password'), findsOneWidget);
    await type(tester, ['wrong']);
    await press(tester, 'Open');
    expect(find.text('Wrong password or recovery key.'), findsOneWidget);
    await type(tester, ['correct horse']);
    expect(find.text('Wrong password or recovery key.'), findsNothing);
    await press(tester, 'Open');
    expect(backup.calls.last, 'preview theirs');
  });
}
