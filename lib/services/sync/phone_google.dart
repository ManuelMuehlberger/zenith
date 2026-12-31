import 'package:flutter/services.dart';

import 'cloud_tokens.dart';
import 'place.dart';

/// The Google accounts of an Android phone. There the phone signs in and keeps
/// what it needs for that, and the app only gets tokens that last an hour:
/// https://developer.android.com/identity/authorization
// policy: allow-public-api replaced in the tests.
abstract interface class PhoneGoogle {
  /// Lets the person choose an account and allow [scope]. Null if they did not.
  Future<String?> ask(String scope);

  /// A token without a question, instead of the [refused] one if there is one.
  /// [PlaceProblem.refused] if it takes a question.
  Future<String> token(String scope, String account, {String? refused});
}

/// The other end is `GoogleBridge.kt`.
// policy: allow-public-api the one implementation, on a method channel.
class PhoneGoogleService implements PhoneGoogle {
  const PhoneGoogleService({this.channel = const MethodChannel(channelName)});

  static const channelName = 'zenith/google';
  final MethodChannel channel;

  @override
  Future<String?> ask(String scope) => _call('ask', {'scope': scope});

  @override
  Future<String> token(String scope, String account, {String? refused}) async =>
      await _call('token', {
        'scope': scope,
        'account': account,
        'refused': refused,
      }) ??
      (throw const PlaceError(PlaceProblem.strange));

  /// The phone sends the name of a [PlaceProblem] and nothing else.
  Future<String?> _call(String method, Map<String, String?> sent) async {
    try {
      return await channel.invokeMethod<String>(method, sent);
    } on PlatformException catch (error) {
      throw PlaceError(
        PlaceProblem.values.asNameMap()[error.code] ?? PlaceProblem.strange,
      );
    } on MissingPluginException {
      throw const PlaceError(PlaceProblem.unsupported);
    }
  }
}

/// Tokens for one [account] that the phone gives out.
// policy: allow-public-api what a worker uses on Android.
final class PhoneTokens implements AccessTokens {
  PhoneTokens(this._google, this._scope, this.account);

  final PhoneGoogle _google;
  final String _scope;
  final String account;
  String? _last;

  @override
  Future<String> token({String? refused}) async {
    if (_last case final last? when last != refused) return last;
    return _last = await _google.token(_scope, account, refused: refused);
  }
}
