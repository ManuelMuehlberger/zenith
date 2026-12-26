# Redesign plan

How the design in [DESIGN.md](DESIGN.md) gets into the app, split into 34 packages that can largely be built at the same time. It replaces phases 3 and 4 of the [revival plan](revival_plan.md).

## 1. How it works

- **The new app grows beside the old one.** New code lives in new folders. The old screens stay untouched and working until package I1 switches over and I2 deletes them.
- **A fixed contract comes first.** [redesign_contract.md](redesign_contract.md) has every type, store and component signature. Two packages turn it into code with sample data and empty shells. After that nobody has to wait for anybody else's insides.
- **Every file has one owner.** Two packages that run at the same time never edit the same file.
- **The redesign was merged into `main` on 24 December 2026.** Everything after that is a small branch from `main` with its own pull request into `main`. The rules about the branch `redesign` below are history.

```
Wave 0        F1 types, sample data      F2 theme, shells, routes      D1 database      N1 name
                       │                          │                       │
Wave 1                 ├── D2 D3 D4 D5 ───────────│───────────────────────┤── D6
                       └──────────┬───────────────┘
                                  ├── C1 C2 C3 C4 C5 C6 C7
                                  └── S1 S2 S3 … S15        ← phone check after S1 + S2
Wave 2                            I1 connect and switch
                                  I2 remove the old app      I3 phones and accessibility
Later                             L1 medals   L2 dark mode   L3 pictures   L4 lock screen
```

Longest chain: F1 → F2 → C5 → S1 → I1 → I3. Everything else fits beside it.

## 2. All packages

Size: S is one component file or a small page, M a page with several sheets, L several pages or difficult logic.

| Package | Content | Size | Can start after | Needed to finish |
|---|---|---|---|---|
| **F1** | Types, calculations as stubs, wording, sample stores, checks for the new folders | L | now | |
| **F2** | Font, theme, component shells, routes, gallery, picture tool | L | now, shells after F1 | F1 |
| **D1** | Database version 19 | M | now | |
| **N1** | Name, portrait, light system bars | S | now | |
| **D2** | Volume and usual amount | M | F1 | |
| **D3** | Strength, records, changes, achievements | M | F1 | |
| **D4** | Workout time, body weight, suggestions | S | F1 | |
| **D5** | Running workout store, rest timer, cardio clock | L | F1 | |
| **D6** | Stores for profile, exercises, plans, history, backup, insights | L | F1 | D1, D2, D3, D4 |
| **C1** | Buttons, segments, chips, switch, stepper, field | M | F2 | |
| **C2** | Page, header, card, row, sheet, note | M | F2 | |
| **C3** | Muscle figure | M | F2 | |
| **C4** | Covers and finish animation | M | F2 | |
| **C5** | Wheels, bar and plates, ruler, dial, rail | L | F2 | |
| **C6** | Bars, line, gauge, calendar, discs, medal | L | F2 | |
| **C7** | Icons, tab bar, running bar, timeframe circle | M | F2 | |
| **S1** | Running workout | L | F2 | C1, C2, C5, C7 |
| **S2** | Finish | M | F2 | C1, C2, C4, C5, C6 |
| **S3** | Workouts tab with folders | L | F2 | C1, C2, C4 |
| **S4** | Workout page | L | F2 | C1, C2, C4 |
| **S5** | Exercise picker, library, info | M | F2 | C1, C2, C3 |
| **S6** | Own exercise | S | F2 | C1, C2, C3 |
| **S7** | Home with calendar | M | F2 | C2, C3, C4, C5, C6 |
| **S8** | Insights overview | L | F2 | C2, C4, C5, C6, C7 |
| **S9** | Strength and exercise progress | M | F2 | C1, C2, C3, C6, C7 |
| **S10** | Volume | M | F2 | C1, C2, C3, C6, C7 |
| **S11** | Body weight | S | F2 | C2, C5, C6, C7 |
| **S12** | History, workout time, past workout | L | F2 | C1, C2, C4, C5, C6 |
| **S13** | Profile and backup | M | F2 | C1, C2, C3 |
| **S14** | First start, achievements | M | F2 | C1, C2, C3, C6 |
| **S15** | Tabs, running bar, open workout sheets | S | F2 | C2, C4, C7 |
| **I1** | Connect real stores, switch the app over | M | S1 to S15, D5, D6 | |
| **I2** | Remove the old app | L | I1 | |
| **I3** | Phones, accessibility, speed | M | I1 | I2 |

"Can start after" means the code of that package is merged into `redesign`. "Needed to finish" means: build against the shells now, compare pictures once these are merged.

### Order when fewer agents are available

Take the first free package from this list. It keeps the longest chain moving and gives you something to try on a phone early.

