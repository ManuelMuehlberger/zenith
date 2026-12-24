import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/app/app_state.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/ui/navigation.dart';

void main() {
  testWidgets('starts on Home with 7 days and is handed down', (tester) async {
    final state = AppState();
    late AppState found;

    await tester.pumpWidget(
      AppStateScope(
        state: state,
        child: Builder(
          builder: (context) {
            found = AppState.of(context);
            return const SizedBox();
          },
        ),
      ),
    );

    expect(found, state);
    expect(state.tab.value, ZTab.home);
    expect(state.timeframe.value, Timeframe.days7);
  });
}
