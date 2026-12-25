import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../domain/insights.dart';
import '../domain/periods.dart';
import '../domain/stores.dart';
import '../ui/navigation.dart';

/// What pages share. Lives as long as the app is open.
class AppState {
  AppState([AppStores? stores]) : timeframe = TimeframeChoice(stores);

  /// The selected tab.
  final tab = ValueNotifier(ZTab.home);

  /// The timeframe of all Insights pages (HD3).
  final ValueNotifier<Timeframe> timeframe;

  static AppState of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppStateScope>()!.state;
}

class AppStateScope extends InheritedWidget {
  const AppStateScope({required this.state, required super.child, super.key});
  final AppState state;

  @override
  bool updateShouldNotify(AppStateScope oldWidget) => state != oldWidget.state;
}

/// Reads as what the pages show, see [shownTimeframe], and keeps what is set as
/// the choice of the person on this phone. Without stores it is a plain value.
// policy: allow-public-api the timeframe of AppState.
class TimeframeChoice extends ValueNotifier<Timeframe> {
  TimeframeChoice(this._stores) : super(Timeframe.days7);
  final AppStores? _stores;

  /// The choice where the phone keeps nothing.
  Timeframe? _unkept;

  @override
  Timeframe get value {
    final stores = _stores;
    if (stores == null) return super.value;
    final phone = stores.phone;
    return shownTimeframe(
      phone == null ? _unkept : phone.timeframe,
      first: stores.history.workouts.lastOrNull?.startedAt,
      today: stores.now(),
    );
  }

  @override
  set value(Timeframe chosen) {
    final stores = _stores;
    if (stores == null) {
      super.value = chosen;
      return;
    }
    final before = value;
    _unkept = chosen;
    unawaited(stores.phone?.chooseTimeframe(chosen));
    if (value != before) notifyListeners();
  }
}