1. F1, D1, then F2, N1
2. C2, C1, C5, S1
3. C7, C4, C6, S2, then **phone check**
4. D5, D3, D2, C3
5. S4, S3, S5, S7
6. D4, D6, S8, S10, S9
7. S12, S15, S13, S14, S6, S11
8. I1, then I2 and I3

## 3. Rules for every package

**Branch and pull request**

- Branch `rd/<package>-<name>` from the current `redesign`, for example `rd/s1-running-workout`. One pull request per package into `redesign`.
- Merge `redesign` into the branch before opening the pull request and whenever a needed package was merged.
- Never credit an AI tool in commits or pull requests.
- Never skip the hooks. A `// policy:` exception needs a real reason in the same line.

**Scope**

- Edit only the files listed under "Owns", plus their tests. If something else has to change, follow the contract rules or ask.
- No new packages in `pubspec.yaml` without approval. F2 adds what is known to be needed.
- The old screens and widgets are not changed, not reused and not deleted before I2.
- If a rule is unclear or a picture contradicts it, write it into the pull request instead of deciding silently.

**Done means, for every package**

1. The commit hook passes. It runs only the affected tests. All tests, coverage and the Android build run once, when the package is merged and pushed.
2. The rules named in the package are met, and its listed tests exist.
3. No leftover TODO, no commented-out code, no unused parameter.

**Done means, in addition, for every C and S package**

4. The picture tool shows each listed screen and state next to its reference. Positions and sizes differ by 2 px at most, colours are exact. Text may break differently by a word. Every larger difference is listed with its reason in the pull request, together with the comparison picture.
5. A widget test for each: tap targets of at least 44 (`meetsGuideline(iOSTapTargetGuideline)`), labels (`labeledTapTargetGuideline`), text at 200% on 360 wide without overflow, and the end state with animations disabled.
6. Texts match [DESIGN.md](DESIGN.md) chapter 6 and the measurement sheets.

**Working on one computer**

- Each package needs its own folder with its own copy of the branch. A built copy takes about 3.3 GB.
- Four at a time is a sensible limit for this Mac (16 GB of memory, 26 GB of free disk). Pushing builds the Android app and runs all tests, so F1 makes the folders wait for each other.
- Delete a folder once its package is merged.

### Prompt for an agent

```
Build package <ID> of the Zenith redesign.

Read first, in this order:
1. docs/redesign_plan.md: chapter 3 and the section of package <ID>
2. docs/DESIGN.md: chapters 1 to 6, and the chapters named in the package
3. docs/redesign_contract.md: the files you use
4. docs/design/README.md, then the pictures and measurement sheets of the package

Work on branch rd/<id>-<name>, created from origin/redesign.
Edit only the files the package owns, and their tests.
When every point of "Done" is met, open a pull request into redesign. In it, list:
what was built, differences from the pictures with reasons, open questions.
Do not credit an AI tool in commits or the pull request.
```

---

## 4. Wave 0

### F1: Types, sample data, checks

**Owns:** `lib/domain/`, `lib/dev/sample_*.dart`, `scripts/`, `.ci-base`, the README chapter on checks.

1. **Checks first,** as a small pull request of its own, so that everyone can use them:
   - `.ci-base` contains `origin/redesign`. `scripts/local_ci.sh` and `scripts/resolve_diff_base.sh` use `CI_MAIN_REF`, then this file, then `origin/main`. I2 deletes the file.
   - Heavy steps (`gate`, `build`) of several folders wait for each other through a lock in the shared git folder (`git rev-parse --git-common-dir`). A lock whose process is gone is taken over.
   - `check_changed_dart_coverage.py`: `lib/ui/`, `lib/features/`, `lib/app/`, `lib/dev/` and `lib/main_sample.dart` are exempt like today's screens. `lib/domain/` and `lib/data/` need 80%.
   - `check_changed_dart_maintainability.py`: enforce the import table of the contract. New public classes in `lib/domain/`, `lib/ui/`, `lib/app/` and `lib/features/` need no `allow-public-api` line, because the contract is their review.
   - `check_changed_dart_policy.sh`: in `lib/features/` block `showModalBottomSheet`, `showDialog`, `SnackBar`, `Icons.`, `CupertinoIcons.`, all Material and Cupertino buttons, `BorderRadius.circular`, `Duration(milliseconds:` and `fontSize:`. In `lib/ui/` block `Icons.` and `CupertinoIcons.`.
   - Tests for the new rules, in the way the scripts are tested or run today, with one bad and one good file each.
