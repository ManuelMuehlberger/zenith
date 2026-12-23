# Zenith revival plan

Written 2026-12-22, against `main` at `8d78a6b`.

## Goal

Pick development back up by **refactoring, not rewriting**. Keep the data layer, services and tests. Rebuild the presentation layer screen by screen on one design system that looks right on both iOS and Android.

## Starting point

- `flutter analyze` is clean and all 909 tests pass.
- The review reproduced several bugs that the tests miss (Phase 1).
- Colours and text styles are shared tokens. Spacing, corner radii, opacity, motion and components are not.
- 19 UI files (4,954 lines) cannot be reached from `lib/main.dart`.

## Phases

| Phase | Outcome | Who | Depends on |
|---|---|---|---|
| 1. Stabilise | Bugs fixed, dead code gone | Subagent | Nothing |
| 2. Direction | One visual direction chosen | Manuel, with mockups from Claude | Nothing; runs alongside 1 |
| 3. Design system | Tokens, components, gallery, reference images, `DESIGN.md` | Agent | 1 and 2 |
| 4. Migration | Every screen on the new system | Agent, one PR per screen, approved by Manuel | 3 |

---

## Phase 1: Stabilise

### Rules

- **No visual redesign.** Phases 2–4 replace the UI, so change it only where a fix needs it.
- One PR per work item, in the order below. For each bug, write the failing test first, then the fix.
- Follow the gates in `README.md`. Do not bypass hooks. Use `// policy:` escape hatches only with a real reason.
- Do not credit Claude in commits or PRs.
- Disregard the unfinished 3D achievement viewer work. It is uncommitted in the main checkout and is not part of this branch. Do not copy it over.
- If a finding below does not reproduce, say so. Do not invent a fix.

### 1.1 Safe import (data loss, do first)

`lib/services/export_import_service.dart`

**Problem:** the live database is overwritten with whatever file was picked. A non-database file took the workout count from 112 to 0.

**Done when:**
- The picked file is checked before the live database is touched: it opens as SQLite, has the expected tables, and its version is not newer than the app's.
- The current database is backed up first and restored if anything fails.
- Tests cover a non-database file, a database from another app, a newer version, a failed copy and a valid backup. The first four leave existing data intact.
- After a successful import the services reload, so the "please restart the app" message is no longer needed.

### 1.2 Overlapping edits in an active workout

`lib/services/workout_session_service.dart`, `lib/screens/active_workout_screen.dart`

**Problem:** `updateSet` and `toggleSetCompletion` read the session, wait for the database, then write back the old copy. Saving reps and weight at the same moment lost the reps. The screen's add, remove and reorder actions have the same shape: they build on their own copy of the session.

**Done when:**
- Session changes run one at a time, and each starts from the latest session.
- Add set, remove set and reorder go through the service rather than the screen's copy.
- Tests cover two overlapping `updateSet` calls, and an edit made during an add-set. Both the in-memory session and the database keep every change.

### 1.3 Completing a set saves its goal

**Decision needed (D1).** Proposed behaviour, to be used unless Manuel says otherwise:

- Ticking a set fills only the *empty* actual values from the goal: reps and weight for strength, duration and difficulty for cardio.
- Typed values are never overwritten, including a typed 0. Today an emptied field is also saved as 0, so the two cases must be told apart.
- Unticking keeps the values.
- The notification's "next set" action behaves the same way.
- The text fields show the filled values straight away. They keep their own controllers, so they will not update by themselves.

**Test:** goal of 10 × 60 kg, tick without typing, volume is 600. It is 0 today.

### 1.4 New workout missing from the list

`lib/main.dart`, `lib/screens/workout_builder_screen.dart`, `lib/services/workout_template_service.dart`

**Problem:** a workout created with the dock "+" is saved but only appears once the screen is rebuilt.

**Done when:** the template service notifies listeners on every change and the builder screen observes it. Do not patch only the dock button. Add a widget test through `MainScreen`.

### 1.5 Starting a workout and slow lookups

- Remove the per-exercise `getLastWorkoutForExercise` call in `startWorkout`. Its result is unused, and six exercises cause six full history reloads.
- Add indexes for `WorkoutSet.workoutExerciseId`, `WorkoutExercise.workoutId` and `WorkoutExercise.workoutTemplateId`. This needs a new database version, with tests for both a fresh install and an upgrade.

### 1.6 Remove dead code

Check each file is still unreferenced before deleting it.

