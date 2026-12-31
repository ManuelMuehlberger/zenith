import 'package:flutter/services.dart';

import 'place.dart';

/// Shows the page of a cloud where a person signs in, in the browser of the
/// phone. The app never sees the password.
// policy: allow-public-api replaced in the tests.
abstract interface class SignInPage {
  /// Shows [page] until it leads to an address that begins with [scheme], and
  /// returns that. Null if the person closed it.
  Future<Uri?> open(Uri page, {required String scheme});
}

/// The other ends are `ios/Runner/SignInBridge.swift` and `SignInBridge.kt`.
// policy: allow-public-api the one implementation, on a method channel.
class SignInPageService implements SignInPage {
  const SignInPageService({this.channel = const MethodChannel(channelName)});

  static const channelName = 'zenith/signIn';
  final MethodChannel channel;

  /// The answer holds a code, so no error may hold it.
  @override
  Future<Uri?> open(Uri page, {required String scheme}) async {
    final String? answer;
    try {
      answer = await channel.invokeMethod<String>('open', {
        'page': '$page',
        'scheme': scheme,
      });
    } on PlatformException catch (error) {
      throw PlaceError(
        PlaceProblem.values.asNameMap()[error.code] ?? PlaceProblem.strange,
      );
    } on MissingPluginException {
      throw const PlaceError(PlaceProblem.unsupported);
    }
    if (answer == null) return null;
    return Uri.tryParse(answer) ??
        (throw const PlaceError(PlaceProblem.strange));
  }
}
