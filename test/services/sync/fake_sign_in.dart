import 'package:zenith/services/sync/phone_google.dart';
import 'package:zenith/services/sync/place.dart';
import 'package:zenith/services/sync/sign_in_page.dart';

import 'cloud_server.dart';

/// A person in front of the page of a cloud.
class FakePage implements SignInPage {
  FakePage(this.server);
  final CloudServer server;

  /// What the page was asked for.
  Uri? asked;
  String? scheme;

  /// Whether the page is closed.
  bool isClosed = false;

  /// What it answers instead of a code.
  Map<String, String>? answer;

  @override
  Future<Uri?> open(Uri page, {required String scheme}) async {
    asked = page;
    this.scheme = scheme;
    if (isClosed) return null;
    server.signIn();
    final sent = page.queryParameters;
    return Uri.parse(sent['redirect_uri']!).replace(
      queryParameters: answer ?? {'code': server.code, 'state': sent['state']!},
    );
  }
}

/// An Android phone with one Google account.
class FakeGoogle implements PhoneGoogle {
  FakeGoogle(this.server);
  final CloudServer server;
  bool isClosed = false;
  final calls = <String>[];

  @override
  Future<String?> ask(String scope) async {
    calls.add('ask $scope');
    if (isClosed) return null;
    server.signIn();
    return server.give();
  }

  @override
  Future<String> token(String scope, String account, {String? refused}) async {
    calls.add('token $account ${refused == null ? 'first' : 'other'}');
    if (server.refresh == null) throw const PlaceError(PlaceProblem.refused);
    if (server.access case final access? when access != refused) return access;
    return server.give();
  }
}
