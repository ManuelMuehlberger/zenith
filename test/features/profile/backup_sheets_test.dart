import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/backup_contents.dart';
import 'package:zenith/features/profile/backup_sheets.dart';
import 'package:zenith/theme/zenith_tokens.dart';

import '../../helpers/dark.dart';
import '../../helpers/redesign_checks.dart';
import 'profile_harness.dart';

final _normal = BackupContents(
  onlyInBackup: 214,
  inBoth: 1,
  onlyOnPhone: 38,
  bodyWeights: 31,
  ownExercises: 2,
  plans: const ['Push day', 'Legs'],
  savedAt: DateTime(2026, 12, 3, 9),
);

/// What the last sheet was answered with.
Object? _answer;

Future<void> _open(
  WidgetTester tester,
  BackupContents backup, {
  Size size = tallSize,
  double textScale = 1,
  bool dark = false,
  bool replace = false,
  bool stopsSaving = false,
}) async {
  _answer = 'open';
  await pumpZ(
    tester,
    Builder(
      builder: (context) => TextButton(
        onPressed: () => unawaited(
          (replace
                  ? showReplaceSheet(context, backup, stopsSaving: stopsSaving)
                  : showBackupSheet(
                      context,
                      backup,
                      today: DateTime(2026, 12, 30),
                    ))
              .then((answer) => _answer = answer),
        ),
        child: const Text('go'),
      ),
    ),
    size: size,
    textScale: textScale,
    dark: dark,
  );
  await tap(tester, 'go');
}

/// The parts of the bar from left to right.
List<(Color, double)> _bar(WidgetTester tester) => [
  for (final part in tester.widgetList<ColoredBox>(
    find.descendant(
      of: find.byType(ClipPath),
      matching: find.byType(ColoredBox),
    ),
  ))
    (part.color, tester.getSize(find.byWidget(part)).width),
];

void main() {
  testWidgets('names what comes, what is in both and what stays', (
    tester,
  ) async {
    await _open(tester, _normal);

    expect(find.text('Backup from 3 December'), findsOneWidget);
    expect(find.text('214 workouts come back'), findsOneWidget);
    for (final (label, count) in [
      ('Only in the backup', '214'),
      ('In both', '1'),
      ('Only on this phone', '38'),
    ]) {
      expect(
        find.bySemanticsLabel(RegExp('$label\n$count')),
        findsOneWidget,
        reason: label,
      );
    }
    expect(
      find.text(
        'Also 31 body weights, 2 of your own exercises and the workouts '
        'Push day and Legs.',
      ),
      findsOneWidget,
    );
    final z = tester.element(find.text('In both')).z;
    final [(one, wide), (two, narrow), (three, some)] = _bar(tester);
    expect([one, two, three], [z.accent, z.ink, z.dashed]);
    expect(wide, greaterThan(some));
    expect(some, greaterThan(narrow));
    expect(narrow, greaterThanOrEqualTo(16));

    await tap(tester, 'Add them');
    expect(_answer, BackupChoice.add);
  });

  testWidgets('has the words for one, and only what there is', (tester) async {
    await _open(tester, const BackupContents(onlyInBackup: 1));

    expect(find.text('1 workout comes back'), findsOneWidget);
    expect(find.text('In both'), findsNothing);
    expect(find.text('Only on this phone'), findsNothing);
    expect(find.textContaining('Also'), findsNothing);
    expect(find.textContaining('Backup from'), findsNothing);
    expect(_bar(tester), hasLength(1));
    await tap(tester, 'Replace everything instead');
    expect(_answer, BackupChoice.replace);
  });

  testWidgets('has no main button when there is nothing new', (tester) async {
    await _open(tester, const BackupContents(inBoth: 271, onlyOnPhone: 1));

    expect(find.text('You have all of it already'), findsOneWidget);
    expect(find.text('There is nothing to add.'), findsOneWidget);
    expect(find.text('Add them'), findsNothing);
    expect(find.text('Replace everything instead'), findsOneWidget);
    await tap(tester, 'Cancel');
    expect(_answer, isNull);
  });

  testWidgets('restores all on a phone without own data', (tester) async {
    await _open(
      tester,
      const BackupContents(
        onlyInBackup: 271,
        bodyWeights: 58,
        isPhoneEmpty: true,
      ),
    );

    expect(find.text('Also 58 body weights and your settings.'), findsOne);
    expect(find.text('Add them'), findsNothing);
    expect(find.text('Replace everything instead'), findsNothing);
    await tap(tester, 'Restore');
    expect(_answer, BackupChoice.replace);
  });

  testWidgets('replacing says what is lost and needs a clear yes', (
    tester,
  ) async {
    await _open(tester, _normal, replace: true);
    expect(
      find.textContaining('38 workouts on this phone are deleted.'),
      findsOneWidget,
    );
    await tap(tester, 'Back');
    expect(_answer, isFalse);

    await tap(tester, 'go');
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(_answer, isFalse);

    await tap(tester, 'go');
    await tap(tester, 'Replace everything');
    expect(_answer, isTrue);
  });

  testWidgets('replacing says that the automatic backup stops', (tester) async {
    final stops = find.textContaining('The automatic backup stops');
    await _open(tester, _normal, replace: true);
    expect(stops, findsNothing);
    await tap(tester, 'Back');

    await tester.pumpWidget(const SizedBox.shrink());
    await _open(tester, _normal, replace: true, stopsSaving: true);
    expect(stops, findsOneWidget);
    await tap(tester, 'Back');
  });

  for (final replace in [false, true]) {
    final name = replace ? 'the question' : 'the comparison';
    testWidgets('$name fits with 200% text and in dark', (tester) async {
      await _open(tester, _normal, replace: replace);
      await expectAccessibleTargets(tester);
      await tester.pumpWidget(const SizedBox.shrink());

      await _open(
        tester,
        _normal,
        size: smallSize,
        textScale: 2,
        dark: true,
        replace: replace,
      );
      expect(tester.takeException(), isNull);
      for (final text
          in replace
              ? ['Replace everything?', 'Back']
              : ['Backup from 3 December', '214 workouts come back']) {
        expectTextsRead(tester, find.text(text));
      }
      await tap(tester, replace ? 'Back' : 'Add them');
      expect(_answer, replace ? isFalse : BackupChoice.add);
    });
  }
}