2. **Domain:** copy the "Types and stores" part of the contract. Implement `wording.dart` completely. Calculations stay as stubs for D2 to D4.
3. **Sample stores** in `lib/dev/`: `SampleStores` implements every store in memory from [sample_history.json](design/data/sample_history.json), embedded as a Dart string, with 22 December 2026 as today. The commands really change the data, so that screens can be clicked through.
   - Numbers of `InsightsReader` come from [expected_insights.json](design/data/expected_insights.json) until D2 to D4 are merged. Values that are not in there may be simple, but never empty.
   - The pictures of the running workout and of finish use other "last time" values than the history: bench press 60 kg × 8, 8, 7, 7, overhead press 40 kg × 8, 7, 6, incline dumbbell 22 kg × 10, 9, 9, lateral raise 10 kg × 12, 12, 10. The variant `running` uses these for 16 December.
   - Variants: `full`, `running` (Push day, 5 of 13 sets, rest 1:12), `empty` (new profile, no workouts), `firstDay` (plans, no history), `firstWeek`, `failing` (every command throws).

**Tests:** every row of the wording table, singular forms, lb, a negative change, years. The sample JSON equals the file in `docs/`. Every variant builds.

**Done:** checks merged, `lib/domain/` equals the contract, all variants usable.

### F2: Theme, shells, routes, tools

**Owns:** `pubspec.yaml`, `assets/fonts/`, `lib/theme/zenith_*.dart`, `lib/theme/palettes.dart`, `lib/ui/`, `lib/app/`, `lib/features/` (first version only), `lib/dev/gallery.dart`, `lib/main_sample.dart`, `test/visual/`.

Start with 1 and 2 right away, the rest after F1.

1. **Font:** `Archivo[wdth,wght].ttf` from the Google Fonts repository with its OFL licence file, registered as `Archivo`. The licence goes into Flutter's `LicenseRegistry`.
2. **Theme:** `zenith_tokens.dart` from the contract, `zenithTheme()` with `ZColors`, no ripple, page transition from DESIGN chapter 8 on Android and the platform one on iOS. `palettes.dart` with all drawing colours. A test checks CO1 for every text and background pair in chapter 2.
3. **Shells:** every component of the contract with the right outer size and its label for screen readers, filled with its background colour. One file per contract file, so that each C package owns whole files.
4. **Routes:** `routes.dart` complete, and `start_workout.dart` and `app_shell.dart` (class `AppShell`, the tabs) as shells for S15. For each feature a folder with placeholder pages, so that S packages only replace files of their own:

   | Folder | Pages | Package |
   |---|---|---|
   | `running/` | `RunningWorkoutPage` | S1 |
   | `finish/` | `FinishPage` | S2 |
   | `workouts/` | `WorkoutsPage` | S3 |
   | `plan/` | `PlanPage` | S4 |
   | `exercises/` | `ExercisePickerPage`, `ExerciseLibraryPage`, `ExerciseInfoPage` | S5 |
   | `own_exercise/` | `OwnExercisePage` | S6 |
   | `home/` | `HomePage` | S7 |
   | `insights/` | `InsightsPage` | S8 |
   | `strength/` | `StrengthPage`, `ExerciseProgressPage` | S9 |
   | `volume/` | `VolumePage` | S10 |
   | `body_weight/` | `BodyWeightPage` | S11 |
   | `history/` | `HistoryPage`, `WorkoutTimePage`, `PastWorkoutPage` | S12 |
   | `profile/` | `ProfilePage` | S13 |
   | `first_start/`, `achievements/` | `FirstStartPage`, `AchievementsPage` | S14 |

5. **Sample app:** `flutter run -t lib/main_sample.dart` starts the new app with `SampleStores`. A hidden debug page switches the variant and opens the gallery. The gallery has one file per component file, `lib/ui/gallery/<file>_gallery.dart`, owned by the same C package.
6. **Picture tool:** `flutter test --enable-impeller test/visual/redesign.dart` renders 390 wide at double resolution, full height, with the real fonts, to `build/redesign/`, using the names of the reference pictures. Scenes are listed per feature in `test/visual/scenes/<feature>.dart`, created empty here and owned by the S package. It also writes `build/redesign/compare.html` with reference, result and difference side by side.
7. **Test helper** `test/helpers/redesign_checks.dart` with the checks 5 of "Done" as one call each.

**Done:** the sample app starts on iPhone and Android, every route opens a placeholder, the font is right on both. `compare.html` works with one example scene.

### D1: Database version 19

**Owns:** `lib/services/database_helper.dart`, `lib/services/database_repair.dart`, the models and DAOs of profile, template, workout and folder, `docs/database_schema.md`.

The old app has to keep working with this version.

| Table | New | Filled for existing data |
|---|---|---|
| UserData | `figure`, `weeklyGoal` (3), `restSeconds` (120), `vibrate` (1) | `figure` is male if `gender` is male, else female |
| WorkoutTemplate | `coverStyle`, `coverColor` | Rotating by CV4, in list order |
| Workout | `coverStyle`, `coverColor` | From its template. Without one, workouts with the same name get the same cover |

