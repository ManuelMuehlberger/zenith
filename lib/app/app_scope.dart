import 'package:material_ui/material_ui.dart';

import '../domain/stores.dart';

class AppScope extends InheritedWidget {
  const AppScope({required this.stores, required super.child, super.key});
  final AppStores stores;

  static AppStores of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppScope>()!.stores;

  @override
  bool updateShouldNotify(AppScope oldWidget) => stores != oldWidget.stores;
}
