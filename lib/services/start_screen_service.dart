import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:logging/logging.dart';

import '../domain/appearance.dart';

/// Tells the phone which look the app has, for the screen it draws while the
/// app starts. Only Android can: an iPhone always follows its own setting.
// policy: allow-public-api the other end of StartScreen.kt.
class StartScreenService {
  const StartScreenService();

  static const channelName = 'zenith/start_screen';
  static const _channel = MethodChannel(channelName);
  static final _logger = Logger('StartScreenService');

  /// The phone keeps [appearance] until the next call, also over updates.
  Future<void> show(Appearance appearance) async {
    if (defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await _channel.invokeMethod<void>('show', appearance.name);
    } on Object catch (error, stackTrace) {
      // The start keeps the look it had.
      _logger.warning('Failed to set the start screen', error, stackTrace);
    }
  }
}
