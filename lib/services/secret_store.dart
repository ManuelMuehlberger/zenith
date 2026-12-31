import 'package:flutter/services.dart';

/// The phone could not read or keep a secret. It can work later, such as after
/// the phone was unlocked for the first time.
// policy: allow-public-api what fails without a phone behind it.
final class SecretsUnavailable implements Exception {
  const SecretsUnavailable();
}

/// Short secret texts, kept by the phone in a way that no other app and no
/// backup can read. A deleted app leaves none.
// policy: allow-public-api replaced in the tests.
abstract interface class SecretStore {
  /// Null if there is none, also if the phone lost the key to it.
  Future<String?> read(String name);

  /// Null removes it.
  Future<void> write(String name, String? value);

  /// Removes all, and makes the phone begin anew. That helps where it can no
  /// longer open what it kept.
  Future<void> clear();
}

/// The keychain on iPhone, and on Android a file that is locked with a key of
/// the keystore.
// policy: allow-public-api the one implementation, on a method channel.
class SecretStoreService implements SecretStore {
  const SecretStoreService({this.channel = const MethodChannel(channelName)});

  static const channelName = 'zenith/secrets';
  final MethodChannel channel;

  @override
  Future<String?> read(String name) => _call('read', {'name': name});

  @override
  Future<void> write(String name, String? value) =>
      _call('write', {'name': name, 'value': value});

  @override
  Future<void> clear() => _call('clear');

  /// No error may hold what was sent, as errors get into the log.
  Future<String?> _call(
    String method, [
    Map<String, String?>? arguments,
  ]) async {
    try {
      return await channel.invokeMethod<String>(method, arguments);
    } on PlatformException {
      throw const SecretsUnavailable();
    } on MissingPluginException {
      throw const SecretsUnavailable();
    }
  }
}
