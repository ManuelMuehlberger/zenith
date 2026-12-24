import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'script_repo.dart';

void main() {
  late ScriptRepo repo;

  setUp(() async {
    repo = await ScriptRepo.create();
    repo.write(
      'scripts/ci_checks.sh',
      '#!/usr/bin/env bash\necho "ran: \$*"\n[ ! -e fail ]\n',
    );
    final base = await repo.commit('base');
    await repo.git(['update-ref', 'refs/remotes/origin/main', base]);
  });

  tearDown(() => repo.delete());

  Future<ProcessResult> localCi([List<String> steps = const []]) =>
      repo.run('bash', ['scripts/local_ci.sh', 'HEAD', ...steps]);

  final ran = contains('ran:');

  test('code that passed is not checked again', () async {
    expect((await localCi()).stdout, ran);

    final again = await localCi();

    expect(again.exitCode, 0);
    expect(again.stdout, isNot(ran));
  });

  test('a new commit with the same files counts as passed', () async {
    await localCi();
    await repo.commit('nothing new');

    expect((await localCi()).stdout, isNot(ran));
  });

  test('changed code is checked', () async {
    await localCi();
    repo.write('a.txt', 'new');
    await repo.commit('change');

    expect((await localCi()).stdout, ran);
  });

  test('a new base is checked', () async {
    repo.write('a.txt', 'new');
    await repo.commit('change');
    await localCi();
    await repo.git(['update-ref', 'refs/remotes/origin/main', 'HEAD']);

    expect((await localCi()).stdout, ran);
  });

  test('failing checks are repeated', () async {
    repo.write('fail', '');
    await repo.commit('broken');

    expect((await localCi()).exitCode, isNot(0));
    expect((await localCi()).stdout, ran);
  });

  test('unfinished files in the folder do not count as passed', () async {
    repo.write('unfinished.txt', '');
    await localCi();

    expect((await localCi()).stdout, ran);
  });

  test('named steps run and do not count as passed', () async {
    expect((await localCi(['format'])).stdout, contains('ran: format'));
    expect((await localCi()).stdout, ran);
  });
}
