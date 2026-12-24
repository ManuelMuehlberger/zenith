// What the wheel and ruler tests share.
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/ui/training.dart';

String plain(double value) => value == value.roundToDouble()
    ? value.toStringAsFixed(0)
    : value.toString();

const _lbInKg = 0.45359237;

/// What a wheel or ruler reported, and the value its parent holds.
class Parent {
  Parent(this.value);
  double value;
  final reported = <double>[];
  var opened = 0;
  final rolling = ValueNotifier<double?>(null);
  late StateSetter rebuild;

  Widget wheel({double step = 1, double min = 1, double max = 50}) =>
      StatefulBuilder(
        builder: (context, setState) {
          rebuild = setState;
          return SizedBox(
            width: 116,
            child: NumberWheel(
              value: value,
              grid: StepGrid(step),
              min: min,
              max: max,
              format: plain,
              onChanged: (next) {
                reported.add(next);
                setState(() => value = next);
              },
              onTapValue: () => opened++,
              label: 'Reps',
            ),
          );
        },
      );

  Widget ruler({bool large = false}) => StatefulBuilder(
    builder: (context, setState) {
      rebuild = setState;
      return SizedBox(
        width: 350,
        child: ZRuler(
          value: value,
          grid: const StepGrid(0.1),
          min: 20,
          max: 300,
          major: 10,
          large: large,
          format: plain,
          label: 'Body weight',
          onChanged: (next) {
            reported.add(next);
            setState(() => value = next);
          },
          earlier: const [70, 71],
          rolling: rolling,
        ),
      );
    },
  );
}

/// Counts the haptic ticks from now on.
List<Object?> countTicks(WidgetTester tester) {
  final ticks = <Object?>[];
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    SystemChannels.platform,
    (call) async {
      if (call.method == 'HapticFeedback.vibrate') ticks.add(call.arguments);
      return null;
    },
  );
  addTearDown(
    () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      null,
    ),
  );
  return ticks;
}

/// Drags so slowly that it is no flick.
Future<void> slowDrag(WidgetTester tester, Finder finder, Offset by) async {
  await tester.timedDrag(finder, by, const Duration(seconds: 5));
  await tester.pumpAndSettle();
}

/// Flicks a ruler upwards in value and stops the time while it still rolls.
Future<void> flickAndCatchRolling(WidgetTester tester) async {
  await tester.fling(find.byType(ZRuler), const Offset(-100, 0), 3000);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
}

/// The text of the number that follows the ruler.
String rollingText(WidgetTester tester) => tester
    .widget<Text>(
      find.descendant(
        of: find.byType(RollingNumber),
        matching: find.byType(Text),
      ),
    )
    .data!;
