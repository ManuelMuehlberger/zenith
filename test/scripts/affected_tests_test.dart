import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'script_repo.dart';

void main() {
  late ScriptRepo repo;
  late String base;

  setUp(() async {
    repo = await ScriptRepo.create();
    const files = {
      'lib/domain/a.dart': '',
      'lib/features/home/card.dart': "import '../../domain/a.dart';",
      'lib/features/home/home_page.dart':
          "import 'card.dart';\nimport '../../app/routes.dart';",
      'lib/app/routes.dart':
          "import '../features/home/home_page.dart'\n    show HomePage;",
      'test/domain/a_test.dart': "import 'package:zenith/domain/a.dart';",
      'test/features/home/card_test.dart':
          "import 'package:zenith/features/home/card.dart';",
      'test/app/routes_test.dart': "import 'package:zenith/app/routes.dart';",
      'test/helpers/icons.dart': "const file = 'docs/icons.json';",
      'test/icons_test.dart': "import 'helpers/icons.dart';",
      'test/scripts/a_test.dart': '',
    };
    files.forEach(repo.write);
    base = await repo.commit('base');
  });

  tearDown(() => repo.delete());

  Future<List<String>> affectedBy(String file) async {
    repo.write(file, '// changed');
    final head = await repo.commit('change');
    final result = await repo.run('python3', [
      'scripts/affected_tests.py',
      base,
      head,
    ]);
    expect(result.exitCode, 0, reason: '${result.stderr}');
    return (result.stdout as String).split('\n')..removeLast();
  }

  test('follows imports through other files', () async {
    expect(await affectedBy('lib/domain/a.dart'), [
      'test/domain/a_test.dart',
      'test/features/home/card_test.dart',
    ]);
  });

  test('a page does not reach the tests that only know its route', () async {
    expect(await affectedBy('lib/features/home/home_page.dart'), isEmpty);
  });

  test('a changed route list reaches its tests', () async {
    expect(await affectedBy('lib/app/routes.dart'), [
      'test/app/routes_test.dart',
    ]);
  });

  test('a changed test runs itself', () async {
    expect(await affectedBy('test/domain/a_test.dart'), [
      'test/domain/a_test.dart',
    ]);
  });

  test('a data file reaches the tests that name it', () async {
    expect(await affectedBy('docs/icons.json'), ['test/icons_test.dart']);
  });

  test('a script or hook reaches the script tests', () async {
    expect(await affectedBy('.githooks/pre-commit'), [
      'test/scripts/a_test.dart',
    ]);
  });

  test('a text reaches nothing', () async {
    expect(await affectedBy('README.md'), isEmpty);
  });

  test('new dependencies reach every test', () async {
    final all = Directory('${repo.directory.path}/test')
        .listSync(recursive: true)
        .where((file) => file.path.endsWith('_test.dart'));

    expect(await affectedBy('pubspec.yaml'), hasLength(all.length));
  });
}
