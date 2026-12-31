import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/services/sync/cloud_app.dart';

void main() {
  test('a build without an id knows no cloud', () {
    // The tests are built without one, like the app for everybody else.
    expect(const CloudApps().google.isKnown, isFalse);
    expect(const CloudApps().microsoft.isKnown, isFalse);
  });

  test('asks for no more than the own files', () {
    expect(CloudApp.google.scopes, [
      'https://www.googleapis.com/auth/drive.file',
    ]);
    expect(CloudApp.microsoft.scopes, [
      'Files.ReadWrite.AppFolder',
      'offline_access',
    ]);
  });

  test('makes addresses that hold any text', () {
    expect(
      '${CloudApp.google.at('drive/v3/files', {'q': "a = 'b' & c"})}',
      'https://www.googleapis.com/drive/v3/files?q=a+%3D+%27b%27+%26+c',
    );
  });
}
