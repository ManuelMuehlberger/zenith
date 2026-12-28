import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:logging/logging.dart';

/// The phone's side of the live card: a Live Activity on iPhone, a Live Update
/// on Android. It draws the card, keeps the taps on it in a file until the app
/// has stored them, and announces the end of a rest, also when the app is gone.
// policy: allow-public-api what the session store needs of the phone.
abstract class LiveActivity {
  /// Called when something waits in [taps], and with the name of the target
  /// when the card opened the app.
  void listen({
    required void Function() onTapped,
    required void Function(String target) onOpened,
  });

  /// Shows [card] as JSON, or removes the card. The phone drops the taps up to the
  /// number `applied` of the card, and puts later ones on top of it.
  Future<void> show(String? card);

  /// Keeps the picture that the card names with `cover`.
  Future<void> keepCover(String key, Uint8List png);

  /// What was tapped and not dropped yet as JSON, oldest first.
  Future<List<String>> taps();

  /// Asks whether notifications are allowed, once per run of the app. iPhone
  /// needs that only for the end of a rest, Android for the card as well.
  Future<void> askPermission({required bool resting});

  /// The rest ended while the app is in front. On Android the card has already
  /// vibrated.
  Future<void> vibrate();

  /// The sound for the end of a rest while the app is in front. Android plays
  /// it with the card, also then.
  Future<void> playRestEnd();
}

// policy: allow-public-api the one implementation, on a method channel.
class LiveActivityService implements LiveActivity {
  LiveActivityService({this.channel = const MethodChannel(channelName)});

  static const channelName = 'zenith/live';
  static final LiveActivityService instance = LiveActivityService();

  final MethodChannel channel;
  final _logger = Logger('LiveActivityService');
  bool _asked = false;

  @override
  void listen({
    required void Function() onTapped,
    required void Function(String target) onOpened,
  }) {
    channel.setMethodCallHandler((call) async {
      switch (call.method) {
        case 'tapped':
          onTapped();
        case 'opened':
          onOpened(call.arguments as String);
      }
    });
    unawaited(_openedWith(onOpened));
  }

  /// The tap that started the app came before anybody listened.
  Future<void> _openedWith(void Function(String target) onOpened) async {
    try {
      final target = await _invoke<String>('openedWith');
      if (target != null) onOpened(target);
    } catch (error, stackTrace) {
      _logger.warning('Failed to read the target', error, stackTrace);
    }
  }

  @override
  Future<void> show(String? card) => _invoke('show', card);

  @override
  Future<void> keepCover(String key, Uint8List png) =>
      _invoke('keepCover', {'key': key, 'png': png});

  @override
  Future<List<String>> taps() async =>
      (await _invoke<List<Object?>>('taps'))?.cast<String>() ?? const [];

  @override
  Future<void> askPermission({required bool resting}) async {
    if (_asked || !resting && !_isAndroid) return;
    _asked = true;
    final granted = await _invoke<bool>('askPermission');
    if (granted != true) _logger.info('Notifications are not allowed');
  }

  @override
  Future<void> vibrate() async {
    if (!_isAndroid) await HapticFeedback.vibrate();
  }

  @override
  Future<void> playRestEnd() async {
    if (!_isAndroid) await _invoke('playRestEnd');
  }

  bool get _isAndroid => defaultTargetPlatform == TargetPlatform.android;

  /// Null on platforms without a live card.
  Future<T?> _invoke<T>(String method, [Object? arguments]) async {
    try {
      return await channel.invokeMethod<T>(method, arguments);
    } on MissingPluginException {
      return null;
    }
  }
}
