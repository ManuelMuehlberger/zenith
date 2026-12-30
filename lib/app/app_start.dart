import 'dart:async';

import 'package:logging/logging.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/appearance.dart';
import '../domain/stores.dart';
import '../features/first_start/first_start_save.dart';
import '../features/plan/unsaved_changes.dart';
import '../features/profile/backup_actions.dart';
import '../ui/icons.dart';
import '../ui/surfaces.dart';
import 'themed_app.dart';
import 'zenith_app.dart';

/// The stores of one start, and how to let go of them.
typedef OpenedApp = ({AppStores stores, VoidCallback dispose});

/// Reads everything and throws if it cannot. [onReadFailed] is for a later read
/// that leaves the stores unusable.
typedef OpenApp = Future<OpenedApp> Function(VoidCallback onReadFailed);

/// Opens the stored data and then shows the app. A failed read is never shown
/// as an empty app or a first start.
class AppStart extends StatefulWidget {
  const AppStart({
    required this.open,
    required this.readAppearance,
    required this.saveBackup,
    required this.restoreBackup,
    super.key,
  });
  final OpenApp open;

  /// Read before the stores, so that the first frame has the right colours.
  final Future<Appearance> Function() readAppearance;

  /// Saves the stored file when it cannot be read.
  final Future<BackupResult> Function() saveBackup;

  /// Replaces that file with a picked backup.
  final Future<BackupResult> Function() restoreBackup;

  @override
  State<AppStart> createState() => _AppStartState();
}

class _AppStartState extends State<AppStart> {
  final _logger = Logger('AppStart');
  final _navigator = GlobalKey<NavigatorState>();
  OpenedApp? _app;
  var _opening = false;
  var _failed = false;

  /// The stored file is being saved or replaced.
  var _busy = false;

  /// A tap on the live card of an iPhone starts the app without a window. The
  /// stores take the tap over, but pages cannot be laid out without a size.
  var _hasWindow = false;

  /// While there are no stores that know it.
  var _appearance = Appearance.automatic;

  @override
  void initState() {
    super.initState();
    unawaited(_readAppearance());
    unawaited(_open());
  }

  /// The start screen of the phone stays until the appearance is known.
  Future<void> _readAppearance() async {
    final binding = WidgetsBinding.instance..deferFirstFrame();
    try {
      final appearance = await widget.readAppearance();
      if (mounted) setState(() => _appearance = appearance);
    } catch (error, stackTrace) {
      _logger.warning('Failed to read the appearance', error, stackTrace);
    } finally {
      binding.allowFirstFrame();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_hasWindow || MediaQuery.sizeOf(context).isEmpty) return;
    _hasWindow = true;
    if (_app != null) _takeOverSoon();
  }

  Future<void> _open() async {
    // Opening would change the file that is being copied or replaced.
    if (_opening || _busy) return;
    _opening = true;
    if (_failed) setState(() => _failed = false);
    try {
      final app = await widget.open(_readFailed);
      if (!mounted) return app.dispose();
      setState(() => _app = app);
      if (_hasWindow) _takeOverSoon();
    } catch (error, stackTrace) {
      _logger.severe('Failed to start', error, stackTrace);
      if (mounted) setState(() => _failed = true);
    } finally {
      _opening = false;
    }
  }

  /// Changes of a workout that the version before did not save.
  void _takeOverSoon() => WidgetsBinding.instance.addPostFrameCallback((_) {
    final overlay = _navigator.currentState?.overlay;
    final app = _app;
    if (overlay == null || app == null) return;
    unawaited(takeOverUnsaved(app.stores.plans, overlay));
  });

  Future<void> _save(BuildContext context) async {
    if (_opening || _busy) return;
    _busy = true;
    var result = BackupResult.failed;
    try {
      result = await widget.saveBackup();
    } catch (error, stackTrace) {
      _logger.severe('Failed to save a backup', error, stackTrace);
    } finally {
      _busy = false;
    }
    if (!context.mounted) return;
    switch (result) {
      case BackupResult.done:
        showZNote(context, 'Backup file saved', icon: ZIcon.check);
      case BackupResult.cancelled:
        break;
      case BackupResult.failed ||
          BackupResult.notABackup ||
          BackupResult.tooNew ||
          BackupResult.running:
        showZNote(context, "Couldn't save the backup");
    }
  }

  Future<void> _restore(BuildContext context) async {
    if (_opening || _busy) return;
    _busy = true;
    var result = BackupResult.failed;
    try {
      result = await widget.restoreBackup();
    } catch (error, stackTrace) {
      _logger.severe('Failed to restore a backup', error, stackTrace);
    } finally {
      _busy = false;
    }
    if (result == BackupResult.done) return _open();
    // With a profile the note is only there when something went wrong.
    final note = restoreNote(result, hasProfile: true);
    if (note != null && context.mounted) showZNote(context, note);
  }

  void _readFailed() {
    final app = _app;
    if (app == null || !mounted) return;
    setState(() {
      _appearance = app.stores.phone?.appearance ?? _appearance;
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
    if (_app case final app? when _hasWindow) {
      return ZenithApp(
        key: ObjectKey(app.stores),
        stores: app.stores,
        navigatorKey: _navigator,
      );
    }
    // Until then only the page colour of the start screen, so nothing flashes.
    return ThemedApp(
      appearance: _appearance,
      home: Scaffold(body: _failed && _hasWindow ? _problem() : null),
    );
  }

  Widget _problem() => SafeArea(
    child: Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Builder(
          // The note needs a context below the app.
          builder: (context) => ZProblemCard(
            text: "Couldn't load your workouts",
            onRetry: () => unawaited(_open()),
            others: [
              (
                label: 'Save a backup',
                onPressed: () => unawaited(_save(context)),
              ),
              (
                label: 'Restore a backup',
                onPressed: () => showRestoreSheet(
                  context,
                  onChoose: () => unawaited(_restore(context)),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
