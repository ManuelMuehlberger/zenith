import 'package:flutter/foundation.dart';
import 'package:logging/logging.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../domain/appearance.dart';
import '../domain/insights.dart';
import '../domain/stores.dart';

/// Kept in the preferences of the phone, so in no backup.
// policy: allow-public-api the PhoneStore of the real app.
class StoredPhoneStore extends ChangeNotifier implements PhoneStore {
  StoredPhoneStore({this.now = DateTime.now});

  static const backupKey = 'last_backup';
  static const timeframeKey = 'timeframe';
  static const appearanceKey = 'appearance';
  static final _logger = Logger('StoredPhoneStore');

  final Clock now;
  DateTime? _lastBackup;
  Timeframe? _timeframe;
  Appearance _appearance = Appearance.automatic;

  Future<void> load() async {
    _lastBackup = null;
    _timeframe = null;
    try {
      final preferences = await SharedPreferences.getInstance();
      final at = preferences.getInt(backupKey);
      if (at != null) _lastBackup = DateTime.fromMillisecondsSinceEpoch(at);
      _timeframe = Timeframe.values
          .asNameMap()[preferences.getString(timeframeKey)];
    } on Object catch (error, stackTrace) {
      // Not a reason to keep the app from opening.
      _logger.warning('Failed to read the settings', error, stackTrace);
    }
    _appearance = await readAppearance();
    notifyListeners();
  }

  /// On its own, because the first frame needs it before the stores are open.
  static Future<Appearance> readAppearance() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      final name = preferences.getString(appearanceKey);
      return Appearance.values.asNameMap()[name] ?? Appearance.automatic;
    } on Object catch (error, stackTrace) {
      _logger.warning('Failed to read the appearance', error, stackTrace);
      return Appearance.automatic;
    }
  }

  @override
  DateTime? get lastBackup => _lastBackup;

  @override
  Future<void> noteBackup() async {
    _lastBackup = now();
    notifyListeners();
    await writeBackup(_lastBackup!);
  }

  @override
  Timeframe? get timeframe => _timeframe;

  @override
  Future<void> chooseTimeframe(Timeframe frame) {
    _timeframe = frame;
    notifyListeners();
    return _keep(timeframeKey, frame.name);
  }

  @override
  Appearance get appearance => _appearance;

  @override
  Future<void> chooseAppearance(Appearance appearance) {
    _appearance = appearance;
    notifyListeners();
    return _keep(appearanceKey, appearance.name);
  }

  Future<void> _keep(String key, String value) async {
    try {
      await (await SharedPreferences.getInstance()).setString(key, value);
    } on Object catch (error, stackTrace) {
      // It still counts until the app ends.
      _logger.warning('Failed to keep the $key', error, stackTrace);
    }
  }

  /// Also for a start that could not open the stores.
  static Future<void> writeBackup(DateTime at) async {
    try {
      await (await SharedPreferences.getInstance()).setInt(
        backupKey,
        at.millisecondsSinceEpoch,
      );
    } on Object catch (error, stackTrace) {
      // The backup itself was saved.
      _logger.warning('Failed to note the backup', error, stackTrace);
    }
  }

  static Future<void> erase() async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.remove(backupKey);
    await preferences.remove(timeframeKey);
    await preferences.remove(appearanceKey);
  }
}