- `lib/screens/calendar_screen.dart`
- `lib/widgets/`: `active_exercise_card`, `custom_reorderable_exercise_list`, `edit_workout_app_bar`, `exercise_card`, `expandable_workout_list`, `expandable_workout_template_card`, `insights_calendar`, `insights_stat_card`, `modular_reorderable_exercise_card`, `reorderable_exercise_card`, `reorderable_workout_list`, `set_edit_options_sheet`, `workout_card`
- `lib/widgets/exercise_info/`: `exercise_instructions_section`, `exercise_muscle_groups_section`, `exercise_stats_section`
- `lib/widgets/insights/weekly_muscle_activation_card.dart`
- `lib/widgets/timeline/skeleton_timeline_row.dart`

Also:

- Delete the tests that cover only these files: `expandable_workout_template_card_test`, `weekly_muscle_activation_card_test` and `modular_reorderable_exercise_card_test`.
- Remove `WorkoutService` methods with no callers in `lib/`. It still carries folder and template editing that now lives in `WorkoutTemplateService`.
- Remove unused packages: `soft_edge_blur`, `flutter_floating_bottom_bar`, `flutter_animate`, and `shimmer` once its only user is deleted.
- **Keep** `cupertino_icons` (it supplies the icon font, with no import to find) and the Advanced Insights page (still live; handled in Phase 4).

### 1.7 Small fixes

- Settings shows the age where the user's name belongs (`settings_profile_section.dart`).
- `DebugSettingsScreen.isEnabled` is always `true`. Limit it to debug builds, because the menu includes "Clear All Data".
- `completeWorkout` clears the insight feed cache but not the `InsightsService` cache, and deleting a workout clears neither. Clear both in both cases. This one comes from reading the code, so confirm it with a test first.

### 1.8 Screenshot tool

Add a test tool that renders each screen in light and dark mode to PNG, using a seeded temporary database. It must not run as part of the normal test suite. Phase 3 builds on it.

A working prototype is in this temporary folder; copy it early:
`/private/tmp/claude-501/-Users-manu-Documents-Projects-zenith/973724ae-520b-4a81-a20d-e67a2ca24536/scratchpad/app/test/visual/`

- `harness.dart` and `capture_test.dart`: the renderer. Fonts load from a hardcoded Homebrew path, which must be made portable. Some button text and emoji do not render yet.
- `bugs_data_test.dart` and `bugs_ui_test.dart`: the tests behind 1.1–1.5, to adapt.

### Not in Phase 1

These need a decision or carry more risk than they first appear to:

- **Units (D2).** Switching kg to lbs only changes the label, so 100 kg becomes 100 lbs. Proposed fix: store kg, convert for display and input. Existing lbs users have pounds stored as plain numbers, so this needs a migration, and histories with a past switch cannot be separated reliably.
- **Foreign keys (D3).** They are declared but not enforced. **Do not simply switch them on:**
  - `Workout.templateId` references `Workout`, but templates live in `WorkoutTemplate`, so starting a workout from a template would be expected to fail.
  - `WorkoutExercise.exerciseSlug` cascades on delete, so deleting a custom exercise would also delete its workout history.
  - Fix the schema and clean up orphaned rows first.

### Phase 1 is finished when

- Every item above is merged, or reported as not reproducible.
- `flutter analyze` is clean and the full test suite passes.
- The final report lists what changed, what was skipped, and anything new that was found.

### Implementation (2026-12-22)

All eight items are implemented, in stacked branches that merge in this order:

| Item | Branch | Implemented |
|---|---|---|
| 1.1 | `fix/safe-import` | The picked file is checked on a copy before the live database is touched. The old database is restored if the new one fails to open, and stays on disk if restoring fails too. Services and screens reload, so no restart is needed. |
| 1.2 | `fix/serialize-session-edits` | Session changes run one at a time. Add set, remove set, reorder and add exercise go through the service, and the screen follows its session. |
| 1.3 | `fix/fill-goal-on-complete` | Ticking a set fills empty values from the goal (D1 as proposed). An emptied field is stored as empty, a typed 0 as 0. |
| 1.4 | `fix/refresh-workout-list` | The template service notifies on every change and the builder screen observes it. |
| 1.5 | `perf/start-workout-and-indexes` | The unused history lookup is gone. Database version 15 adds the three indexes. |
| 1.6 | `chore/remove-dead-code` | The 19 listed files, their tests, unused `WorkoutService` methods and four packages are removed. |
| 1.7 | `fix/settings-debug-and-caches` | Settings shows the name, the debug menu is limited to debug builds, and completing or deleting a workout clears both insight caches. |
| 1.8 | `chore/screenshot-tool` | `flutter test test/visual/capture.dart` renders the screens to `build/screenshots`. It is not part of the test suite. |

