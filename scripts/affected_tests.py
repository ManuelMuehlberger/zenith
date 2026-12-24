#!/usr/bin/env python3
"""Prints the test files a change can affect, one per line.

A test is affected when it imports a changed file, directly or through other
files. A changed file that is not Dart counts for the Dart files that name it.
The imports are read from the working tree.

This is a quick selection for commits. A test that only opens a changed page
through its route is left out, and pre-push and CI run all tests.
"""

from __future__ import annotations

import re
import subprocess
import sys
from collections import defaultdict
from pathlib import Path, PurePosixPath
from posixpath import normpath


REPO_ROOT = Path(__file__).resolve().parents[1]
# These reach every test without being imported.
AFFECTS_ALL = ('pubspec.yaml', 'pubspec.lock', 'test/flutter_test_config.dart')
# These know every page, and most tests know them. Following them would connect
# each page with all tests.
HUBS = ('lib/app/routes.dart', 'lib/app/zenith_app.dart')
SCRIPT_FOLDERS = ('scripts/', '.githooks/')
SCRIPT_TESTS = 'test/scripts/'

DIRECTIVE = re.compile(r'^(?:import|export|part)\b[^;]*;', re.MULTILINE)
TARGET = re.compile(r'''['"]([^'"]+\.dart)['"]''')


def changed_files(from_ref: str, to_ref: str) -> list[str]:
    output = subprocess.run(
        ['git', 'diff', '--name-only', '--no-renames', '-z', from_ref, to_ref],
        cwd=REPO_ROOT,
        check=True,
        text=True,
        capture_output=True,
    ).stdout
    return [path for path in output.split('\0') if path]


def read_sources() -> dict[str, str]:
    return {
        str(path.relative_to(REPO_ROOT)): path.read_text()
        for folder in ('lib', 'test')
        for path in (REPO_ROOT / folder).rglob('*.dart')
    }


def imported_files(path: str, source: str) -> set[str]:
    files = set()
    for directive in DIRECTIVE.findall(source):
        for target in TARGET.findall(directive):
            if target.startswith('package:zenith/'):
                files.add('lib/' + target.removeprefix('package:zenith/'))
            elif ':' not in target:
                files.add(normpath(str(PurePosixPath(path).parent / target)))
    return files


def affected_tests(changed: list[str], sources: dict[str, str]) -> list[str]:
    tests = sorted(path for path in sources if path.endswith('_test.dart'))
    if any(path in AFFECTS_ALL for path in changed):
        return tests

    importers = defaultdict(set)
    for path, source in sources.items():
        for target in imported_files(path, source):
            importers[target].add(path)

    reached = set()
    waiting = []
    for path in changed:
        if path.endswith('.dart'):
            waiting.append(path)
        elif path.startswith(SCRIPT_FOLDERS):
            waiting += [test for test in tests if test.startswith(SCRIPT_TESTS)]
        else:
            waiting += [name for name, source in sources.items() if path in source]
    while waiting:
        path = waiting.pop()
        if path not in reached:
            reached.add(path)
            if path not in HUBS or path in changed:
                waiting += importers[path]
    return [test for test in tests if test in reached]


def main() -> int:
    if len(sys.argv) != 3:
        print(f'Usage: {sys.argv[0]} <from> <to>', file=sys.stderr)
        return 1
    for test in affected_tests(changed_files(*sys.argv[1:]), read_sources()):
        print(test)
    return 0


if __name__ == '__main__':
    raise SystemExit(main())
