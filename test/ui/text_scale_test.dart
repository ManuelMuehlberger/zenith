import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/theme/zenith_theme.dart';
import 'package:zenith/ui/surfaces.dart';
import 'package:zenith/ui/text_scale.dart';

import '../helpers/android_text_scaler.dart';

Future<void> _pump(WidgetTester tester, TextScaler scaler, Widget child) =>
    tester.pumpWidget(
      MaterialApp(
        theme: zenithTheme(),
        home: MediaQuery(
          data: MediaQueryData(textScaler: scaler),
          child: Scaffold(body: child),
        ),
      ),
    );

void main() {
  for (final (name, of) in [
    ('iPhone', TextScaler.linear),
    ('Android', AndroidTextScaler.new),
  ]) {
    testWidgets('text is large from 130% on, on $name', (tester) async {
      for (final (setting, isLarge) in [
        (1.0, false),
        (1.15, false),
        (1.3, true),
        (2.0, true),
      ]) {
        late double scale;
        late bool large;
        await _pump(
          tester,
          of(setting),
          Builder(
            builder: (context) {
              scale = textScaleOf(context);
              large = hasLargeText(context);
              return const SizedBox();
            },
          ),
        );
        expect(scale, closeTo(setting, 0.001));
        expect(large, isLarge, reason: '$setting');
      }
    });

    testWidgets('a value moves below its name at 130%, on $name', (
      tester,
    ) async {
      const row = ZRow(title: 'Weekly goal', value: '3 workouts');
      double below(WidgetTester tester) =>
          tester.getTopLeft(find.text('3 workouts')).dy -
          tester.getTopLeft(find.text('Weekly goal')).dy;

      await _pump(tester, of(1), row);
      expect(below(tester), lessThan(10));
      await _pump(tester, of(1.3), row);
      expect(below(tester), greaterThan(15));
    });
  }
}
