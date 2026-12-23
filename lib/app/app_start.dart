import 'dart:async';

import 'package:flutter/services.dart';
import 'package:logging/logging.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/stores.dart';
import '../theme/zenith_theme.dart';
import '../ui/surfaces.dart';
import 'zenith_app.dart';

/// The stores of one start, and how to let go of them.
typedef OpenedApp = ({AppStores stores, VoidCallback dispose});

/// Reads everything and throws if it cannot. [onReadFailed] is for a later read
/// that leaves the stores unusable.
typedef OpenApp = Future<OpenedApp> Function(VoidCallback onReadFailed);

/// Opens the stored data and then shows the app. A failed read is never shown
/// as an empty app or a first start.
class AppStart extends StatefulWidget {
  const AppStart({required this.open, super.key});
  final OpenApp open;

  @override
  State<AppStart> createState() => _AppStartState();
}

class _AppStartState extends State<AppStart> {
  final _logger = Logger('AppStart');
  OpenedApp? _app;
  var _opening = false;
  var _failed = false;

  @override
  void initState() {
    super.initState();
    unawaited(_open());
  }

  Future<void> _open() async {
    if (_opening) return;
    _opening = true;
    if (_failed) setState(() => _failed = false);
    try {
      final app = await widget.open(_readFailed);
      if (!mounted) return app.dispose();
      setState(() => _app = app);
    } catch (error, stackTrace) {
      _logger.severe('Failed to start', error, stackTrace);
      if (mounted) setState(() => _failed = true);
    } finally {
      _opening = false;
    }
  }

  void _readFailed() {
    final app = _app;
    if (app == null || !mounted) return;
    setState(() {
      _app = null;
      _failed = true;
    });
    // The pages still listen until they are gone.
    WidgetsBinding.instance.addPostFrameCallback((_) => app.dispose());
  }

  @override
  void dispose() {
    _app?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_app case final app?) {
      return ZenithApp(key: ObjectKey(app.stores), stores: app.stores);
    }
    // Until then only the page colour of the start screen, so nothing flashes.
    return MaterialApp(
      title: 'Zenith',
      theme: zenithTheme(),
      debugShowCheckedModeBanner: false,
      home: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.dark,
        child: Scaffold(body: _failed ? _problem() : null),
      ),
    );
  }

  Widget _problem() => SafeArea(
    child: Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: ZProblemCard(
          text: "Couldn't load your workouts",
          onRetry: () => unawaited(_open()),
        ),
      ),
    ),
  );
}
