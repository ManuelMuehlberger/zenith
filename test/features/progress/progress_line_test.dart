import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/features/progress/progress_axis.dart';
import 'package:zenith/features/progress/progress_line.dart';
import 'package:zenith/ui/charts/fold.dart';

const _line = Color(0xFF000001);
const _ground = Color(0xFFFFFFFF);
const _accent = Color(0xFF000002);

ProgressLinePainter _painter(
  List<double?> values, {
  int chosen = 0,
  List<int> breaks = const [],
}) => ProgressLinePainter(
  values: values,
  weaker: [for (final value in values) value == 10],
  axis: ProgressAxis.around(
    total: values.length,
    chosen: chosen,
    breaks: breaks,
  ),
  chosen: chosen,
  line: _line,
  ground: _ground,
  accent: _accent,
  marker: _accent,
);

Widget _chart(ProgressLinePainter painter) => Center(
  child: SizedBox(
    width: 330,
    height: ProgressLinePainter.height,
    child: CustomPaint(painter: painter),
  ),
);

void main() {
  testWidgets('a line stops across a folded interval', (tester) async {
    final split = _painter([1, 2, 3, 4], breaks: [1]);
    expect(split.shouldRepaint(_painter([1, 2, 3, 4])), isTrue);
    await tester.pumpWidget(_chart(split));
    var paths = 0;
    final pleats = <Rect>[];
    expect(
      find.byType(CustomPaint).last,
      paints..everything((method, args) {
        if (method == #clipPath) pleats.add((args.first as Path).getBounds());
        if (method == #drawPath)
          paths = (args.first as Path).computeMetrics().length;
        return true;
      }),
    );
    expect(paths, 2);
    expect(pleats, hasLength(4));
    expect(
      (pleats.first.left + pleats.last.right) / 2,
      closeTo(split.axis.foldCenter(1, 330), .01),
    );
  });

  testWidgets('a fold hangs from the line beside it', (tester) async {
    Future<double> top(List<double?> values, int after) async {
      await tester.pumpWidget(_chart(_painter(values, breaks: [after])));
      final tops = <double>[];
      expect(
        find.byType(CustomPaint).last,
        paints..everything((method, args) {
          if (method == #clipPath) {
            tops.add((args.first as Path).getBounds().top);
          }
          return true;
        }),
      );
      return tops.first;
    }

    // The highest value is 8 below the top edge.
    expect(await top([4, 4, 1, 4], 0), 8);
    // Low ones keep room for the pleats.
    expect(await top([1, 1, 4, 1], 0), ProgressLinePainter.height - foldLeast);
    // Not done at the break: the nearest time before it counts, else after it.
    expect(await top([4, null, null, 1], 1), 8);
    expect(await top([null, null, 4, 1], 0), 8);
    expect(await top([1, 4, null, null], 3), 8);
  });

  testWidgets('a left out exercise folds from one dot to the next', (
    tester,
  ) async {
    final values = <double?>[1, null, null, null, null, null, 2];
    final painter = ProgressLinePainter(
      gaps: const [(0, 6)],
      values: values,
      weaker: [for (final _ in values) false],
      axis: ProgressAxis.around(total: values.length, chosen: 0),
      chosen: 0,
      line: _line,
      ground: _ground,
      accent: _accent,
      marker: _accent,
    );
    await tester.pumpWidget(_chart(painter));
    final pleats = <Rect>[];
    expect(
      find.byType(CustomPaint).last,
      paints..everything((method, args) {
        if (method == #clipPath) pleats.add((args.first as Path).getBounds());
        return true;
      }),
    );

    expect(pleats.first.left, 15);
    expect(pleats.last.right, closeTo(315, .01));
    expect(pleats.length, 26);
    expect(pleats.first.width, closeTo(foldWidth / 4, .5));
  });

  testWidgets('breaks at a gap and marks weak and chosen times', (
    tester,
  ) async {
    await tester.pumpWidget(_chart(_painter([20, null, 10, 30], chosen: 3)));

    final radii = <double>[];
    var subpaths = 0;
    expect(
      find.byType(CustomPaint).last,
      paints..everything((method, arguments) {
        if (method == #drawCircle) radii.add(arguments[1] as double);
        if (method == #drawPath) {
          subpaths = (arguments[0] as Path).computeMetrics().length;
        }
        return true;
      }),
    );
    // One stretch with a line: the first dot stands alone.
    expect(subpaths, 1);
    // Plain, hollow with its ring, chosen with its ring.
    expect(radii, [2.4, 3.5, 3.5, 5.5, 5.5]);
  });

  testWidgets('draws equal values in the middle, nothing without any', (
    tester,
  ) async {
    await tester.pumpWidget(_chart(_painter([5, 5])));
    expect(find.byType(CustomPaint).last, paints..circle(x: 8, y: 29));

    await tester.pumpWidget(_chart(_painter([null, null])));
    expect(find.byType(CustomPaint).last, paintsNothing);
  });

  test('paints again only when something changed', () {
    final painter = _painter([1, 2]);

    expect(painter.shouldRepaint(_painter([1, 2])), isFalse);
    expect(painter.shouldRepaint(_painter([1, 3])), isTrue);
    expect(painter.shouldRepaint(_painter([1, 2], chosen: 1)), isTrue);
  });
}
