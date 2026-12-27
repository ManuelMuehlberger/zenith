import 'package:material_ui/material_ui.dart';

import '../domain/appearance.dart';
import '../domain/stores.dart';
import '../features/first_start/first_start_page.dart';
import '../theme/zenith_theme.dart';
import '../ui/cover.dart';
import '../ui/haptics.dart';
import 'app_scope.dart';
import 'app_shell.dart';
import 'app_state.dart';
import 'themed_app.dart';

/// The new app on the given stores.
class ZenithApp extends StatefulWidget {
  const ZenithApp({
    required this.stores,
    this.home,
    this.navigatorKey,
    super.key,
  });
  final AppStores stores;

  /// The first page. Without it the tabs, or the first start while there is no
  /// profile.
  final Widget? home;
  final GlobalKey<NavigatorState>? navigatorKey;

  @override
  State<ZenithApp> createState() => _ZenithAppState();
}

class _ZenithAppState extends State<ZenithApp> {
  late final _state = AppState(widget.stores);

  @override
  void initState() {
    super.initState();
    registerFontLicense();
  }

  Widget get _start => ListenableBuilder(
    listenable: widget.stores.profile,
    builder: (context, _) => widget.stores.profile.profile == null
        ? const FirstStartPage()
        : const AppShell(),
  );

  @override
  Widget build(BuildContext context) => AppScope(
    stores: widget.stores,
    child: CoverFolder(
      folderOf: () => widget.stores.plans.coverFolder,
      child: AppStateScope(
        state: _state,
        child: ListenableBuilder(
          listenable: Listenable.merge([widget.stores.phone]),
          builder: (context, _) {
            final phone = widget.stores.phone;
            Haptics.on = phone?.vibratesOnTouch ?? true;
            return ThemedApp(
              appearance: phone?.appearance ?? Appearance.automatic,
              navigatorKey: widget.navigatorKey,
              home: widget.home ?? _start,
            );
          },
        ),
      ),
    ),
  );
}
