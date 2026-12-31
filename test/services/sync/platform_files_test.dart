import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// What the phones need to be told before the sync can work at all. Debug
/// builds have more, so a missing line shows only in a release.
void main() {
  test('the release of Android may use the internet', () {
    const internet =
        '<uses-permission android:name="android.permission.INTERNET" />';
    final main = File('android/app/src/main/AndroidManifest.xml');
    expect(main.readAsStringSync(), contains(internet));
    final release = File('android/app/src/release/AndroidManifest.xml');
    expect(release.existsSync(), isFalse, reason: 'it can take lines away');
  });

  test('iPhone says why the local network is used', () {
    final text = File('ios/Runner/Info.plist').readAsStringSync();
    final reason = RegExp(
      r'<key>NSLocalNetworkUsageDescription</key>\s*<string>([^<]+)</string>',
    ).firstMatch(text);
    expect(reason?[1], contains('server in your own network'));
  });
}
