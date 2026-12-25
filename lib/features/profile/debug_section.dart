import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../app/app_state.dart';
import '../../domain/stores.dart';
import '../../ui/controls.dart';
import '../../ui/icons.dart';
import '../../ui/navigation.dart';
import '../../ui/surfaces.dart';
import 'profile_note.dart';
import 'settings_section.dart';

const _generate = 'Generate history';
const _clear = 'Clear all data';

/// The command that runs, kept with the store, so that leaving the page and
/// coming back cannot start a second one.
final _running = Expando<ValueNotifier<String?>>();

/// Test data, for now in every build.
class DebugSection extends StatelessWidget {
  const DebugSection(this.debug, {super.key});
  final DebugStore debug;

  ValueNotifier<String?> get _busy => _running[debug] ??= ValueNotifier(null);

  Future<void> _run(
    NavigatorState navigator,
    String command,
    Future<void> Function() action, {
    required String done,
    required String failed,
    VoidCallback? then,
  }) async {
    if (_busy.value != null) return;
    _busy.value = command;
    var worked = false;
    try {
      await action();
      worked = true;
    } catch (_) {
      // The note says so.
    } finally {
      _busy.value = null;
    }
    if (worked) then?.call();
    noteOn(
      navigator,
      worked ? done : failed,
      icon: worked ? ZIcon.check : null,
    );
  }

  void _askGenerate(BuildContext context) {
    final navigator = Navigator.of(context);
    void generate() => unawaited(
      _run(
        navigator,
        _generate,
        debug.generateHistory,
        done: 'Test data added',
        failed: "Couldn't add the test data",
      ),
    );
    if (AppScope.of(context).history.workouts.isEmpty) return generate();
    _ask(
      context,
      title: 'Add test data?',
      text: 'It is added to your own workouts.',
      action: 'Add',
      onAction: generate,
    );
  }

  void _askClear(BuildContext context) {
    final navigator = Navigator.of(context);
    if (AppScope.of(context).session.current != null) {
      noteOn(navigator, 'Finish your workout first');
      return;
    }
    final tab = AppState.of(context).tab;
    _ask(
      context,
      title: 'Clear all data?',
      text: 'Everything in the app is deleted. This cannot be undone.',
      action: _clear,
      isDanger: true,
      onAction: () => unawaited(
        _run(
          navigator,
          _clear,
          debug.clearAll,
          done: 'All data cleared',
          failed: "Couldn't clear the data",
          // Without a profile the first page is the first start.
          then: () {
            tab.value = ZTab.home;
            navigator.popUntil((route) => route.isFirst);
          },
        ),
      ),
    );
  }

  void _ask(
    BuildContext context, {
    required String title,
    required String text,
    required String action,
    required VoidCallback onAction,
    bool isDanger = false,
  }) => unawaited(
    showZSheet<void>(
      context,
      title: title,
      builder: (_) => Padding(
        padding: const EdgeInsets.only(bottom: 20),
        child: Text(text),
      ),
      bottom: (sheet) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 4,
        children: [
          ZButton(
            action,
            kind: isDanger ? ZButtonKind.second : ZButtonKind.main,
            danger: isDanger,
            onPressed: () {
              Navigator.of(sheet).pop();
              onAction();
            },
          ),
          ZButton(
            'Cancel',
            kind: ZButtonKind.quiet,
            onPressed: () => Navigator.of(sheet).pop(),
          ),
        ],
      ),
    ),
  );

  Widget _row(
    String title,
    String? running,
    VoidCallback onTap, {
    bool divider = true,
  }) => ZRow(
    title: title,
    value: running == title ? 'Working' : null,
    trailing: running == title
        ? const SizedBox.square(
            dimension: 18,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
        : null,
    arrow: running != title,
    divider: divider,
    kind: ZRowKind.setting,
    onTap: running == null ? onTap : null,
  );

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: _busy,
    builder: (context, running, _) => SettingsSection(
      'Debug',
      rows: [
        _row(_generate, running, () => _askGenerate(context)),
        _row(_clear, running, () => _askClear(context), divider: false),
      ],
    ),
  );
}
