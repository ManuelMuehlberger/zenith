import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/ui/charts/fold.dart';

class _Fold extends CustomPainter {
  const _Fold(this.from, this.to);
  final double? from;
  final double? to;

  @override
  void paint(Canvas canvas, Size size) => paintFold(
    canvas,
    Offset.zero & size,
    stripe: const Color(0xFF111111),
    shade: const Color(0xFF999999),
    from: from,
    to: to,
  );

  @override
  bool shouldRepaint(_Fold old) => false;
}

void main() {
  testWidgets('shades every second pleat, between its edges', (tester) async {
    Future<void> pump(double? from, double? to) => tester.pumpWidget(
      Center(
        child: CustomPaint(
          painter: _Fold(from, to),
          size: const Size(foldWidth, 100),
        ),
      ),
    );
    final fold = find.byType(CustomPaint);

    await pump(null, null);
    expect(
      fold,
      paints
        ..path(
          color: const Color(0xFF999999),
          includes: const [Offset(17, 10), Offset(17, 90)],
          excludes: const [Offset(5, 50), Offset(12, 4), Offset(12, 97)],
        )
        ..path(
          color: const Color(0xFF999999),
          includes: const [Offset(40, 50)],
          excludes: const [Offset(28, 50)],
        ),
    );

    await pump(60, 0);
    expect(
      fold,
      paints..path(
        includes: const [Offset(17, 60)],
        excludes: const [Offset(17, 30)],
      ),
    );
  });

  testWidgets('a wider fold has more pleats, an even number', (tester) async {
    for (final (width, pleats) in [(20.0, 4), (foldWidth, 4), (100.0, 8)]) {
      await tester.pumpWidget(
        Center(
          child: CustomPaint(
            painter: const _Fold(null, null),
            size: Size(width, 100),
          ),
        ),
      );
      var drawn = 0;
      expect(
        find.byType(CustomPaint),
        paints..everything((method, args) {
          if (method == #clipPath) drawn++;
          return true;
        }),
      );
      expect(drawn, pleats);
    }
  });
}
