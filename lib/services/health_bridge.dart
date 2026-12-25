import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// A body weight in the health app. [id] is the one it has there, [ownId] the
/// one of the entry in Zenith that it was written from, if it was.
// policy: allow-public-api what the bridge and the sync exchange.
typedef HealthWeight = ({String id, double kg, DateTime time, String? ownId});

/// What is new since a token, and the token for the next time. [gone] are the
/// ids of deleted weights. With [isAll] the weights are all that can be read, and
/// what was deleted is only missing.
// policy: allow-public-api what the bridge and the sync exchange.
typedef HealthChanges = ({
  List<HealthWeight> weights,
  List<String> gone,
  String token,
  bool isAll,
});

/// [read] is null where the phone does not tell, as an iPhone.
// policy: allow-public-api what the bridge and the sync exchange.
typedef HealthAccess = ({bool? read, bool write});

/// The body weights in the health app of the phone: Apple Health on iPhone,
/// Health Connect on Android.
// policy: allow-public-api what the health sync needs of the phone.
abstract class HealthBridge {
  /// What people call the app.
  String get name;
  Future<bool> isAvailable();

  /// Lets the system ask for what it has not asked for yet.
  Future<HealthAccess> ask();
  Future<HealthAccess> access();

  /// Everything that can be read without a [token], or with one that is too
  /// old.
  Future<HealthChanges> changes(String? token);

  /// Writes the weights by their [HealthWeight.ownId]. One that is there
  /// already is replaced, if its time is newer.
  Future<void> write(List<HealthWeight> weights);

  /// Opens the health app, which has the permissions. False where that is not
  /// possible.
  Future<bool> openSettings();
}

// policy: allow-public-api the one implementation, on a method channel.
class HealthBridgeService implements HealthBridge {
  const HealthBridgeService({this.channel = const MethodChannel(channelName)});

  static const channelName = 'zenith/health';
  final MethodChannel channel;

  @override
  String get name => defaultTargetPlatform == TargetPlatform.android
      ? 'Health Connect'
      : 'Apple Health';

  @override
  Future<bool> isAvailable() async {
    try {
      return await channel.invokeMethod<bool>('isAvailable') ?? false;
    } on Exception {
      // Also where the app runs without this bridge. It must start anyway.
      return false;
    }
  }

  @override
  Future<HealthAccess> ask() => _access('ask');

  @override
  Future<HealthAccess> access() => _access('access');

  Future<HealthAccess> _access(String method) async {
    final answer = await _map(method);
    return (read: answer['read'] as bool?, write: answer['write']! as bool);
  }

  @override
  Future<HealthChanges> changes(String? token) async {
    final answer = await _map('changes', token);
    return (
      weights: [
        for (final weight in (answer['weights']! as List).cast<Map>())
          (
            id: weight['id'] as String,
            kg: (weight['kg'] as num).toDouble(),
            time: DateTime.fromMillisecondsSinceEpoch(weight['time'] as int),
            ownId: weight['ownId'] as String?,
          ),
      ],
      gone: (answer['gone']! as List).cast<String>(),
      token: answer['token']! as String,
      isAll: answer['isAll']! as bool,
    );
  }

  @override
  Future<void> write(List<HealthWeight> weights) =>
      channel.invokeMethod<void>('write', [
        for (final weight in weights)
          {
            'ownId': weight.ownId,
            'kg': weight.kg,
            'time': weight.time.millisecondsSinceEpoch,
          },
      ]);

  @override
  Future<bool> openSettings() async =>
      await channel.invokeMethod<bool>('openSettings') ?? false;

  Future<Map<String, Object?>> _map(String method, [Object? argument]) async =>
      (await channel.invokeMapMethod<String, Object?>(method, argument))!;
}