- **Folders to one level:** a workout in a nested folder moves to the outermost folder above it. Nested folders are then removed. Broken or circular parents count as outermost. No workout may get lost. The old screens may no longer create nested folders.
- `birthdate` and `gender` stay for the old app. I2 removes them.
- Import of older backups runs the same upgrade. A backup of version 19 is refused by older app versions, as before.
- Version 20 added `Exercise.logsLevel` later.

**Tests:** fresh install and upgrade end with the same schema. Upgrade from 18 with nested folders three levels deep, an orphan, a circle, an empty folder: the number of workouts stays the same. Upgrade twice changes nothing. Import of a version 18 backup. All three genders.

### N1: Name and platform settings

**Owns:** `ios/Runner/Info.plist`, `android/app/src/main/AndroidManifest.xml`, start screens of both platforms.

- App name "Zenith" on both. Portrait only on phones on both. Start screen in `page` colour without a logo. Light appearance on iOS, dark icons in the system bars.
- The Android permission `INTERNET` is only needed by the 3D viewer. Note it for I2, do not remove it here.
- Do not change the app ids. See chapter 9.

**Done:** checked on one iOS and one Android simulator with a cold start.

---

## 5. Data packages

All follow DESIGN chapter 7 and are tested with the sample history. The calculations are pure functions without the clock or a store.

### D2: Volume

**Owns:** `lib/domain/calculations_volume.dart`.
**Rules:** MU1, VO1 to VO7.

1. `volumeReport` for all timeframes, both units, muscle filter and single block.
2. A single block compares with the four blocks before it.
3. Fast enough for 1,000 workouts in 16 ms: group once, not per muscle.

**Tests:** everything in `expected_insights.json` about volume, usual, words and weekly blocks. Empty history. First week. Cardio only. An exercise without a muscle. A helper in the same group as the main muscle. A workout just before and after midnight, and across a change to summer time.

### D3: Strength, records, changes, achievements

**Owns:** `lib/domain/calculations_strength.dart`.
**Rules:** ST1 to ST7, HI1, HI3.

`oneRepMax`, `strengthReport`, `exerciseReport`, `workoutSummary`, `achievementReport`.

**Tests:** strength values of `expected_insights.json`. The changes in the picture `finish`, with the "last time" values listed in F1: +2.5 kg, +2 reps, Same, +2 reps and a new best of 62.5 kg. Exercise done once. Bodyweight only. New best within a workout with several sets. Weeks in a row across the new year, with a running week that is not reached yet, and with a changed goal (the current goal counts for all weeks).

### D4: Workout time, body weight, suggestions

**Owns:** `lib/domain/calculations_overview.dart`.
**Rules:** HI2, HI4, SU1 to SU3.

**Tests:** totals of `expected_insights.json` (51, 2.8 a week, 54 min). Body weight +0.3, +0.7 and +1.6 kg. Suggestions on 22 December: Push day with "Chest and shoulders", Pull day, Leg day. Never done workouts, one workout only, all trained yesterday.

### D5: Running workout, rest timer, cardio clock

**Owns:** `lib/data/session_store.dart`, `lib/data/rest_timer.dart`, `lib/data/session_mapping.dart`, `lib/services/workout_session_service.dart`, `lib/services/live_workout_notification_service.dart`.

1. `SessionStore` on top of `WorkoutSessionService`. Keep its ordered changes (`_serialized`), all writes go through it.
2. New in the service: swap, remove with undo, repeat a past workout, planned values that take over the last logged weight, correct a set, finish with chosen minutes.
3. "Last time" for each set number from history, read once at start and when an exercise is added.
4. Rest timer from absolute times, stored in `SharedPreferences`, so that it survives closing the app. Same for the cardio clock.
5. End of rest: one vibration when the app is open and `vibrate` is on. When it is in the background, a notification "Rest is over". Try on real phones how punctual it is and write the result into the pull request. Android must not need a special alarm permission.
6. The running notification shows exercise, set and planned values in the new wording.
7. The old screens keep working.
8. The database gives a started workout its cover (D1), but the object in memory does not have it. Read the workout back after saving it.

**Tests:** extend the existing session tests. Log quickly twice, log and correct at the same time, swap with and without logged sets, remove and undo, last set of the last exercise, close and reopen in the middle of a rest and of cardio, finish at the time of the last set, preview without logged sets, discard.

### D6: All other stores

**Owns:** `lib/data/` except the files of D5.

