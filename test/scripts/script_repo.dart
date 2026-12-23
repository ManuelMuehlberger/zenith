import 'dart:io';

/// A throwaway git repository with a copy of the check scripts.
class ScriptRepo {
  ScriptRepo._(this.directory);

  final Directory directory;

  static Future<ScriptRepo> create() async {
    final repo = ScriptRepo._(
      await Directory.systemTemp.createTemp('zenith_scripts_'),
    );
    await repo.git(['init', '--quiet', '--initial-branch=work']);
    for (final script in Directory('scripts').listSync().whereType<File>()) {
      final name = script.uri.pathSegments.last;
      repo.write('scripts/$name', script.readAsStringSync());
      await repo.run('chmod', ['+x', 'scripts/$name']);
    }
    return repo;
  }

  void write(String path, String content) {
    File('${directory.path}/$path')
      ..createSync(recursive: true)
      ..writeAsStringSync(content);
  }

  Future<ProcessResult> run(
    String executable,
    List<String> arguments, {
    Map<String, String> environment = const {},
  }) {
    // Nothing of the surrounding run, a git hook or CI, may leak in.
    final inherited = Map.of(Platform.environment)
      ..removeWhere(
        (key, _) =>
            key.startsWith('GIT_') ||
            key.startsWith('GITHUB_') ||
            key == 'CI_MAIN_REF' ||
            key.startsWith('ZENITH_'),
      );
    return Process.run(
      executable,
      arguments,
      workingDirectory: directory.path,
      environment: {...inherited, ...environment},
      includeParentEnvironment: false,
    );
  }

  Future<String> git(List<String> arguments) async {
    final result = await run('git', [
      '-c',
      'user.name=Test',
      '-c',
      'user.email=test@example.invalid',
      '-c',
      'commit.gpgsign=false',
      ...arguments,
    ]);
    if (result.exitCode != 0) {
      throw StateError('git ${arguments.join(' ')}: ${result.stderr}');
    }
    return (result.stdout as String).trim();
  }

  /// Commits everything and returns the new commit.
  Future<String> commit(String message) async {
    await git(['add', '--all']);
    await git(['commit', '--quiet', '--allow-empty', '-m', message]);
    return git(['rev-parse', 'HEAD']);
  }

  Future<void> delete() => directory.delete(recursive: true);
}
