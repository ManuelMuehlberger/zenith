import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../domain/stores.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/controls.dart';
import '../../ui/surfaces.dart';
import 'profile_note.dart';
import 'settings_section.dart';

/// Switches the sync of the body weight on or off and says how it is going.
void showHealthSheet(BuildContext context, HealthStore health) {
  final older = ValueNotifier(false);
  unawaited(
    showZSheet<void>(
      context,
      title: health.name,
      builder: (_) => HealthSheet(health, older: older),
      bottom: (_) => HealthButtons(health, older: older),
    ).whenComplete(older.dispose),
  );
}

/// What the sync does, or what is wrong with it.
String healthText(HealthStore health) {
  final name = health.name;
  return switch (health.issue) {
    HealthIssue.refused =>
      'Zenith may neither read nor write your weight in $name.',
    HealthIssue.readRefused =>
      'Your weights go to $name. Zenith may not read the ones there.',
    HealthIssue.writeRefused =>
      'Weights from $name come here. Zenith may not write yours there.',
    HealthIssue.failed => "$name can't be reached. Zenith tries again later.",
    null when !health.isOn =>
      'Your body weight goes both ways: what a scale puts into $name shows up '
          'here, and what you enter here shows up there. Nothing else is read.',
    null when !health.hasRead =>
      'Your weights go to $name. None have come from there yet.',
    null =>
      'Your body weight goes both ways. On a day with a weight from both, '
          'the one entered here counts.',
  };
}

/// Where the permission is, null where nothing is wrong with it.
String? _whereToAllow(HealthStore health) {
  final isApple = health.name == 'Apple Health';
  final where = isApple
      ? 'You can allow it in the Health app: your picture, Apps, Zenith.'
      : 'You can allow it there, in the list of apps.';
  return switch (health.issue) {
    HealthIssue.failed => null,
    // Apple keeps a refusal to read to itself, so no weight at all is a reason
    // to look.
    null => isApple && health.isOn && !health.hasRead ? where : null,
    _ => where,
  };
}

class HealthSheet extends StatelessWidget {
  const HealthSheet(this.health, {required this.older, super.key});
  final HealthStore health;

  /// Whether the weights from before go to the health app too.
  final ValueNotifier<bool> older;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([health, older]),
    builder: (context, _) => Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          Text(healthText(health)),
          if (_whereToAllow(health) case final where?)
            Text(where, style: ZText.small.copyWith(color: context.z.inkSoft)),
          if (!health.isOn && health.ownWeights > 0)
            SwitchRow(
              title: health.ownWeights == 1
                  ? 'Also add your weight from before'
                  : 'Also add your ${health.ownWeights} weights from before',
              value: older.value,
              onChanged: (on) => older.value = on,
            ),
        ],
      ),
    ),
  );
}

class HealthButtons extends StatefulWidget {
  const HealthButtons(this.health, {required this.older, super.key});
  final HealthStore health;
  final ValueNotifier<bool> older;

  @override
  State<HealthButtons> createState() => _HealthButtonsState();
}

class _HealthButtonsState extends State<HealthButtons> {
  /// While the system asks, a second tap must not ask again.
  var _busy = false;

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _turnOn() => _run(() async {
    final navigator = Navigator.of(context);
    final health = widget.health;
    if (!await health.turnOn(withOlder: widget.older.value)) return;
    // The page tells the rest: the row says "On".
    if (mounted) navigator.pop();
    noteOn(navigator, '${health.name} is on');
  });

  Future<void> _settings() => _run(() async {
    await widget.health.openSettings();
  });

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.health,
    builder: (context, _) {
      final health = widget.health;
      final refused = switch (health.issue) {
        null || HealthIssue.failed => false,
        _ => true,
      };
      // Only Android leads there from another app.
      final leads = refused && health.name != 'Apple Health';
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 4,
        children: [
          if (leads)
            ZButton('Open ${health.name}', onPressed: _busy ? null : _settings)
          else if (health.isOn)
            ZButton('Done', onPressed: () => Navigator.of(context).pop())
          else
            ZButton('Turn on', onPressed: _busy ? null : _turnOn),
          if (health.isOn)
            ZButton(
              'Turn off',
              kind: ZButtonKind.quiet,
              onPressed: _busy ? null : () => _run(health.turnOff),
            )
          else if (leads)
            ZButton(
              'Turn on',
              kind: ZButtonKind.quiet,
              onPressed: _busy ? null : _turnOn,
            ),
        ],
      );
    },
  );
}
