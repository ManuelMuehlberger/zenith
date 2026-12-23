import 'package:material_ui/material_ui.dart';

import '../domain/insights.dart';
import '../ui/navigation.dart';

/// What pages share and no store keeps. Lives as long as the app is open.
class AppState {
  /// The selected tab.
  final tab = ValueNotifier(ZTab.home);

  /// The timeframe of all Insights pages (HD3).
  final timeframe = ValueNotifier(Timeframe.days7);

  static AppState of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppStateScope>()!.state;
}

class AppStateScope extends InheritedWidget {
  const AppStateScope({required this.state, required super.child, super.key});
  final AppState state;

  @override
  bool updateShouldNotify(AppStateScope oldWidget) => state != oldWidget.state;
}