1. `ProfileStore`, `ExerciseStore`, `PlanStore`, `HistoryStore`, `BackupStore` on the existing services, and `InsightsReader` on the functions of D2 to D4. `realStores()` builds `AppStores`.
2. Mapping of muscles and equipment (MU1, MU2) in one file, with a test that covers all 26 groups and all 310 bundled exercises.
3. Undo restores exactly the same rows, including order and folder.
4. `InsightsReader` computes when asked and keeps results until its sources change.
5. History keeps names and muscles of deleted exercises.
6. Ready-made workouts as data: 7 workouts with exercises of the bundled list, checked by a test. Sets and reps as in the usual versions of these plans, weight 0.
7. `createWorkoutTemplate` returns a template without the cover that the database gave it (D1). Read it back. Save the profile with `copyWith`, so that no setting is lost.
8. If a service lacks something, add it there with a test. Do not go around the service to the database.
9. The muscle mapping exists already: `lib/data/exercise_mapping.dart` (D5). Reuse it and `pastWorkoutOf` from `session_mapping.dart`.
10. Give `RunningSessionStore` the function `saveBodyWeight` of the profile store. Without it, finishing adds a second entry on a day that already has one.
11. Keep `lastDone` of a plan correct after a workout is deleted or restored.

**Tests:** each store against the real test database (`test/helpers/test_database.dart`). The sample history written into the database gives the same insights as the pure functions.

**From D3:** pass `exercise` to `exerciseReport`, an exercise that was never done needs it. Remove the simpler calculations in `lib/dev/sample_strength.dart` and `sample_overview.dart` and let the sample stores use the real ones.

---

## 6. Component packages

Each owns its files in `lib/ui/`, the matching gallery file and tests. In the gallery every component is shown in all states, at 100% and 200% text. All of them have to work with `ZMotion.calm`.

### C1: Controls

**Owns:** `lib/ui/controls.dart`. **Rules:** BT1 to BT8, CH1 to CH5, CO5, TY8.
**References:** `plan-sets`, `profile`, `strength`, `exercise-picker`, `exercise-own`.

Test: holding a stepper repeats and stops at the end of the range. A chip outside the view scrolls in. Semantics report selected, on, off and disabled.

### C2: Surfaces

**Owns:** `lib/ui/surfaces.dart`. **Rules:** HD1, HD2, SH1 to SH4, NT1 to NT5, RW1 to RW3, SZ2 to SZ4, TY4, TY7.
**References:** `profile`, `plan`, `finish`, `past-workout--menu`, `past-workout--delete`, `insights-7d`.

Test: closing a sheet in all four ways. Keyboard open in a sheet with a field. A second sheet replaces the first. A new note replaces the old one, and its Undo works after the page was left.

### C3: Muscle figure

**Owns:** `lib/ui/figure.dart`, `lib/ui/figure_paths.dart`. **Rules:** FG1 to FG4.
**References:** `volume-7d`, `volume-7d--back-view`, `strength`, `exercise-info`, `exercise-own`, `body.json`.

1. Turn `body.json` into Dart constants with a small script in `scripts/`, so that nothing is parsed while running.
2. Paint order `behind`, `body`, `detail`, `muscles`, `hair`, `ponytail`; `behind` has the colour of the ponytail. All paths are whole, nothing is mirrored, nothing is stroked. Colours for light and dark are in the file and in DESIGN.md. Paths are built once.
3. The figure in the reference pictures is an older drawing. Compare its place, size and muscle colours with the pictures, its shape with `body.json`.
4. Tapping: exact shape first, then the nearest within 11 px. Turning front to back in 300 ms.

Test: a tap in the middle of every muscle, on both figures and sides, returns that muscle. A tap on forearm or head returns nothing.

### C4: Covers

**Owns:** `lib/ui/cover.dart`, `lib/ui/cover_paths.dart`. **Rules:** CV1 to CV3, chapter 8.
**References:** `plan-cover` and its states, `finish`, `covers.json`, `plan.html`.

1. Port `cover` one to one, keep the numbers.
2. Paint on one canvas, kept as a picture per size, so that lists and calendars scroll smoothly.
3. `visibleSets` and `CoverBuildAnimation`: tiles, arcs, hills or petals appear in the order of the sets.

Test: all 49 cases of `covers.json`, including the ghost cover. Animation: skip by tapping, reduced motion, 1 set and 40 sets.

### C5: Training controls

**Owns:** `lib/ui/training.dart` (may be split into several files that it exports). **Rules:** UN2, UN3, AX3, MO4, chapter 9.1.
**References:** `workout` with all states, `workout-cardio`, `finish--edit-time`, `body-weight`, `home`.

1. The number fields of a set: values of the prototype, 48 px per step, flick with friction, snaps, ends at the minimum. Must feel right at 120 Hz. This is the most used control of the app.
2. The weight pickers and `BarbellView` with plate sizes of `base()` in `workout.html`. A plate drops in from outside.
3. `ZRuler`, `TickDial`.

