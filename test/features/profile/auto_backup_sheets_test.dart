import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/auto_backup.dart';
import 'package:zenith/domain/backup_contents.dart';
import 'package:zenith/features/profile/auto_backup_sheets.dart';
import 'package:zenith/ui/controls.dart';

import '../../helpers/redesign_checks.dart';
import 'auto_backup_harness.dart';

void main() {
  late List<Object?> answers;
  setUp(() => answers = []);

  Future<void> open(
    WidgetTester tester,
    Future<Object?> Function(BuildContext context) show,
  ) async {
    await pumpZ(
      tester,
      Builder(
        builder: (context) => ZButton(
          'Open',
          onPressed: () async => answers.add(await show(context)),
        ),
      ),
    );
    await press(tester, 'Open');
  }

  testWidgets('a password is a choice, and leaving is none', (tester) async {
    await open(tester, showProtectSheet);
    expect(find.textContaining('nobody can help'), findsOneWidget);
    await press(tester, 'Choose a password');
    await press(tester, 'Open');
    await press(tester, 'Without a password');
    await press(tester, 'Open');
    await press(tester, 'Cancel');
    await press(tester, 'Open');
    await tester.tapAt(const Offset(20, 20));
    await tester.pumpAndSettle();
    expect(answers, [true, false, null, null]);
  });

  testWidgets('the recovery key counts as kept only if that is said', (
    tester,
  ) async {
    await open(tester, (context) => showRecoverySheet(context, 'ABCD-EFGH'));
    expect(find.text('ABCD-EFGH'), findsOneWidget);
    await press(tester, 'Cancel');
    await press(tester, 'Open');
    await press(tester, 'I wrote it down');
    expect(answers, [null, true]);
  });

  testWidgets('of several data the tapped one is taken', (tester) async {
    final one = found(id: 'one');
    final two = found(id: 'two');
    await open(
      tester,
      (context) => showFoundSheet(context, [one, two], DateTime(2026, 12, 22)),
    );
    await press(tester, 'Data 2');
    await press(tester, 'Open');
    await press(tester, 'Cancel');
    expect(answers, [two, null]);
  });

  testWidgets('a join only happens with its button', (tester) async {
    var joins = 0;
    Future<Object?> show(
      BuildContext context, {
      JoinPreview preview = samplePreview,
      bool phoneCounts = false,
      bool isNew = false,
    }) => showJoinSheet(
      context,
      preview,
      place: BackupPlace.server,
      phoneCounts: phoneCounts,
      isNew: isNew,
      join: () async {
        joins++;
        return JoinEnd.done;
      },
    );

    await open(tester, show);
    expect(find.text('From iPhone'), findsOneWidget);
    await press(tester, 'Cancel');
    expect(joins, 0);
    await press(tester, 'Open');
    await press(tester, 'Put together');
    expect((joins, answers.last), (1, JoinEnd.done));

    await open(tester, (context) => show(context, isNew: true));
    expect(
      find.text('Something changed on this phone meanwhile'),
      findsOneWidget,
    );
    await press(tester, 'Cancel');

    await open(tester, (context) => show(context, phoneCounts: true));
    expect(find.text('Put together'), findsNothing);
    final button = tester.widget<ZButton>(
      find.widgetWithText(ZButton, 'Use it everywhere'),
    );
    expect(button.danger, isTrue);
    await press(tester, 'Cancel');

    await open(
      tester,
      (context) => show(
        context,
        preview: const JoinPreview(
          contents: BackupContents(onlyOnPhone: 3, isPhoneEmpty: true),
        ),
      ),
    );
    await press(tester, 'Get it');
    expect(joins, 2);
  });

  testWidgets('much that would go is kept or deleted', (tester) async {
    final given = <bool>[];
    await open(
      tester,
      (context) => showDeletedSheet(
        context,
        const MuchDeleted(isHere: false, workouts: 12),
        place: BackupPlace.server,
        answer: ({required deletes}) async {
          given.add(deletes);
          return JoinEnd.done;
        },
      ),
    );
    expect(find.text('12 workouts were deleted'), findsOneWidget);
    await press(tester, 'Keep them');
    await press(tester, 'Open');
    await press(tester, 'Delete them');
    expect(given, [false, true]);
  });

  testWidgets('going back says whether something is lost', (tester) async {
    for (final (mayLose, button) in [
      (false, 'Go back'),
      (true, 'Go back anyway'),
    ]) {
      await open(
        tester,
        (context) => showGoBackSheet(
          context,
          mayLose: mayLose,
          goBack: () async => GoBackEnd.done,
        ),
      );
      expect(
        find.textContaining('be lost'),
        mayLose ? findsOneWidget : findsNothing,
      );
      await press(tester, button);
    }
    expect(answers, [GoBackEnd.done, GoBackEnd.done]);
  });
}
