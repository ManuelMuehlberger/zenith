import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/set_kind.dart';
import 'package:zenith/theme/palettes.dart';
import 'package:zenith/theme/zenith_tokens.dart';
import 'package:zenith/ui/controls.dart';

import '../../helpers/contrast.dart';
import '../../helpers/dark.dart';
import '../../helpers/redesign_checks.dart';

const _label = 'Warm-up, change the kind of set';

void main() {
  late List<SetKind> chosen;
  late int removed;

  setUp(() {
    chosen = [];
    removed = 0;
  });

  Widget button({SetKind kind = SetKind.warmUp, bool removes = false}) =>
      ZSetKindButton(
        kind: kind,
        number: 2,
        name: kind.label,
        onChanged: chosen.add,
        onRemove: removes ? () => removed++ : null,
      );

  Future<void> open(WidgetTester tester) async {
    await tester.tap(find.byType(ZSetKindButton));
    await tester.pumpAndSettle();
  }

  testWidgets('says which set it changes and is large enough', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpZ(tester, button());

    expect(find.bySemanticsLabel(_label), findsOneWidget);
    expect(tester.getSize(find.byType(ZSetKindButton)), const Size(44, 44));
    await expectAccessibleTargets(tester);
    semantics.dispose();
  });

  testWidgets('a normal set shows its number, the others a curve', (
    tester,
  ) async {
    await pumpZ(tester, button(kind: SetKind.normal));
    expect(find.text('2'), findsOneWidget);

    await pumpZ(tester, button());
    expect(find.text('2'), findsNothing);
  });

  testWidgets('the menu names the three kinds and marks the current one', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await pumpZ(tester, button());
    await open(tester);

    for (final text in [
      'Warm-up',
      'Does not count',
      'Set',
      'Counts for everything',
      'Wind-down',
      'Counts as volume only',
    ]) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
    expect(find.text('Remove set'), findsNothing);
    expect(
      tester.getSemantics(find.bySemanticsLabel('Warm-up, Does not count')),
      isSemantics(isSelected: true, isButton: true),
    );
    semantics.dispose();
  });

  testWidgets('choosing a kind tells it once and closes the menu', (
    tester,
  ) async {
    await pumpZ(tester, button());
    await open(tester);

    await tester.tap(find.text('Wind-down'));
    await tester.pumpAndSettle();

    expect(chosen, [SetKind.windDown]);
    expect(find.text('Does not count'), findsNothing);
  });

  testWidgets('the current kind, a tap outside and back change nothing', (
    tester,
  ) async {
    await pumpZ(tester, button());

    await open(tester);
    await tester.tap(find.text('Warm-up'));
    await tester.pumpAndSettle();
    await open(tester);
    await tester.tapAt(const Offset(4, 800));
    await tester.pumpAndSettle();
    await open(tester);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(find.text('Does not count'), findsNothing);
    expect(chosen, isEmpty);
  });

  testWidgets('a set can be removed where that is offered', (tester) async {
    await pumpZ(tester, button(removes: true));
    await open(tester);

    await tester.tap(find.text('Remove set'));
    await tester.pumpAndSettle();

    expect(removed, 1);
    expect(chosen, isEmpty);
  });

  testWidgets('the menu stays on screen with large text and without motion', (
    tester,
  ) async {
    await pumpZ(
      tester,
      Align(alignment: Alignment.bottomRight, child: button(removes: true)),
      size: const Size(320, 640),
      textScale: 2,
      calm: true,
    );

    await tester.tap(find.byType(ZSetKindButton));
    await tester.pump();
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(tester.hasRunningAnimations, isFalse);
    final item = tester.getRect(find.text('Does not count'));
    expect(item.left, greaterThanOrEqualTo(0));
    expect(item.right, lessThanOrEqualTo(320));
  });

  testWidgets('the menu reads in dark and marks the current kind', (
    tester,
  ) async {
    await pumpZ(tester, button(removes: true), dark: true);
    await open(tester);

    final menu = find.ancestor(
      of: find.text('Does not count'),
      matching: find.byType(IntrinsicWidth),
    );
    expectTextsRead(tester, menu);
    expectIconsRead(tester, menu);
    // On a sheet of the same colour only the edge tells them apart.
    final edge = Color.alphaBlend(ShadowTones.dark.menuEdge, ZColors.dark.card);
    expect(contrastOf(edge, ZColors.dark.card), greaterThan(1.5));
    final current = groundsOf(tester, find.text('Does not count')).single;
    final other = groundsOf(tester, find.text('Counts for everything')).single;
    expect(current.computeLuminance(), greaterThan(other.computeLuminance()));
  });

  group('the line of kinds', () {
    Widget line({
      SetKind kind = SetKind.normal,
      bool removes = true,
      bool onDark = false,
    }) => ZSetKinds(
      kind: kind,
      name: 'Set 3',
      onDark: onDark,
      onChanged: chosen.add,
      onRemove: removes ? () => removed++ : null,
    );

    testWidgets('a tap changes the kind at once, the chosen one does not', (
      tester,
    ) async {
      await pumpZ(tester, line());

      await tester.tap(find.text('Set'));
      await tester.tap(find.text('Warm-up'));
      await tester.tap(find.text('Wind-down'));

      expect(chosen, [SetKind.warmUp, SetKind.windDown]);
    });

    testWidgets('says what counts, which is chosen and what the bin takes', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await pumpZ(tester, line(kind: SetKind.warmUp));

      expect(
        tester.getSemantics(find.bySemanticsLabel('Warm-up, does not count')),
        isSemantics(isButton: true, isSelected: true),
      );
      expect(
        find.bySemanticsLabel('Set, counts for everything'),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel('Wind-down, counts as volume only'),
        findsOneWidget,
      );
      await tester.tap(find.bySemanticsLabel('Remove set 3'));
      expect(removed, 1);
      await expectAccessibleTargets(tester);
      semantics.dispose();
    });

    testWidgets('has no bin where the set stays', (tester) async {
      await pumpZ(tester, line(removes: false));

      expect(find.bySemanticsLabel('Remove set 3'), findsNothing);
    });

    testWidgets('wraps with large text and keeps the bin', (tester) async {
      await pumpZ(
        tester,
        Padding(padding: const EdgeInsets.all(28), child: line()),
        size: const Size(320, 700),
        textScale: 2,
      );

      expect(tester.takeException(), isNull);
      expect(
        find.bySemanticsLabel('Remove set 3').hitTestable(),
        findsOneWidget,
      );
      expect(
        tester.getTopLeft(find.text('Wind-down')).dy,
        greaterThan(tester.getTopLeft(find.text('Warm-up')).dy),
      );
    });

    testWidgets('can be read on both grounds', (tester) async {
      for (final onDark in [false, true]) {
        await pumpZ(tester, inDark(line(onDark: onDark)));
        await tester.pumpAndSettle();
        final z = tester.element(find.byType(ZSetKinds)).z;
        final ground = onDark ? z.training : z.card;
        expect(
          contrastOf(onDark ? z.onNightSoft : z.inkSoft, ground),
          greaterThan(4.5),
        );
      }
    });
  });
}