Test: dragging by 1, 2.4 and 10 steps, a flick past the minimum, a tap on the neighbours, screen reader up and down. Plates for 20, 22.5, 62.5, 137.5 and 260 kg, for 45 and 135 lb, for 21 kg.

### C6: Charts, calendar, medals

**Owns:** `lib/ui/charts.dart` (may be split). **Rules:** GR1 to GR6, BT6, HI3.
**References:** `volume-7d`, `insights-4w`, `insights-6m`, `strength--split`, `exercise-progress`, `home`, `home-calendar`, `history`, `achievements`, `finish`.

Painted directly, without `fl_chart`. The medal is a flat disc with rings and light as drawn, `turn` narrows it and shows its edge.

Test: one value, all equal, 0, usual band above the highest bar, 18 bars on 320 wide, months with 4 to 6 weeks, a week starting on Monday in every region setting.

### C7: Icons and navigation

**Owns:** `lib/ui/icons.dart`, `lib/ui/navigation.dart`. **Rules:** HD3, HD4, chapter 9.10, AX4.
**References:** `icons.json`, `home`, `running-home`, `running-home-rest-over`, `insights-7d--timeframe-open`.

Test: every icon of `icons.json` exists. Tab bar with safe areas of 0, 24 and 34. The timeframe circle closes with an outside tap and the back gesture.

---

## 7. Screen packages

Each owns `lib/features/<folder>/`, `test/visual/scenes/<folder>.dart` and its tests. Build against `SampleStores`. Read the chapter of DESIGN.md named with the package, it says what the pictures do not show. States not named there are taken from the reference pictures with the same prefix.

### S1: Running workout

**Folder:** `running/`. **Design:** 9.1, UN1 to UN4, CH5. **References:** `workout*` (all), `workout-cardio*`.

1. Page with rail, open exercise, header with cover, clock and Finish.
2. Set rows: logged, open, current, being corrected. Rest between them.
3. Sheets: weight, reps, options, add exercise, finish early, discard, time.
4. Cardio panel.
5. Scrolling: when another exercise opens, the one before it stays visible.
6. Keep the screen on while the page is open. If that needs a package, name it in the pull request first.

Test: log a whole workout with one tap per set. Correct set 1 while set 3 is open. Remove the only exercise. Add one to an empty workout. Swap in the middle. The rest ends while a sheet is open.

### S2: Finish

**Folder:** `finish/`. **Design:** 9.2. **References:** `finish*` (all).

Opening animation, summary, New best, This week, changes, mood and note, body weight, Done. Back loses nothing. The animation runs once only, not again after a sheet or rotation of the phone.

Test: first workout, short workout, several new bests, goal reached and passed, cardio only, tap during the animation, Done tapped twice saves once.

> **Phone check after S1 and S2.** Run the sample app on a real iPhone and an Android phone and log a workout with it, one-handed. Wheel, rest and finish animation have to feel right before the other screens copy them. Changes go back to C5, S1 and S2.

**From C6:** `ZCalendar`, `DotMonths`, `ZBars` and `ZLine` draw their own names of days and months, the page adds none. `GoalDiscs` drops the new disc in with `landing`.

### S3: Workouts tab

**Folder:** `workouts/`. **Design:** 9.3. **References:** `workouts*`, `workouts-folder*`.

Stack with one open card, sliding under each other (`pile`), folder pockets, create sheet, folder sheet, two tiles at the bottom.

Test: no workouts, one, twenty. Long names. Folder with 0 and 10 workouts. Remove a folder and undo. Reduced motion.

### S4: Workout page

**Folder:** `plan/`. **Design:** 9.4, CV4. **References:** `plan*` (all).

Name, cover card, exercises with handles, exercise sheet with both modes, cover sheet, menu, folder choice, delete with undo.

Test: leave a new workout empty, with a name only, with exercises only. Switch both modes back and forth. Order by dragging and by screen reader. Duplicate. 1 and 30 exercises.

**From S1:** the steps of rule UN2 are in `lib/domain/weight_step.dart`. S12 needs them too.

**Level:** cardio with `ExerciseInfo.logsLevel` off has a time only. S4, S11 and S12 hide the level and store 0.

### S5: Exercise picker, library, info

**Folder:** `exercises/`. **Design:** 9.5. **References:** `exercise-picker*`, `exercise-picker-none`, `exercise-info`, `workouts--exercises`.

310 exercises and more have to scroll and filter without a pause. Single choice for swapping.

Test: search with a typing mistake, all three filters together, nothing found, add and take out, own exercise with edit and delete, exercise without a muscle.

### S6: Own exercise

**Folder:** `own_exercise/`. **Design:** 9.5, FG3. **References:** `exercise-own*`.

Behaviour of class `Own` in the prototype, including hints. Picture from camera or library only if the packages already in the app can do it, otherwise leave the row out and say so.

