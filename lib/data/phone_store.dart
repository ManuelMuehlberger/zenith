import 'package:flutter/foundation.dart';
import 'package:logging/logging.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../domain/insights.dart';
import '../domain/stores.dart';

/// Kept in the preferences of the phone, so in no backup.
// policy: allow-public-api the PhoneStore of the real app.
class StoredPhoneStore extends ChangeNotifier implements PhoneStore {
  StoredPhoneStore({this.now = DateTime.now});

  static const backupKey = 'last_backup';
  static const timeframeKey = 'timeframe';
  static final _logger = Logger('StoredPhoneStore');

  final Clock now;
  DateTime? _lastBackup;
  Timeframe? _timeframe;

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
    notifyListeners();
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
  Future<void> chooseTimeframe(Timeframe frame) async {
    _timeframe = frame;
    notifyListeners();
    try {
      await (await SharedPreferences.getInstance()).setString(
        timeframeKey,
        frame.name,
      );
    } on Object catch (error, stackTrace) {
      // It still counts until the app ends.
      _logger.warning('Failed to keep the timeframe', error, stackTrace);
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
  }
}
