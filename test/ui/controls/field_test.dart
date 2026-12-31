import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/theme/zenith_tokens.dart';
import 'package:zenith/ui/controls.dart';
import 'package:zenith/ui/icons.dart';

import '../../helpers/redesign_checks.dart';

Finder _semantics(String label) => find.bySemanticsLabel(label);

void main() {
  testWidgets('a bold field writes in the text of a row title', (tester) async {
    for (final bold in [false, true]) {
      await pumpZ(
        tester,
        ZTextField(
          label: 'Name',
          controller: TextEditingController(),
          bold: bold,
        ),
      );

      expect(
        tester.widget<TextField>(find.byType(TextField)).style!.fontVariations,
        (bold ? ZText.name : ZText.body).fontVariations,
      );
    }
  });

  testWidgets('only words are corrected, and a secret is not shown', (
    tester,
  ) async {
    for (final (input, keyboard) in [
      (ZFieldInput.words, TextInputType.text),
      (ZFieldInput.address, TextInputType.url),
      (ZFieldInput.code, TextInputType.visiblePassword),
      (ZFieldInput.secret, TextInputType.visiblePassword),
    ]) {
      final text = TextEditingController(text: 'abc');
      addTearDown(text.dispose);
      await pumpZ(
        tester,
        ZTextField(label: 'Password', input: input, controller: text),
      );
      final field = tester.widget<TextField>(find.byType(TextField));
      final isWords = input == ZFieldInput.words;
      expect(field.keyboardType, keyboard);
      expect(field.autocorrect, isWords);
      expect(field.enableSuggestions, isWords);
      expect(field.obscureText, input == ZFieldInput.secret);
    }
  });

  testWidgets('a field is read with its label and shows its hint', (
    tester,
  ) async {
    final text = TextEditingController();
    addTearDown(text.dispose);
    await pumpZ(
      tester,
      ZTextField(
        label: 'Search exercises',
        hint: 'Search',
        kind: ZFieldKind.search,
        leading: const ZGlyph(ZIcon.search, size: 22),
        controller: text,
      ),
    );

    expect(find.text('Search'), findsOneWidget);
    expect(
      tester.getSize(find.byType(TextField)).height,
      moreOrLessEquals(52, epsilon: 0.5),
    );
    expect(_semantics('Search exercises'), findsOneWidget);
    await expectAccessibleTargets(tester);
  });

  testWidgets('each field has its height', (tester) async {
    final text = TextEditingController(text: 'Zercher squat');
    addTearDown(text.dispose);
    for (final (kind, lines, height) in const [
      (ZFieldKind.filled, 1, 56.0),
      (ZFieldKind.filled, 3, 88.0),
      (ZFieldKind.name, 1, 52.0),
      (ZFieldKind.title, 1, 60.0),
    ]) {
      await pumpZ(
        tester,
        ZTextField(
          label: 'Name',
          kind: kind,
          maxLines: lines,
          controller: text,
        ),
      );
      await tester.pumpAndSettle();

      expect(
        tester.getSize(find.byType(TextField)).height,
        moreOrLessEquals(height, epsilon: 1),
        reason: '$kind with $lines lines',
      );
    }
  });

  testWidgets('a field stands out from the sheet in dark', (tester) async {
    final text = TextEditingController();
    addTearDown(text.dispose);
    await pumpZ(
      tester,
      ZTextField(label: 'Notes', controller: text),
      dark: true,
    );

    final fill = tester
        .widget<TextField>(find.byType(TextField))
        .decoration!
        .fillColor;
    expect(fill, ZColors.dark.fill);
    expect(fill, isNot(ZColors.dark.card));
  });

  testWidgets('a field of several lines keeps them all in view', (
    tester,
  ) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    Future<double> below(int lines, {double textScale = 1}) async {
      await pumpZ(
        tester,
        ZTextField(label: 'Note', controller: controller, maxLines: lines),
        textScale: textScale,
      );
      return tester
          .widget<EditableText>(find.byType(EditableText))
          .scrollPadding
          .bottom;
    }

    expect(await below(1), 20);
    final three = await below(3);
    expect(three, greaterThan(20 + 2 * 17));
    expect(await below(3, textScale: 2), greaterThan(three + 2 * 17));
  });
}
