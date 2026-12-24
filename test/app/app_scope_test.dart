import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/app/app_scope.dart';
import 'package:zenith/dev/sample_stores.dart';

void main() {
  testWidgets('hands the stores down and follows new ones', (tester) async {
    final seen = <Object>[];
    final child = Builder(
      builder: (context) {
        seen.add(AppScope.of(context));
        return const SizedBox();
      },
    );
    final first = SampleStores();
    final second = SampleStores();

    await tester.pumpWidget(AppScope(stores: first, child: child));
    await tester.pumpWidget(AppScope(stores: second, child: child));

    expect(seen, [first, second]);
  });
}