Test: all button texts in their order, main muscle tapped again, main chosen that was a helper, cardio hides the figure, editing an existing one.

### S7: Home

**Folder:** `home/`. **Design:** 9.6, 7.6. **References:** `home*` (all), `running-home`.

Test: variants `empty`, `firstDay`, `firstWeek`, `full`, `running`. Name of 1 and of 30 letters. Ten workouts. Calendar opens in place and scrolls into view. Two workouts on one day.

**From C6:** the medal is `Medal(size: 100, valueSize: 36)`. Give `DotMonths` the start times of the workouts, so that two on one day count twice. Covers in the calendar are 42.

### S8: Insights overview

**Folder:** `insights/`. **Design:** 9.7, GR6, VO7. **References:** `insights-*` (all).

Three layouts plus `empty` and `firstWeek`. All cards open their page. Cards move in after a new timeframe.

Test: all timeframes with all variants, no workouts in the last 7 days, no body weight, less than usual with 0, 1, 2 and 5 muscles.

**From D3:** the "+2.5 kg" of the last 7 days is not in `StrengthReport`. It comes from the sessions of `exerciseReport`.

**From C7:** `ZTimeframeButton` is the `trailing` of the header and hides the title itself while it is open.

**From C6:** the stacked weekly dots of the workouts card over 6 months (`insights-6m`) and the ruler of the body weight card are not components yet. S8 builds the dots, the ruler is `ZRuler` or a small drawing of its own. Give the small strength line only the points of the timeframe.

### S9: Strength and exercise progress

**Folder:** `strength/`. **Design:** 9.7, 7.4. **References:** `strength*`, `exercise-progress*`.

Test: muscle passed by the route, split with 1 and 12 exercises, a loss instead of a gain, exercise with one workout, bodyweight exercise, a timeframe without a workout.

### S10: Volume

**Folder:** `volume/`. **Design:** 9.7, 7.3. **References:** `volume-*` (all).

Test: filter, turn, clear. Drag to the oldest block. Unit kg with lb setting. No comparison yet. Changing the timeframe clears the chosen block and keeps the muscle.

**From C1:** the round "Show the back" button needs its own fill. Build it with `ZTap` as part of the figure (C3), S5, S6 and S9 use it too.

### S11: Body weight

**Folder:** `body_weight/`. **Design:** 9.7. **References:** `body-weight`.

Test: no entry, one, 500. Saving twice on one day. lb. Range limits.

**From C1 and C5:** the round, half see-through minus and plus beside the ruler need their own fill, `ZIconButton` has none for it. Build them with `ZTap`.

### S12: History

**Folder:** `history/`. **Design:** 9.8. **References:** `history*`, `past-workout*`.

Test: two workouts on one day, across the new year, three years of history scroll smoothly. Correct sets, add and remove one. Delete and undo from History, Home and Insights. Repeat while another workout is running. A deleted exercise and a deleted plan.

### S13: Profile and backup

**Folder:** `profile/`. **Design:** 9.9. **References:** `profile*`.

Test: all sheets, every result of `BackupResult`, unit change updates open pages. The debug settings stay reachable in debug builds.

**From C1:** the number circles of the weekly goal (46) are not a component. Build them with `ZTap`.

### S14: First start and achievements

**Folders:** `first_start/`, `achievements/`. **Design:** 9.9, HI3. **References:** `start-*`, `achievements*`.

Test: whole path with and without skipping, back keeps entries, name of spaces only is refused, restore from the first page. Achievements with nothing, one record, everything reached. Turning the medal by dragging and by screen reader.

**From D3:** the report returns every new best. The page shows the first one of each of the latest three workouts.

**From C6:** the medal to turn is `Medal(size: 208, turn: -28, turnable: true)`.

### S15: Tabs, running bar, open workout

**Owns instead of a feature folder:** `lib/app/app_shell.dart`, `lib/app/start_workout.dart`, `test/visual/scenes/shell.dart`. **Design:** 9.10, HD4, SZ4. **References:** `running-*` (all).

Tabs that keep their scroll position, the bar, the sheet for reopening, and `startWorkout`, the one entry for starting that all screens use (F2 creates it as a shell that starts at once). It handles the case that another workout is running.

Test: start while another one runs with all three answers. Reopen after 59 and 61 minutes, with and without logged sets. System back from each tab.

**From C2 and C7:** the bars already sit in a `ZNoteFloor`. Pass the running bar its cover with `ring: true`, plus `rest`, `restShare`, `restOver` and `elapsed`. "Go" gives way to the workout time after 10 s. The bar slides 24 over the page, so that the page shows behind its round corners.

**From the first try-out:** the page scrolls through under the bar and is visible beside its corners. The workout comes up from the bar on a tap and goes back down into it when it is minimised, by the arrow, the back gesture and by dragging it down. The same when a workout starts. With reduced motion it only fades.

