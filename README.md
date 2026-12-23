# workout_tracker

A new Flutter project.

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Lab: Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Cookbook: Useful Flutter samples](https://docs.flutter.dev/cookbook)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.

## Redesign

The app is being rebuilt on a new design, on the branch `redesign`:

- [docs/DESIGN.md](docs/DESIGN.md): the binding design spec
- [docs/design](docs/design/README.md): pictures, measurements, prototypes, data
- [docs/redesign_contract.md](docs/redesign_contract.md): the shared code interface
- [docs/redesign_plan.md](docs/redesign_plan.md): the work packages

`flutter run -t lib/main_sample.dart` starts the new app with sample data.
Holding two fingers on the screen opens the debug page, which switches the
data and opens every page and the component gallery.

`flutter test --enable-impeller test/visual/redesign.dart` renders the scenes of
`test/visual/scenes/` to `build/redesign/`; add `--dart-define=ONLY=home` for
one feature. Phones draw with Impeller, which shows mistakes that the usual test
engine hides. Open `build/redesign/compare.html` to compare them with the design.

## Git Hooks

This repo includes versioned git hooks in `.githooks/`.

Run this once after cloning:

```sh
git config core.hooksPath .githooks
```

`pre-push` runs the same checks as CI, through `scripts/ci_checks.sh`:

1. Flutter matches the version in `.flutter-version`
2. `flutter pub get`
3. `dart format lib test`
4. `flutter analyze`
5. UI policy, maintainability and coverage gates (coverage runs every test)
6. `flutter build apk --debug`

`pre-commit` runs the quick part: 1 to 4, the UI policy and maintainability
checks, and only the tests that the change can affect. `scripts/affected_tests.py`
picks them by following the imports. To run everything on each commit again,
remove the step names at the end of `.githooks/pre-commit`.

Code that passed all checks is not checked again by the next push. The results
are kept in the shared git folder (`zenith-passed`).

`pre-commit` checks what is staged and `pre-push` checks `HEAD`. Both compare
against the branch the work goes into, like a pull request: `CI_MAIN_REF`, else
the branch named in `.ci-base`, else `origin/main`. `.ci-base` says
`origin/redesign` while the redesign is built. Pushes take several minutes and need
the Android SDK. The checks read the working tree, so stash unfinished work if
you want exactly what CI will see.

The heavy steps, `gate` and `build`, run in one checkout at a time. Others wait
for a lock in the shared git folder (`zenith-heavy.lock`), and a lock whose
process is gone is taken over.

To run some checks by hand, name them: `scripts/ci_checks.sh format analyze`.

To move to a new Flutter release, run `flutter upgrade`, change
`.flutter-version` and commit whatever the upgrade needs in the same pull
request.

If you want to run the same UI policy against the full app instead of just the
delta, use:

```sh
scripts/check_changed_dart_policy.sh --all
```

Blocking policy checks:

- `withOpacity(...)` usage in `lib/`.
- Raw `Colors.*` or `CupertinoColors.*` usage outside `lib/theme/`.
- Hardcoded color constructors outside `lib/theme/`.
- `TextStyle(...)`, `TextTheme(...)`, `ColorScheme(...)`, or `ThemeData(...)` definitions outside `lib/theme/`.
- Newly added direct `AppThemeColors.*` or `AppTextStyles.*` usage outside `lib/theme/` on changed-file scans (`--all` blocks any remaining usage).
- In `lib/features/`: `showModalBottomSheet`, `showDialog`, `SnackBar`, `Icons.`, `CupertinoIcons.`, Material and Cupertino buttons, `BorderRadius.circular`, `Duration(milliseconds:` and `fontSize:`. These come from `lib/ui/` and `lib/theme/`.
- In `lib/ui/`: `Icons.` and `CupertinoIcons.`.

Maintainability gate:

- `scripts/check_changed_dart_maintainability.py` enforces architecture boundaries, a changed-function complexity budget, changed-file test adjacency, and explicit annotation for new public top-level API surface.
- The new folders may only import what the table in [docs/redesign_contract.md](docs/redesign_contract.md) lists, and only `lib/dev/` and `lib/main_sample.dart` may import `lib/dev/`. `lib/domain/` may also use the pure `dart:` libraries `async`, `collection`, `convert` and `math`.
- Architecture checks block non-UI layers from importing screens/widgets, block UI from importing DAOs or low-level database services directly, and block insights code from reaching into persistence internals.
- Complexity checks apply to changed functions and block functions above `80` lines, above `10` decision points, or above nesting depth `5`.
- Test adjacency checks require non-trivial production changes to also change a matching `test/<path>*_test.dart` file unless the file explicitly opts out.
- Public API checks require explicit annotation for newly added public top-level `class`/`enum`/`mixin`/`extension`/`typedef`, `export`, and public top-level functions. In `lib/domain/`, `lib/ui/`, `lib/app/` and `lib/features/` only exports need it, the contract is the review of the rest.
- Diff-only checks run on `--staged` and `--range`; `--all` runs only the architecture and complexity checks.

Allowed escape hatches for exceptional cases:

- `// policy: allow-boundary <reason>` to bypass an architecture rule in a file.
- `// policy: allow-complexity <reason>` to bypass the complexity budget in a file.
- `// policy: no-test-needed <reason>` to bypass changed-file test adjacency in a file.
- `// policy: allow-public-api <reason>` on or immediately above a new public top-level declaration or export.

Warning-only policy checks:

- Likely inline user-facing strings.

Coverage gate:

- `scripts/check_changed_dart_coverage.sh` is now a stable shell entrypoint that delegates to `scripts/check_changed_dart_coverage.py`.
- The gate combines two checks from one authoritative cached `flutter test --coverage` run: all Dart tests must pass, and changed non-frontend production files must meet the coverage threshold.
- The pre-push hook forces a fresh full-suite coverage run by setting `ZENITH_DISABLE_COVERAGE_CACHE=1`, so pushes validate against a new `flutter test --coverage` execution instead of a reused local cache.
- The script caches that full-suite test+coverage artifact under `.dart_tool/coverage_gate/` and reuses it when no `lib/**/*.dart`, `test/**/*.dart`, `pubspec.yaml`, `pubspec.lock`, or coverage-script inputs have changed.
- Set `ZENITH_DISABLE_COVERAGE_CACHE=1` to force a fresh coverage run.
- Set `ZENITH_COVERAGE_CACHE_DEBUG=1` to print cache fingerprint decisions.
- Frontend paths are excluded from enforcement: `lib/screens/`, `lib/widgets/`, `lib/theme/`, `lib/ui/`, `lib/features/`, `lib/app/`, `lib/dev/`, `lib/main.dart` and `lib/main_sample.dart`.
- Non-instrumentable files are also excluded from enforcement: `lib/domain/muscle.dart`, `lib/models/typedefs.dart` and `lib/services/insights/insight_data_provider.dart`.
- The minimum per-file coverage defaults to `80%` and can be overridden with the `ZENITH_MIN_CHANGED_FILE_COVERAGE` environment variable.

Theme and token definitions now belong in `lib/theme/`. UI code should consume them through `context.appScheme`, `context.appText`, and `context.appColors`. Direct `AppThemeColors` and `AppTextStyles` references are compatibility aliases that should only shrink over time, not be added back into non-theme UI code.

## Screenshots

Render every screen in light and dark mode to PNG, using a seeded temporary
database:

```sh
flutter test test/visual/capture.dart
```

Images are written to `build/screenshots`, or to the directory given with
`--dart-define=OUT=<directory>`. The tool is not part of the test suite. Emoji
render only on macOS.

## CI Toolchain Image

This repo supports a promoted CI toolchain image that preinstalls Java,
Flutter, and Android SDK components for faster self-hosted CI runs. The main
quality gate auto-detects that toolchain and skips setup steps when it is
already present, while still keeping fallback setup steps for compatibility.

See `docs/ci_toolchain_image.md` for the image lifecycle, promotion flow,
required secrets and variables, and the runner label configuration.
