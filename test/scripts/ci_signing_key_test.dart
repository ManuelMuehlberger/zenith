import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'script_repo.dart';

void main() {
  late ScriptRepo repo;

  setUp(() async => repo = await ScriptRepo.create());

  tearDown(() => repo.delete());

  Future<ProcessResult> script(
    List<String> arguments, {
    Map<String, String> environment = const {},
  }) => repo.run('bash', [
    'scripts/ci_signing_key.sh',
    ...arguments,
  ], environment: environment);

  String read(String path) =>
      File('${repo.directory.path}/$path').readAsStringSync();

  group('prepare', () {
    Future<ProcessResult> prepare({
      String keystore = 'a2V5c3RvcmU=',
      String password = 'not-to-be-printed',
      bool fromFork = false,
    }) => script(
      ['prepare'],
      environment: {
        'ANDROID_KEYSTORE_BASE64': keystore,
        'ANDROID_KEYSTORE_PASSWORD': password,
        'FROM_FORK': '$fromFork',
        'GITHUB_OUTPUT': '${repo.directory.path}/output',
        'RUNNER_TEMP': repo.directory.path,
      },
    );

    String keystorePath() => read('output').trim().replaceFirst('path=', '');

    test('writes a private keystore and prints no secret', () async {
      final result = await prepare();

      expect(result.exitCode, 0, reason: '${result.stderr}');
      final keystore = File(keystorePath());
      expect(keystore.readAsStringSync(), 'keystore');
      expect(keystore.statSync().modeString(), 'rw-------');
      expect('${result.stdout}${result.stderr}', isEmpty);

      await script(['remove', keystore.path]);
      expect(keystore.existsSync(), isFalse);
    });

    test('fails without a secret', () async {
      for (final result in [
        await prepare(keystore: ''),
        await prepare(password: ''),
      ]) {
        expect(result.exitCode, 1);
        expect(result.stderr, contains('are required'));
      }
    });

    test('leaves a pull request from a fork to the debug key', () async {
      final result = await prepare(keystore: '', password: '', fromFork: true);

      expect(result.exitCode, 0);
      expect(result.stdout, contains('debug key'));
      expect(keystorePath(), isEmpty);
      expect((await script(['remove', ''])).exitCode, 0);
    });

    test('keeps no file of a broken secret', () async {
      final result = await prepare(keystore: '!!!');

      expect(result.exitCode, 1);
      expect(
        repo.directory.listSync().where(
          (entry) => entry.path.contains('zenith-keystore'),
        ),
        isEmpty,
      );
    });
  });

  group('verify', () {
    Future<ProcessResult> verify(List<String> report) async {
      repo.write('android/signing-certificate.sha256', 'aaaa\n');
      repo.write(
        'bin/apksigner',
        '#!/bin/sh\ncat <<END\n${report.join('\n')}\nEND\n',
      );
      await repo.run('chmod', ['+x', 'bin/apksigner']);
      return script(
        ['verify', 'app.apk'],
        environment: {
          'PATH': '${repo.directory.path}/bin:${Platform.environment['PATH']}',
        },
      );
    }

    test('accepts the expected certificate', () async {
      final result = await verify([
        'Signer #1 certificate SHA-256 digest: aaaa',
        'Source Stamp Signer certificate SHA-256 digest: bbbb',
      ]);

      expect(result.exitCode, 0, reason: '${result.stderr}');
    });

    test('rejects any other certificate', () async {
      for (final report in [
        ['Signer #1 certificate SHA-256 digest: bbbb'],
        [
          'Signer #1 certificate SHA-256 digest: aaaa',
          'Signer #2 certificate SHA-256 digest: bbbb',
        ],
        <String>[],
      ]) {
        final result = await verify(report);

        expect(result.exitCode, 1, reason: '$report');
        expect(result.stderr, contains('not signed with the permanent key'));
      }
    });
  });
}
