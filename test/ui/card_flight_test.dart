import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/ui/card_flight.dart';

void main() {
  test('a part of the way runs from 0 to 1', () {
    final parts = [
      for (final at in const [0.0, 0.5, 0.75, 1.0])
        CardLanding.during(AlwaysStoppedAnimation(at), 0.5, 1).value,
    ];
    expect(parts, [0, 0, 0.5, 1]);
  });

  testWidgets('the words are gone after a third of the way', (tester) async {
    Future<double> opacity(double at) async {
      await tester.pumpWidget(
        LeavingWords(at: AlwaysStoppedAnimation(at), child: const SizedBox()),
      );
      return tester
          .widget<FadeTransition>(find.byType(FadeTransition))
          .opacity
          .value;
    }

    expect(await opacity(0), 1);
    expect(await opacity(0.4), 0);
  });
}
