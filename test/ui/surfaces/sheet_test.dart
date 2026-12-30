import 'dart:async';

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/theme/zenith_tokens.dart';
import 'package:zenith/ui/controls.dart';
import 'package:zenith/ui/surfaces.dart';

import '../../helpers/redesign_checks.dart';

var _closed = 0;

Future<void> _open(
  BuildContext context, {
  String title = 'Rest',
  WidgetBuilder? builder,
  WidgetBuilder? bottom,
}) => showZSheet<void>(
  context,
  title: title,
  builder: builder ?? (_) => const Text('content'),
  bottom: bottom,
).then((_) => _closed++);

/// A button that opens a sheet.
Widget _opener({WidgetBuilder? builder, WidgetBuilder? bottom}) => Builder(
  builder: (context) => TextButton(
    onPressed: () =>
        unawaited(_open(context, builder: builder, bottom: bottom)),
    child: const Text('go'),
  ),
);

Future<void> _tapOpener(WidgetTester tester) async {
  await tester.tap(find.text('go'));
  await tester.pumpAndSettle();
}

void main() {
  setUp(() => _closed = 0);

  testWidgets('an open sheet follows when the phone turns dark', (
    tester,
  ) async {
    Color ground() => tester
        .widgetList<ColoredBox>(
          find.ancestor(
            of: find.text('content'),
            matching: find.byType(ColoredBox),
          ),
        )
        .first
        .color;
    await pumpZ(tester, _opener());
    await _tapOpener(tester);
    expect(ground(), ZColors.light.card);

    await pumpZ(tester, _opener(), dark: true);
    await tester.pumpAndSettle();

    expect(ground(), ZColors.dark.card);
  });

  testWidgets('the longest name of an exercise is not cut', (tester) async {
    const name = 'Dumbbell Horizontal Internal Shoulder Rotation';
    await pumpZ(
      tester,
      Builder(
        builder: (context) => TextButton(
          onPressed: () => unawaited(
            showZSheet<void>(
              context,
              title: name,
              titleEnd: (_) => const SizedBox.square(dimension: 48),
              builder: (_) => const Text('content'),
            ),
          ),
          child: const Text('go'),
        ),
      ),
      size: const Size(360, 780),
    );
    await _tapOpener(tester);

    final title = tester.renderObject<RenderParagraph>(find.text(name));
    expect(title.didExceedMaxLines, isFalse);
  });

  testWidgets('a line can stand below the title', (tester) async {
    await pumpZ(
      tester,
      Builder(
        builder: (context) => TextButton(
          onPressed: () => unawaited(
            showZSheet<void>(
              context,
              title: 'Squat',
              subtitle: 'Barbell',
              builder: (_) => const Text('content'),
            ),
          ),
          child: const Text('go'),
        ),
      ),
    );
    await _tapOpener(tester);

    expect(
      tester.getTopLeft(find.text('Barbell')).dy,
      greaterThanOrEqualTo(tester.getBottomLeft(find.text('Squat')).dy),
    );
  });

  final ways = <String, Future<void> Function(WidgetTester)>{
    'a tap outside': (tester) => tester.tapAt(const Offset(10, 10)),
    'a swipe down': (tester) =>
        tester.fling(find.text('content'), const Offset(0, 300), 1000),
    'the back gesture': (tester) => tester.binding.handlePopRoute(),
    'popping': (tester) async =>
        Navigator.of(tester.element(find.text('content'))).pop(),
  };
  for (final MapEntry(key: way, value: close) in ways.entries) {
    testWidgets('a sheet closes with $way', (tester) async {
      await pumpZ(tester, _opener());
      await _tapOpener(tester);
      expect(find.text('Rest'), findsOneWidget);

      await close(tester);
      await tester.pumpAndSettle();

      expect(find.text('content'), findsNothing);
      expect(_closed, 1);
    });
  }

  testWidgets('a note stays above the button of a sheet', (tester) async {
    await pumpZ(
      tester,
      _opener(bottom: (_) => ZButton('Done', onPressed: () {})),
    );
    await _tapOpener(tester);

    showZNote(tester.element(find.text('content')), 'Saved');
    await tester.pumpAndSettle();

    expect(
      tester.getBottomLeft(find.text('Saved')).dy,
      lessThan(tester.getTopLeft(find.byType(ZButton)).dy),
    );
    await tester.pump(const Duration(seconds: 4));
  });

  testWidgets('a soft line stands over the title', (tester) async {
    await pumpZ(
      tester,
      Builder(
        builder: (context) => TextButton(
          onPressed: () => unawaited(
            showZSheet<void>(
              context,
              above: 'Backup from 3 December',
              title: '214 workouts come back',
              builder: (_) => const Text('content'),
            ),
          ),
          child: const Text('go'),
        ),
      ),
    );
    await _tapOpener(tester);

    final above = find.text('Backup from 3 December');
    expect(
      tester.getBottomLeft(above).dy,
      lessThanOrEqualTo(
        tester.getTopLeft(find.text('214 workouts come back')).dy,
      ),
    );
    expect(
      tester.widget<Text>(above).style!.color,
      tester.element(above).z.inkSoft,
    );
  });

  testWidgets('a second sheet replaces the first', (tester) async {
    await pumpZ(
      tester,
      _opener(
        builder: (context) => TextButton(
          onPressed: () => unawaited(_open(context, title: 'Second')),
          child: const Text('next'),
        ),
      ),
    );
    await _tapOpener(tester);

    await tester.tap(find.text('next'));
    await tester.pumpAndSettle();

    expect(find.text('Second'), findsOneWidget);
    expect(find.text('Rest'), findsNothing);
    expect(_closed, 1);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Second'), findsNothing);
    expect(find.text('go'), findsOneWidget);
  });

  testWidgets('field and button stay above the keyboard', (tester) async {
    await pumpZ(
      tester,
      _opener(
        builder: (_) => const Column(
          children: [SizedBox(height: 900), TextField(), SizedBox(height: 20)],
        ),
        bottom: (_) => ZButton('Done', onPressed: () {}),
      ),
    );
    await _tapOpener(tester);
    expect(tester.getBottomLeft(find.text('Done')).dy, lessThan(844 - 24));

    await tester.showKeyboard(find.byType(TextField));
    tester.view.viewInsets = const FakeViewPadding(bottom: 336);
    addTearDown(tester.view.resetViewInsets);
    await tester.pumpAndSettle();

    final button = tester.getRect(find.byType(ZButton));
    expect(button.bottom, 844 - 336 - 24);
    expect(
      tester.getRect(find.byType(TextField)).bottom,
      lessThanOrEqualTo(button.top),
    );
  });

  testWidgets('a tall sheet is 90% high and scrolls', (tester) async {
    await pumpZ(
      tester,
      _opener(
        builder: (_) => const SizedBox(height: 2000),
        bottom: (_) => ZButton('Done', onPressed: () {}),
      ),
    );
    await _tapOpener(tester);

    expect(tester.getSize(find.byType(BottomSheet)).height, 844 * 0.9);
    expect(tester.getBottomLeft(find.byType(ZButton)).dy, 844 - 24);
  });

  testWidgets('its targets are named and large text fits', (tester) async {
    await pumpZ(
      tester,
      _opener(bottom: (_) => ZButton('Done', onPressed: () {})),
      size: const Size(360, 780),
      textScale: 2,
    );
    await _tapOpener(tester);

    expect(tester.takeException(), isNull);
    await expectAccessibleTargets(tester);
  });

  testWidgets('with reduced motion it is there at once', (tester) async {
    await pumpZ(tester, _opener(), calm: true);

    await tester.tap(find.text('go'));
    await tester.pump();
    await tester.pump();

    expect(tester.getBottomLeft(find.byType(BottomSheet)).dy, 844);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('a picker gets the whole width, with its number beside the '
      'title', (tester) async {
    await pumpZ(
      tester,
      Builder(
        builder: (context) => TextButton(
          onPressed: () => unawaited(
            showZSheet<void>(
              context,
              title: 'Set 3',
              titleEnd: (_) => const Text('60 kg'),
              scrolls: false,
              builder: (_) => const SizedBox(key: Key('whole'), height: 100),
            ),
          ),
          child: const Text('go'),
        ),
      ),
    );
    await _tapOpener(tester);

    expect(tester.getSize(find.byKey(const Key('whole'))).width, 390);
    expect(
      tester.getCenter(find.text('60 kg')).dy,
      closeTo(tester.getCenter(find.text('Set 3')).dy, 4),
    );
    expect(
      tester.getCenter(find.text('60 kg')).dx,
      greaterThan(tester.getCenter(find.text('Set 3')).dx),
    );
  });
}