**From S7:** a tap on the selected tab scrolls its page to the top.

---

## 8. Wave 2 and later

### I1: Connect and switch

**Owns:** `lib/main.dart`, `lib/app/`, `lib/services/app_startup_service.dart`.

1. `main.dart` starts the new shell with `realStores()`. First start is shown when there is no profile.
2. Existing users keep everything and do not see the first start.
3. Lock to light and remove the old theme setting from view. Portrait and the light start screen are already set in the platform files by N1. Set the `MaterialApp` title to Zenith.
   After startup call `await store.load()` of `RunningSessionStore`. It restores the running workout and clears an old rest notification.
4. A failed start shows what happened with "Try again", never a white page.
5. End-to-end tests with the real database: first start → ready-made plan → workout → finish → Home and Insights show it. Restore a backup of version 18 → everything is there.
6. All pictures once more with real stores.
7. Pictures of own exercises: the picker returns a temporary file. Copy it to the documents folder and store the file name only, because the path of that folder changes with an update on iPhone. `Exercise.image` of older data can hold a JSON list; the first readable picture is shown.

### I2: Remove the old app

**Owns:** everything that is only used by the old screens.

- `lib/screens/`, `lib/widgets/`, `lib/theme/app_theme.dart`, `lib/services/insights/`, `lib/services/insights_service.dart`, `lib/services/workout_muscle_activation_service.dart`, `lib/constants/`, `lib/utils/` as far as unused, their tests and assets.
- **Check first, then delete:** anything still used by `lib/data/` stays. The 3D viewer code stays for L1 in a branch or tag that is named in the pull request, the current models are removed.
- Packages that are no longer used: probably `fl_chart`, `confetti`, `pull_down_button`, `flutter_3d_controller`, `flutter_inappwebview`, `cupertino_ui`, `cupertino_icons`. Then the bridge in `main.dart`, the `INTERNET` permission, `usesCleartextTraffic` and the network security config, if nothing needs them.
- Database version 21 without `birthdate`, `gender`, `theme`, `iconCodePoint`, `colorValue` and `parentFolderId`. Earned achievements stay stored. Same tests as D1.
- `.ci-base`, the old picture tool, exceptions in the check scripts. `README.md` and `.github/copilot-instructions.md` describe the new structure.

Several pull requests are fine: screens, services, packages, database.

### I3: Phones, accessibility, speed

- Android cold start in light and dark system mode: start screen in page colour, dark icons in the system bars. N1 could only check this on iOS.
- The upgrade to the new database with a copy of real data: restore a backup from the current app and compare the number of workouts, templates and history entries.
- One small and one large iPhone, one Android with gestures and one with buttons. A whole workout on each, with VoiceOver and TalkBack for S1, S4 and S2.
- "Rest is over": app open (only a buzz), in the background, closed, phone locked for longer than the rest. On both systems, with vibration on and off. Never twice. Write down how late Android shows it with the screen off.
- Rest and cardio clock after closing the app and after the phone slept.
- 200% text, bold text, reduced motion, region with a comma as decimal sign, 12-hour clock, change of time zone during a workout.
- Scrolling and wheels without dropped frames in profile mode, with 1,000 workouts. Cold start under 2 s on the slowest phone.
- Findings go to the owner package as a small pull request.
- At the end: merge `redesign` into `main`.

### Later, not part of this plan

Kept up to date in `docs/roadmap.md`.

| | What | Needs first |
|---|---|---|
| **L1** | Real 3D medals with new models in the achievement sheet | New models |
| **L2** | Dark mode: a second `ZColors` and `ZArt`, "Appearance" in Profile. Built, see chapter 2 of `DESIGN.md` | – |
| **L3** | Pictures for the bundled exercises | A source with a clear licence |
| **L4** | Rest timer on the lock screen (Live Activity, Android notification) | Result of D5, point 5 |

---

## 9. Decisions for Manuel

| # | Question | Suggestion | Blocks |
|---|---|---|---|
| R1 | May every package get its own folder (git worktree)? Without that only one package at a time can run on this Mac | Yes, four at most | Working in parallel |
| R2 | Every commit builds the app and runs all tests today, and so does every push. May the commit hook on `redesign` do only format, analysis and policy? The push hook and CI stay complete | Yes | Nothing, but it makes every package faster |
| R3 | Which pull requests do you approve yourself? | F2, all S and I packages. The others are merged when the checks pass | First merge |
| R4 | The exercise texts were taken from strengthlog.com. May they be used in a published app? | Clarify or write new ones | Release, not the redesign |
| R5 | The app ids are still `com.example…`. Stores refuse that, and changing it makes phones treat it as a different app | Choose the id before the first release, move your own data with a backup | Release, not the redesign |
