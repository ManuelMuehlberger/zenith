# Copilot Instructions

Zenith is a workout tracker built with Flutter. Data stays on the phone, in SQLite.

## Commands

```sh
flutter pub get
flutter analyze
flutter test
flutter test test/services/workout_session_service_test.dart   # one file
flutter run                            # the app
flutter run -t lib/main_sample.dart    # the app with sample data
git config core.hooksPath .githooks    # once after cloning
```

The hooks run format, analyze, the rule checks and tests. See `README.md`.

## Architecture

- `lib/main.dart` opens the database, builds the stores (`lib/data/real_stores.dart`) and starts the app in `lib/app/`.
- `lib/domain/` holds the types, the store interfaces, the calculations and the wording. It is pure Dart.
- `lib/features/<name>/` holds pages and their sheets. A feature never imports another feature.
- `lib/ui/` holds the components, `lib/theme/` the tokens and the theme.
- Pages read the stores through `AppScope.of(context)` and listen with `ListenableBuilder`.
- `lib/data/` implements the stores on top of `lib/services/`.
- `DatabaseHelper` owns the schema and its upgrades. DAOs are in `lib/services/dao/`. The exercise catalog is `assets/gym_exercises_complete.toml`.
- The import table in `docs/redesign_contract.md` says what each folder may import. A check enforces it.

## Conventions

- Import `package:material_ui/material_ui.dart`, never `package:flutter/material.dart`.
- Colours, type, radius and motion come from `lib/theme/`. Icons, buttons and sheets come from `lib/ui/`.
- Weights are stored in kilograms, dates are local time.
- A changed file in `lib/` needs a change in its test under `test/`.
- A schema change needs a new database version, an upgrade that keeps all data, and tests from older versions. See `docs/database_schema.md`.
- Use `package:logging` with `Logger('TypeName')`, set up in `lib/utils/app_logger.dart`.
- The design is described in `docs/DESIGN.md`.
