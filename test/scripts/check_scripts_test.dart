import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'script_repo.dart';

void main() {
  late ScriptRepo repo;
  late String base;

  setUp(() async {
    repo = await ScriptRepo.create();
    base = await repo.commit('base');
  });

  tearDown(() => repo.delete());

  Future<ProcessResult> check(String script, Map<String, String> files) async {
    files.forEach(repo.write);
    final head = await repo.commit('change');
    return repo.run(script.endsWith('.py') ? 'python3' : 'bash', [
      'scripts/$script',
      '--range',
      base,
      head,
    ]);
  }

  group('import table', () {
    Future<ProcessResult> imports(String file, String target) => check(
      'check_changed_dart_maintainability.py',
      {file: "// policy: no-test-needed fixture\nimport '$target';\n"},
    );

    const allowed = {
      'lib/domain/a.dart': [
        'package:flutter/foundation.dart',
        'muscle.dart',
        'dart:math',
      ],
      'lib/theme/a.dart': ['package:material_ui/material_ui.dart', 'b.dart'],
      'lib/ui/a.dart': [
        '../domain/muscle.dart',
        'package:zenith/theme/zenith_tokens.dart',
      ],
      'lib/features/home/a.dart': [
        '../../app/routes.dart',
        '../../ui/surfaces.dart',
        'parts/card.dart',
      ],
      'lib/app/a.dart': [
        '../features/home/home_page.dart',
        '../data/plans.dart',
      ],
      'lib/data/a.dart': ['../services/x.dart', '../models/y.dart'],
      'lib/dev/a.dart': ['../services/x.dart', '../features/home/a.dart'],
      'lib/main_sample.dart': ['dev/sample_stores.dart'],
    };

    const blocked = {
      'lib/domain/a.dart': [
        'package:material_ui/material_ui.dart',
        '../services/x.dart',
        'dart:io',
      ],
      'lib/theme/a.dart': ['../domain/muscle.dart'],
      'lib/ui/a.dart': ['../app/app_scope.dart', '../services/x.dart'],
      'lib/features/home/a.dart': [
        '../history/history_page.dart',
        'package:zenith/data/plans.dart',
      ],
      'lib/app/a.dart': ['../services/x.dart', '../dev/gallery.dart'],
      'lib/data/a.dart': ['../ui/surfaces.dart'],
      'lib/main.dart': ['package:zenith/dev/sample_stores.dart'],
    };

    for (final entry in allowed.entries) {
      for (final target in entry.value) {
        test('${entry.key} may import $target', () async {
          final result = await imports(entry.key, target);

          expect(result.exitCode, 0, reason: '${result.stdout}');
        });
      }
    }

    for (final entry in blocked.entries) {
      for (final target in entry.value) {
        test('${entry.key} may not import $target', () async {
          final result = await imports(entry.key, target);

          expect(result.exitCode, 1, reason: '${result.stdout}');
          expect(result.stdout, contains('Import is not allowed'));
        });
      }
    }
  });

  test('services may not import the UI', () async {
    final result = await check('check_changed_dart_maintainability.py', {
      'lib/services/a.dart':
          '// policy: no-test-needed fixture\n'
          "import '../ui/surfaces.dart';\n",
    });

    expect(result.exitCode, 1);
    expect(result.stdout, contains('must not import the UI'));
  });

  group('public API', () {
    Future<ProcessResult> declare(String file) =>
        check('check_changed_dart_maintainability.py', {
          file:
              '// policy: no-test-needed fixture\n'
              'class Thing {}\n'
              'enum Kind { one }\n',
        });

    for (final folder in ['domain', 'ui', 'app', 'features/home']) {
      test('lib/$folder needs no annotation', () async {
        final result = await declare('lib/$folder/a.dart');

        expect(result.exitCode, 0, reason: '${result.stdout}');
      });
    }

    for (final folder in ['data', 'dev', 'services']) {
      test('lib/$folder still needs one', () async {
        final result = await declare('lib/$folder/a.dart');

        expect(result.exitCode, 1);
        expect(result.stdout, contains('allow-public-api'));
      });
    }
  });

  group('UI policy', () {
    Future<ProcessResult> policy(String file, String line) => check(
      'check_changed_dart_policy.sh',
      {file: 'void f() {\n  $line\n}\n'},
    );

    const blockedInFeatures = [
      'showModalBottomSheet<void>(context: context);',
      'showDialog(context: context);',
      'const SnackBar(content: child);',
      'const Icon(Icons.add);',
      'const Icon(CupertinoIcons.add);',
      'ElevatedButton(onPressed: null);',
      'FilledButton.icon(onPressed: null);',
      'CupertinoButton(onPressed: null);',
      'BorderRadius.circular(8);',
      'const Duration(milliseconds: 200);',
      'style.copyWith(fontSize: 12);',
    ];

    for (final line in blockedInFeatures) {
      test('a feature may not use $line', () async {
        final result = await policy('lib/features/home/a.dart', line);

        expect(result.exitCode, 1, reason: '${result.stdout}');
      });
    }

    test('a feature may use the components', () async {
      final result = await policy(
        'lib/features/home/a.dart',
        'ZButton(icon: ZIcons.add); showZSheet(); BorderRadius.zero; '
            'const Duration(seconds: 1);',
      );

      expect(result.exitCode, 0, reason: '${result.stdout}');
    });

    test('a component may not use the framework icons', () async {
      final result = await policy('lib/ui/a.dart', 'const Icon(Icons.add);');

      expect(result.exitCode, 1);
    });

    test('only haptics.dart vibrates', () async {
      const line = 'HapticFeedback.lightImpact();';

      // Each change stays in the range: the allowed ones come first.
      expect((await policy('lib/ui/haptics.dart', line)).exitCode, 0);
      expect(
        (await policy('lib/ui/b.dart', 'Haptics.lightImpact();')).exitCode,
        0,
      );
      for (final file in ['lib/features/home/a.dart', 'lib/ui/a.dart']) {
        final result = await policy(file, line);
        expect(result.exitCode, 1, reason: file);
        expect('${result.stdout}', contains(file));
      }
    });

    test('a component may use its own icons and a radius', () async {
      final result = await policy(
        'lib/ui/a.dart',
        'const Icon(ZIcons.add); BorderRadius.circular(8);',
      );

      expect(result.exitCode, 0, reason: '${result.stdout}');
    });
  });

  group('coverage', () {
    Future<List<String>> required(List<String> files) async {
      final result = await repo.run('python3', [
        '-c',
        'import sys; sys.path.insert(0, "scripts")\n'
            'from check_changed_dart_coverage import files_requiring_coverage\n'
            'print("\\n".join(files_requiring_coverage(sys.argv[1:])))',
        ...files,
      ]);
      return (result.stdout as String).trim().split('\n');
    }

    test(
      'the new screen folders are exempt, domain and data are not',
      () async {
        final checked = await required([
          'lib/ui/a.dart',
          'lib/features/home/a.dart',
          'lib/app/a.dart',
          'lib/dev/a.dart',
          'lib/main_sample.dart',
          'lib/domain/a.dart',
          'lib/data/a.dart',
        ]);

        expect(checked, ['lib/domain/a.dart', 'lib/data/a.dart']);
      },
    );
  });

  group('diff base', () {
    late String main;

    setUp(() async {
      main = base;
      repo.write('a.txt', 'redesign');
      final redesign = await repo.commit('redesign');
      await repo.git(['update-ref', 'refs/remotes/origin/main', main]);
      await repo.git(['update-ref', 'refs/remotes/origin/redesign', redesign]);
      await repo.git([
        'symbolic-ref',
        'refs/remotes/origin/HEAD',
        'refs/remotes/origin/main',
      ]);
      repo.write('a.txt', 'work');
      await repo.commit('work');
    });

    Future<String> resolve([Map<String, String> environment = const {}]) async {
      final result = await repo.run('bash', [
        'scripts/resolve_diff_base.sh',
      ], environment: environment);
      return (result.stdout as String).trim();
    }

    test('.ci-base wins over origin/HEAD', () async {
      repo.write('.ci-base', 'origin/redesign\n');

      expect(await resolve(), await repo.git(['rev-parse', 'origin/redesign']));
    });

    test('CI_MAIN_REF wins over .ci-base', () async {
      repo.write('.ci-base', 'origin/redesign\n');

      expect(await resolve({'CI_MAIN_REF': 'origin/main'}), main);
    });

    test('without .ci-base it is origin/HEAD', () async {
      expect(await resolve(), 'refs/remotes/origin/main');
    });

    for (final (file, expected) in [
      ('origin/redesign', 'origin/redesign'),
      (null, 'origin/main'),
    ]) {
      test('local_ci compares with $expected', () async {
        if (file != null) repo.write('.ci-base', '$file\n');
        repo.write(
          'scripts/ci_checks.sh',
          '#!/usr/bin/env bash\necho "\$GITHUB_BASE_SHA"\n',
        );

        final result = await repo.run('bash', ['scripts/local_ci.sh', 'HEAD']);

        expect(
          (result.stdout as String).trim().split('\n').last,
          await repo.git(['rev-parse', expected]),
        );
      });
    }
  });
}
