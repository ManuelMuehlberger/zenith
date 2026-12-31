import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../app/routes.dart';
import '../../domain/auto_backup.dart';
import '../../domain/auto_backup_wording.dart';
import '../../domain/profile.dart';
import '../../domain/stores.dart';
import '../../domain/wording.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/surfaces.dart';
import 'backup_actions.dart';
import 'debug_section.dart';
import 'edit_profile_sheet.dart';
import 'health_sheet.dart';
import 'profile_controller.dart';
import 'profile_head.dart';
import 'profile_note.dart';
import 'setting_sheets.dart';
import 'settings_section.dart';

/// The version in pubspec.yaml, which a test holds it to.
const appVersion = '1.0';

/// The settings, the backup and what the app is.
class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  AppStores? _stores;
  ProfileController? _controller;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final stores = AppScope.of(context);
    if (stores == _stores) return;
    _stores = stores;
    unawaited(stores.autoBackup?.look());
    _controller?.dispose();
    final navigator = Navigator.of(context);
    _controller = ProfileController(
      stores.profile,
      onWriteFailed: () => noteOn(navigator, "Couldn't save the change"),
    );
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  void _save() => unawaited(saveBackup(_stores!.backup, Navigator.of(context)));

  void _restore() => unawaited(restoreBackup(_stores!, Navigator.of(context)));

  /// Null while there is nothing that could be lost.
  String? get _lastBackup {
    final stores = _stores!;
    final day = stores.phone?.lastBackup;
    if (day == null && stores.history.workouts.isEmpty) return null;
    return lastBackupText(day, stores.now());
  }

  Widget _row(
    String title, {
    String? subtitle,
    String? value,
    VoidCallback? onTap,
    bool divider = true,
  }) => ZRow(
    title: title,
    subtitle: subtitle,
    value: value,
    kind: ZRowKind.setting,
    arrow: onTap != null,
    divider: divider,
    onTap: onTap,
  );

  Widget _training(Profile profile) {
    final controller = _controller!;
    return SettingsSection(
      'Training',
      rows: [
        _row(
          'Weekly goal',
          value: countText(profile.weeklyGoal, 'workout'),
          onTap: () => showGoalSheet(context, controller),
        ),
        SwitchRow(
          title: 'Rest timer',
          value: profile.restTimer,
          onChanged: (on) => controller.apply((p) => p.copyWith(restTimer: on)),
        ),
        if (profile.restTimer) ...[
          _row(
            'Rest between sets',
            value: clockText(Duration(seconds: profile.restSeconds)),
            onTap: () => showRestSheet(context, controller),
          ),
          SwitchRow(
            title: 'Vibrate when rest ends',
            value: profile.vibrate,
            onChanged: (on) => controller.apply((p) => p.copyWith(vibrate: on)),
          ),
          SwitchRow(
            title: 'Sound when rest ends',
            subtitle: 'Quiet when the phone is on silent or Do Not Disturb.',
            value: profile.restSound,
            onChanged: (on) =>
                controller.apply((p) => p.copyWith(restSound: on)),
          ),
        ],
        _row(
          'Achievements',
          onTap: () => unawaited(Routes.achievements(context)),
          divider: false,
        ),
      ],
    );
  }

  Widget _app(Profile profile) => SettingsSection(
    'App',
    rows: [
      _row(
        'Weight unit',
        value: profile.unit.name,
        onTap: () => showUnitSheet(context, _controller!),
      ),
      if (_stores!.phone case final phone?) ...[
        _row(
          'Appearance',
          value: phone.appearance.label,
          onTap: () => showAppearanceSheet(context, phone),
        ),
        SwitchRow(
          title: 'Vibrate on touch',
          value: phone.vibratesOnTouch,
          onChanged: (on) => unawaited(phone.chooseVibration(on)),
        ),
      ],
      _row(
        'Gym equipment',
        onTap: () => unawaited(Routes.plates(context)),
        divider: false,
      ),
    ],
  );

  String get _privacy {
    final health = _stores!.health;
    final auto = _stores!.autoBackup;
    return [
      if (auto?.placeName == null)
        'Your data stays on this phone.'
      else
        'Your data is on your phones and '
            '${whereSaved(auto!.place, auto.placeName)}.',
      if (health?.isOn ?? false)
        'Only your body weight is shared with ${health!.name}.',
      'No ads, no tracking.',
    ].join(' ');
  }

  List<Widget> _sections(Profile profile) => [
    ProfileHead(
      name: profile.name,
      onTap: () => showEditProfileSheet(context, _controller!),
    ),
    _training(profile),
    _app(profile),
    SettingsSection(
      'Your data',
      rows: [
        if (_stores!.health case final health? when health.isAvailable)
          _row(
            health.name,
            value: health.isOn ? 'On' : 'Off',
            onTap: () => showHealthSheet(context, health),
          ),
        _row('Save a backup', subtitle: _lastBackup, onTap: _save),
        _row(
          'Restore a backup',
          onTap: _restore,
          divider: _stores!.autoBackup != null,
        ),
        if (_stores!.autoBackup case final auto?)
          _row(
            'Automatic backup',
            subtitle: autoBackupRowText(auto, _stores!.now()),
            value: auto.state == AutoBackupState.off ? 'Off' : null,
            onTap: () => unawaited(Routes.autoBackup(context)),
            divider: false,
          ),
      ],
    ),
    SettingsSection(
      'About',
      rows: [
        _row('Exercise list', onTap: () => showExerciseListSheet(context)),
        _row('Version', value: appVersion, divider: false),
      ],
    ),
    Padding(
      padding: const EdgeInsets.all(8),
      child: Text(
        _privacy,
        style: ZText.small.copyWith(color: context.z.inkSoft),
      ),
    ),
    if (_stores!.debug case final debug?) DebugSection(debug),
  ];

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([
      _controller,
      _stores!.health,
      _stores!.phone,
      _stores!.history,
      _stores!.autoBackup,
    ]),
    builder: (context, _) => ZPage(
      header: const ZHeader(title: 'Profile'),
      children: _sections(_controller!.profile),
    ),
  );
}