At the end, `flutter analyze` was clean, all 916 tests passed on the last branch and the pre-push gate passed for the whole stack. The count includes new tests and drops those of deleted code.

**Added beyond the items above**

- Removing every exercise no longer breaks the "next set" action.
- A new set no longer starts with a weight of 0 that nobody typed.
- A failed insight feed cache clear is logged instead of thrown, so it cannot make a delete or completion look failed.

**Omitted or not verified**

- Nothing in "Not in Phase 1" was touched (units, foreign keys).
- Nothing was run on a phone or simulator. Export and import need a check on real devices, especially Android.
- The debug menu limit has no release-build test, because tests always run as debug builds.

**Found along the way**

- Backups older than database version 3 are now refused. They use different table names, which the upgrade code cannot migrate.
- The selected "kg" label in Settings and Edit Profile is grey on blue and hard to read.
- The "Workouts" section heading is cut off to "WORKO…" at iPhone width.
- `flutter analyze` excludes `test/`, so broken tests only show when they run or when the commit hook checks changed files.
- In a linked git worktree the hooks fail: git exports `GIT_DIR`, and Flutter then reads its own version as `0.0.0-unknown`.
- Debug data is written straight through the DAOs, so it does not notify the workout list. The list still reloads when Settings closes.
- Button styles in the app theme name no font family. Devices use the system font, but the screenshot tool has to set one.
- Emoji in screenshots render only on macOS.

---

## Phase 2: Choose a direction

**Principle:** Material 3 as the technical base, with Zenith's own look on top. It should look like neither a stock iOS app nor a stock Google app.

| Same on both platforms | Follows the platform |
|---|---|
| Colour, type, spacing, shape, one icon set | Back gesture and page transitions |
| Buttons, cards, headers, form fields | Scroll physics |
| Dialogs, sheets, feedback messages, loading states | Text selection, share sheet, file picker |

**Deliverable:** 2–3 distinct directions, each showing Home, Active Workout and Insights, on iPhone and Android, in light and dark mode.

Each direction must answer:

- Navigation: floating glass dock, or a simpler solid bar with labels?
- One clear style each for primary, secondary and destructive actions.
- How a set is logged quickly with one hand, mid-workout.
- What replaces the pull-past-the-end gesture. Default: a visible button.
- Text contrast of at least 4.5:1. White on the dark-mode blue button is 2.07:1 today.

**Finished when:** Manuel has picked one direction, or a named mix.

## Phase 3: Design system

1. **Tokens** in `lib/theme/`: spacing, radius, opacity, elevation, motion and icon sizes, alongside the existing colour and type.
2. **About 15 components** in `lib/ui/`: page header, card, button, icon button, chip, list row, text field, number field, segmented control, dialog, sheet, feedback message, loading state, empty state and navigation bar.
3. **Gallery screen** in debug builds showing every component in every state.
4. **Reference images** for components, in light and dark mode, at normal and large text size, checked in CI on one fixed platform.
5. **`docs/DESIGN.md`**, short and strict: which component to use when, plus gestures, haptics, motion and wording.
6. **Policy checks:** extend `scripts/check_changed_dart_policy.sh` to block raw padding, radius, duration, buttons, dialogs and Cupertino widgets in screens. Existing violations go on a list that may only shrink.

## Phase 4: Migrate screen by screen

Order:

1. Active Workout and Completion
2. Workouts and Create/Edit Workout
3. Home and History
4. Insights: move the filters and exercise statistics into the main page, then remove Advanced Insights
5. Exercise picker, info and custom exercise
6. Settings, Profile and Onboarding

Each PR:

- Uses only shared components and tokens.
- Moves screen logic into a small `ChangeNotifier` controller. No direct service calls from widgets, and no new state management package.
- Deletes the code it replaces.
- Includes before/after images in light and dark mode, and is checked on a real iPhone and Android device for gestures, haptics and motion.
- Is approved by Manuel.

---

## Open decisions

| # | Question | Proposed answer | Blocks |
|---|---|---|---|
| D1 | Should ticking a set save its goal values? | Yes, empty fields only | 1.3 (proceeds as proposed) |
| D2 | How should units be stored? | kg, converted for display | Units fix |
| D3 | Enforce foreign keys? | Yes, after the schema fix | Foreign key work |
| D4 | Keep the current character (blue, large rounded cards, medals) or make a clear break? | Open | Phase 2 |
| D5 | What is the app called? The code uses Zenith, Workout Tracker and Workout Logger. | Open | Phase 3 wording |
