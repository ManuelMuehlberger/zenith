import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'script_repo.dart';

void main() {
  late ScriptRepo repo;

  setUp(() async => repo = await ScriptRepo.create());
  tearDown(() => repo.delete());

  Directory lock() =>
      Directory('${repo.directory.path}/.git/zenith-heavy.lock');

  Future<ProcessResult> shell(String script) => repo.run(
    'bash',
    ['-c', 'set -euo pipefail\n. scripts/heavy_lock.sh\n$script'],
    environment: {'ZENITH_LOCK_POLL_SECONDS': '0.1'},
  );

  test('holds the lock under its process id and releases it on exit', () async {
    final result = await shell(
      'acquire_heavy_lock\nls .git/zenith-heavy.lock\necho "\$\$"',
    );

    final lines = (result.stdout as String).trim().split('\n');
    expect(result.exitCode, 0, reason: '${result.stderr}');
    expect(lines.first, lines.last);
    expect(lock().existsSync(), isFalse);
  });

  test('releases the lock when a step fails', () async {
    final result = await shell('acquire_heavy_lock\nfalse');

    expect(result.exitCode, isNot(0));
    expect(lock().existsSync(), isFalse);
  });

  test('does not wait for itself or for its parent', () async {
    final result = await shell(
      'acquire_heavy_lock\nacquire_heavy_lock\n'
      "bash -c '. scripts/heavy_lock.sh; acquire_heavy_lock; echo child'\n"
      'test -d .git/zenith-heavy.lock',
    );

    expect(result.exitCode, 0, reason: '${result.stderr}');
    expect(result.stdout, contains('child'));
  });

  test('takes over a lock whose process is gone', () async {
    final dead = await Process.start('true', const []);
    await dead.exitCode;
    repo.write('.git/zenith-heavy.lock/${dead.pid}', '');

    final result = await shell('acquire_heavy_lock');

    expect(result.stdout, contains('Took over the lock'));
    expect(lock().existsSync(), isFalse);
  });

  test('takes over a lock that never got an owner', () async {
    lock().createSync();

    final result = await shell('acquire_heavy_lock\necho done');

    expect(result.stdout, contains('done'));
  });

  test('waits while the owner is alive', () async {
    final result = await shell(
      'sleep 1 & owner=\$!\n'
      'mkdir .git/zenith-heavy.lock\n'
      ': > .git/zenith-heavy.lock/\$owner\n'
      'acquire_heavy_lock',
    );

    expect(result.exitCode, 0, reason: '${result.stderr}');
    expect(result.stdout, contains('Waiting for process'));
  });
}
