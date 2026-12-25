import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/app/app_state.dart';
import 'package:zenith/dev/sample_phone_store.dart';
import 'package:zenith/dev/sample_stores.dart';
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

  test('without a choice a long history opens with 4 weeks', () async {
    final stores = SampleStores(now: () => DateTime(2026, 12, 22, 18));
    final phone = stores.phone! as SamplePhoneStore..timeframe = null;

    expect(AppState(stores).timeframe.value, Timeframe.weeks4);
    expect(phone.timeframe, isNull);
  });

  test('a choice is kept on the phone and told once', () {
    final stores = SampleStores(now: () => DateTime(2026, 12, 22, 18));
    final timeframe = AppState(stores).timeframe;
    var told = 0;
    timeframe.addListener(() => told++);

    timeframe.value = Timeframe.months6;
    timeframe.value = Timeframe.months6;

    expect(stores.phone!.timeframe, Timeframe.months6);
    expect(AppState(stores).timeframe.value, Timeframe.months6);
    expect(told, 1);
  });

  test('the first week shows 7 days and keeps the choice', () {
    final stores = SampleStores(
      variant: SampleVariant.firstWeek,
      now: () => DateTime(2026, 12, 22, 18),
    );
    final phone = stores.phone! as SamplePhoneStore
      ..timeframe = Timeframe.months6;

    expect(AppState(stores).timeframe.value, Timeframe.days7);
    expect(phone.timeframe, Timeframe.months6);
  });
}
