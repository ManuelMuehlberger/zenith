# Zenith

A workout tracker built with Flutter. Data stays on the phone, in SQLite.

## Run

```sh
flutter pub get
flutter run                          # the app
flutter run -t lib/main_sample.dart  # the app with sample data
```

With sample data, holding two fingers on the screen opens the debug page, which
switches the data and opens every page and the component gallery.

## Structure

| Folder | Content |
|---|---|
| `lib/domain/` | Types, store interfaces, calculations, wording |
| `lib/theme/` | Tokens, palettes, theme |
| `lib/ui/` | Components |
| `lib/features/` | Pages and their sheets, one folder per feature |
| `lib/app/` | Start, scope, routes, tabs, starting a workout |
| `lib/data/` | The stores on top of the services |
| `lib/services/`, `lib/models/`, `lib/utils/`, `lib/constants/` | Database, DAOs, notifications, backup |
| `lib/dev/` | Sample stores and gallery, only for `lib/main_sample.dart` |

- [docs/DESIGN.md](docs/DESIGN.md): the binding design spec
- [docs/design](docs/design/README.md): pictures, measurements, prototypes, data
- [docs/redesign_contract.md](docs/redesign_contract.md): the shared code interface and what each folder may import
- [docs/roadmap.md](docs/roadmap.md): what comes later, for example health sync
- [docs/user_testing.md](docs/user_testing.md): what people said in tests, and what became of it
- [docs/database_schema.md](docs/database_schema.md): the database and its upgrades
- [docs/sync.md](docs/sync.md): the automatic backup and sync, its safety rules and what is weak

## Pictures

`flutter test --enable-impeller test/visual/redesign.dart` renders the scenes of
`test/visual/scenes/` to `build/redesign/`; add `--dart-define=ONLY=home,plan`
for some features and `--dart-define=DARK=true` for the dark appearance, which
goes to `build/redesign-dark/`. Phones draw with Impeller, which shows mistakes that the usual test
engine hides. Open `build/redesign/compare.html` to compare them with the design.
The tool is not part of the test suite.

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
6. `flutter build apk --release`

`pre-commit` runs the quick part: 1 to 4, the UI policy and maintainability
checks, and only the tests that the change can affect. `scripts/affected_tests.py`
picks them by following the imports. To run everything on each commit again,
remove the step names at the end of `.githooks/pre-commit`.

Code that passed all checks is not checked again by the next push. The results
are kept in the shared git folder (`zenith-passed`).

`pre-commit` checks what is staged and `pre-push` checks `HEAD`. Both compare
against the branch the work goes into, like a pull request: `CI_MAIN_REF`, else
the branch named in a `.ci-base` file, else `origin/main`. Pushes take several
minutes and need the Android SDK. The checks read the working tree, so stash
unfinished work if you want exactly what CI will see.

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
- In `lib/features/`: `showModalBottomSheet`, `showDialog`, `SnackBar`, `Icons.`, `CupertinoIcons.`, Material and Cupertino buttons, `BorderRadius.circular`, `Duration(milliseconds:` and `fontSize:`. These come from `lib/ui/` and `lib/theme/`.
- In `lib/ui/`: `Icons.` and `CupertinoIcons.`.

Maintainability gate:

- `scripts/check_changed_dart_maintainability.py` enforces architecture boundaries, a changed-function complexity budget, changed-file test adjacency, and explicit annotation for new public top-level API surface.
- The folders of the app may only import what the table in [docs/redesign_contract.md](docs/redesign_contract.md) lists, and only `lib/dev/` and `lib/main_sample.dart` may import `lib/dev/`. `lib/domain/` may also use the pure `dart:` libraries `async`, `collection`, `convert` and `math`.
- Services, models and utils must not import the UI or `lib/main.dart`.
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
- Frontend paths are excluded from enforcement: `lib/theme/`, `lib/ui/`, `lib/features/`, `lib/app/`, `lib/dev/`, `lib/main.dart` and `lib/main_sample.dart`.
- Non-instrumentable files are also excluded from enforcement: `lib/domain/muscle.dart` and `lib/models/typedefs.dart`.
- The minimum per-file coverage defaults to `80%` and can be overridden with the `ZENITH_MIN_CHANGED_FILE_COVERAGE` environment variable.

Theme and token definitions belong in `lib/theme/`. UI code takes colours and
type from `context.z` and the theme.

## Android Signing

CI signs every release APK with one permanent key, so that each APK installs
over the one before. The key is not in the repository. A local build uses the
debug key, unless `ANDROID_KEYSTORE_PATH` and `ANDROID_KEYSTORE_PASSWORD` name
the permanent one. See [docs/ci_toolchain_image.md](docs/ci_toolchain_image.md#android-signing-key)
for how to restore or replace it.

## CI Toolchain Image

This repo supports a promoted CI toolchain image that preinstalls Java,
Flutter, and Android SDK components for faster self-hosted CI runs. The main
quality gate auto-detects that toolchain and skips setup steps when it is
already present, while still keeping fallback setup steps for compatibility.

See `docs/ci_toolchain_image.md` for the image lifecycle, promotion flow,
required secrets and variables, and the runner label configuration.
