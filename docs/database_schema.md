# Database Schema Visualization

This document outlines the database schema for the Zenith fitness application, derived from the Dart models located in `lib/models/`. The schema is presented in a way that can be visualized using Mermaid.js.

## Entity-Relationship Diagram (ERD)

```mermaid
erDiagram
    UserData ||--o{ WeightEntry : "has"
    WorkoutFolder ||--o{ WorkoutTemplate : "contains"
    WorkoutTemplate ||--o{ Workout : "instantiates"
    WorkoutTemplate ||--o{ WorkoutExercise : "defines"
    Workout ||--o{ WorkoutExercise : "performs"
    Workout ||--o{ WorkoutAchievement : "earns"
    WorkoutExercise ||--o{ WorkoutSet : "has"
    Exercise ||--o{ WorkoutExercise : "is used in"
    Workout ||--o{ ExerciseSwitch : "notes"
    MuscleGroup ||--o{ Exercise : "is primary for"
    MuscleGroup ||--o{ Exercise : "is secondary for"
    Gym ||--o{ GymMachine : "differs in"
    Exercise ||--o{ GymMachine : "is switched in"

    UserData {
        String id PK
        String name
        String units
        DateTime createdAt
        String figure
        int weeklyGoal
        int restSeconds
        bool vibrate
        bool restTimer
        String plateColours
    }

    Gym {
        String id PK
        String name
        int orderIndex
        String platesOffKg
        String platesOffLb
        String dumbbellsKg
        String dumbbellsLb
        int highestLevel
    }

    GymMachine {
        String gymId PK
        String exerciseSlug PK
        bool loadsPlates
    }

    WeightEntry {
        String id PK
        String userDataId FK
        DateTime timestamp
        double value
    }

    WorkoutFolder {
        String id PK
        String name
        int depth
        int orderIndex
    }

    WorkoutTemplate {
        String id PK
        String name
        String description
        String folderId FK
        String notes
        String lastUsed
        int orderIndex
        String coverStyle
        String coverColor
    }

    Workout {
        String id PK
        String templateId FK
        String name
        String notes
        DateTime startedAt
        DateTime completedAt
        int status
        String coverStyle
        String coverColor
    }

    WorkoutExercise {
        String id PK
        String workoutTemplateId FK
        String workoutId FK
        String exerciseSlug FK
        String notes
        int orderIndex
        String weightWay
        int topReps
    }

    WorkoutSet {
        String id PK
        String workoutExerciseId FK
        int setIndex
        int targetReps
        double targetWeight
        int targetRestSeconds
        int actualReps
        double actualWeight
        bool isCompleted
        String kind
        int startReps
        double startWeight
    }

    WorkoutAchievement {
        String id PK
        String workoutId FK
        String ruleId
        String type
        String title
        String reason
        DateTime earnedAt
        String metricsJson
    }

    Exercise {
        String slug PK
        String name
        String primaryMuscleGroup FK
        List secondaryMuscleGroups FK
        List instructions
        String equipment
        String image
        String animation
        bool isBodyWeightExercise
    }

    MuscleGroup {
        String name PK
    }
```

## Table Definitions

### `UserData`
Stores user-specific profile information and preferences.

| Column Name | Data Type | Constraints | Description |
| :--- | :--- | :--- | :--- |
| `id` | String | Primary Key | Unique identifier for the user. (Implicit from `UserData` model, typically a UUID). |
| `name` | String | Not Null | The user's name. |
| `units` | String | Not Null, Default: 'metric' | The user's preferred unit system ('metric' or 'imperial'). |
| `createdAt` | DateTime | Not Null | Timestamp when the user data was created. |
| `figure` | String | Not Null, Default: 'female' | Body shown in muscle figures ('female' or 'male'). |
| `weeklyGoal` | int | Not Null, Default: 3 | Workouts per week. |
| `restSeconds` | int | Not Null, Default: 120 | Default rest between sets. |
| `vibrate` | bool | Not Null, Default: true | Vibrate when a rest ends. |
| `restTimer` | bool | Not Null, Default: true | Whether a rest starts after a logged set. |
| `plateColours` | String | Not Null, Default: 'zenith' | 'zenith', 'competition' or 'iron'. |

The columns `platesOffKg`, `platesOffLb`, `dumbbellsKg` and `dumbbellsLb` may still be in the table. Since version 30 nobody reads or writes them: they are in `Gym`.

### `Gym`
What there is to train with in a gym. There is exactly one row, with the id `main` on every phone. Several gyms can come later without another move.

| Column Name | Data Type | Constraints | Description |
| :--- | :--- | :--- | :--- |
| `id` | String | Primary Key | `main`. |
| `name` | String | Not Null, Default: '' | Empty for now. |
| `orderIndex` | int | Not Null, Default: 0 | The first gym is the one in use. |
| `platesOffKg` | String | Not Null, Default: '15' | Plate sizes in kg that are switched off, separated by commas. |
| `platesOffLb` | String | Not Null, Default: '' | The same for lb. |
| `dumbbellsKg` | String | Not Null, Default: '' | The dumbbells of the gym in kg, separated by commas: step up to 10, step above it, heaviest one, then the odd sizes. Empty for the usual ones. |
| `dumbbellsLb` | String | Not Null, Default: '' | The same for lb, where the larger step begins at 25. |
| `highestLevel` | int | Not Null, Default: 20 | The highest level of the cardio machines, 5 to 40. Added in version 31. |

### `GymMachine`
Whether a machine takes plates in a gym, only where that differs from the usual. The usual is on for the bundled `BundledExercises.plateMachines` and off for all others, own exercises included (`GymDao`). Rows go with their gym or exercise. Foreign keys are off, so whoever deletes one deletes them (only taking back an added backup deletes exercises).

| Column Name | Data Type | Constraints | Description |
| :--- | :--- | :--- | :--- |
| `gymId` | String | Primary Key, Foreign Key (Gym.id) | The gym. |
| `exerciseSlug` | String | Primary Key, Foreign Key (Exercise.slug) | The exercise. |
| `loadsPlates` | bool | Not Null | The switch. |

### `WeightEntry`
Stores a history of the user's weight entries. Linked to `UserData`.

| Column Name | Data Type | Constraints | Description |
| :--- | :--- | :--- | :--- |
| `id` | String | Primary Key | Unique identifier for the weight entry. (Implicit, typically a UUID). |
| `userDataId` | String | Foreign Key (UserData.id) | Links to the user this entry belongs to. |
| `timestamp` | DateTime | Not Null | Timestamp of when the weight was recorded. |
| `value` | double | Not Null | The weight value. |

### `WorkoutFolder`
Organizes workout templates into folders.

| Column Name | Data Type | Constraints | Description |
| :--- | :--- | :--- | :--- |
| `id` | String | Primary Key | Unique identifier for the folder. |
| `name` | String | Not Null | The name of the folder. |
| `depth` | int | Not Null, Default: 0 | Always 0, folders are one level deep. Not read. |
| `orderIndex` | int | Nullable | The order index for sorting folders. |

### `WorkoutTemplate`
Represents a reusable workout template that users create to define their workout structure.

| Column Name | Data Type | Constraints | Description |
| :--- | :--- | :--- | :--- |
| `id` | String | Primary Key | Unique identifier for the workout template. |
| `name` | String | Not Null | The name of the workout template. |
| `description` | String | Nullable | A brief description of the workout template. |
| `folderId` | String | Foreign Key (WorkoutFolder.id) | Links to the folder containing this template. |
| `notes` | String | Nullable | Additional notes for the workout template. |
| `lastUsed` | String | Nullable | ISO8601 timestamp of when the template was last used to start a workout. |
| `orderIndex` | int | Nullable | The order index for sorting templates within a folder. |
| `coverStyle` | String | Nullable | 'mosaic', 'rings', 'horizon', 'bloom', 'thread' or 'braid'. |
| `coverColor` | String | Nullable | 'orange', 'peach', 'steel', 'night' or 'white'. |

### `Workout`
Represents an actual workout session (either in-progress or completed) that was started from a template.

| Column Name | Data Type | Constraints | Description |
| :--- | :--- | :--- | :--- |
| `id` | String | Primary Key | Unique identifier for the workout session. |
| `templateId` | String | Nullable | Id of the template this workout was started from. Not declared as a foreign key. |
| `name` | String | Not Null | The name of the workout (copied from template, but can be modified). |
| `notes` | String | Nullable | Session-specific notes for this workout instance. |
| `startedAt` | DateTime | Not Null | Timestamp when the workout session started. |
| `completedAt` | DateTime | Nullable | Timestamp when the workout session was completed (null if in-progress). |
| `status` | int | Not Null | The status of the workout (0: template, 1: inProgress, 2: completed). Maps to the `WorkoutStatus` enum. |
| `coverStyle` | String | Nullable | The cover the workout was started with, as in `WorkoutTemplate`. |
| `coverColor` | String | Nullable | The colour of that cover. |

### `WorkoutExercise`
Represents an exercise within a workout. Can belong to either a template (for defining structure) or a workout session (for tracking performance).

| Column Name | Data Type | Constraints | Description |
| :--- | :--- | :--- | :--- |
| `id` | String | Primary Key | Unique identifier for the workout exercise entry. |
| `workoutTemplateId` | String | Foreign Key (WorkoutTemplate.id), Nullable | Links to the template if this is a template exercise. |
| `workoutId` | String | Foreign Key (Workout.id), Nullable | Links to the workout session if this is a session exercise. |
| `exerciseSlug` | String | Foreign Key (Exercise.slug) | The slug of the exercise being performed. |
| `notes` | String | Nullable | Specific notes for this exercise within the workout. |
| `orderIndex` | int | Nullable | The order index for sorting exercises within a workout. |
| `weightWay` | String | Not Null, Default: 'last' | How the weight of a plan goes on: `last`, `climbs` or `fixed` (DESIGN 9.4). Anything else is read as `last`. A workout carries the one of its plan. |
| `topReps` | int | Nullable | The upper number of reps of an exercise that climbs. The lower one is `targetReps` of its sets. |

**Note**: Either `workoutTemplateId` or `workoutId` must be set, but not both. This allows the same table to store both template exercises and session exercises.

### `WorkoutSet`
Represents a set of an exercise within a `WorkoutExercise`. Contains both target (from template) and actual (logged during session) values.

| Column Name | Data Type | Constraints | Description |
| :--- | :--- | :--- | :--- |
| `id` | String | Primary Key | Unique identifier for the set. |
| `workoutExerciseId` | String | Foreign Key (WorkoutExercise.id) | Links to the specific workout exercise this set belongs to. |
| `setIndex` | int | Not Null | The index of the set within the exercise (e.g., 1st set, 2nd set). |
| `targetReps` | int | Nullable | Target number of repetitions for the set (from template). |
| `targetWeight` | double | Nullable | Target weight for the set (from template). |
| `targetRestSeconds` | int | Nullable | Target rest time in seconds after the set. |
| `actualReps` | int | Nullable | Actual number of repetitions performed (logged during session). |
| `actualWeight` | double | Nullable | Actual weight used (logged during session). |
| `isCompleted` | bool | Not Null, Default: false | Flag indicating if the set has been completed. |
| `kind` | String | Not Null, Default: 'normal' | `warmUp`, `normal` or `windDown` (DESIGN ST11). Cardio is always `normal`. Anything else is read as `normal`. |
| `startReps` | int | Nullable | In a workout: the reps the set starts with where they come from last time, else empty and `targetReps` counts. |
| `startWeight` | double | Nullable | The same for the weight. `targetReps` stays what "Goal" names. |

### `WorkoutAchievement`
Stores immutable achievement snapshots earned by a completed workout.

| Column Name | Data Type | Constraints | Description |
| :--- | :--- | :--- | :--- |
| `id` | String | Primary Key | Unique identifier for the earned achievement. |
| `workoutId` | String | Foreign Key (Workout.id) | The completed workout that earned the achievement. |
| `ruleId` | String | Not Null | Identifier of the rule that awarded this achievement. |
| `type` | String | Not Null | App-level achievement type used for visuals. |
| `title` | String | Not Null | Snapshot of the display title at award time. |
| `reason` | String | Not Null | Human-readable explanation of why it was awarded. |
| `earnedAt` | DateTime | Not Null | Timestamp when the achievement was awarded. |
| `metricsJson` | String | Not Null | JSON snapshot of relevant workout and comparison metrics. |

### `ExerciseSwitch`
The exercises that were switched out in workouts. The order of what replaces an exercise learns from it. It is part of the database, so backups and "Clear all" include it.

| Column Name | Data Type | Constraints | Description |
| :--- | :--- | :--- | :--- |
| `id` | Integer | Primary Key, Autoincrement | Also the order of the switches. |
| `workoutId` | String | Not Null | The workout it was made in (`Workout.id`, not declared as a foreign key). The rows go when that workout is discarded, and stay when a finished one is deleted. |
| `fromSlug` | String | Not Null | The exercise that was switched out. |
| `toSlug` | String | Not Null | The exercise that took its place. |
| `switchedAt` | DateTime | Not Null | When. |

In one workout two switches in a row are one row from the first to the last exercise, and switching back removes it. If sets of the exercise in between were logged, both switches stay.

### `Exercise`
A catalog of available exercises.

| Column Name | Data Type | Constraints | Description |
| :--- | :--- | :--- | :--- |
| `slug` | String | Primary Key | Unique identifier for the exercise (e.g., 'bench-press'). |
| `name` | String | Not Null | The common name of the exercise. |
| `primaryMuscleGroup` | String | Foreign Key (MuscleGroup.name) | The primary muscle group targeted by the exercise. |
| `secondaryMuscleGroups`| List (String) | Foreign Key (MuscleGroup.name) | A list of secondary muscle groups involved. (Stored as a serialized list, e.g., JSON string, in a typical DB). |
| `instructions` | List (String) | Nullable | A list of instructions for performing the exercise. (Stored as a serialized list). |
| `equipment` | String | Not Null | Required equipment to perform the exercise. Examples include: 'Barbell', 'Dumbbell', 'Machine', 'Cable', 'Kettlebell', 'None'. Stored as a plain string. |
| `image` | String | Nullable | Picture of an own exercise: the name of a file in `exercise_pictures/` in the documents folder. Older data can hold an absolute path or a JSON list of paths. |
| `animation` | String | Nullable | Path or URL to an animation demonstrating the exercise. |
| `isBodyWeightExercise`| bool | Not Null, Default: false | Flag indicating if the exercise is a bodyweight exercise (no weight needed). |

The column `loadsPlates` may still be in the table. Since version 30 nobody reads or writes it: see `GymMachine`.

#### Exercise Import Mapping Notes

- Source (TOML) fields:
  - `equipment`: String, required
  - `bodyweight`: bool
- Database mapping:
  - `equipment` → `Exercise.equipment` (String)
  - `bodyweight` → `Exercise.isBodyWeightExercise` (bool)
- Semantics:
  - If `isBodyWeightExercise` is true, sets in the UI should not require or display external weight loading by default.
  - `equipment` is informational (used for filtering, display, and guidance); no FK is enforced.

### `MuscleGroup`
A lookup table for muscle groups.

| Column Name | Data Type | Constraints | Description |
| :--- | :--- | :--- | :--- |
| `name` | String | Primary Key | The name of the muscle group (e.g., 'Chest', 'Quads'). |

### Tables of the automatic backup

`SyncPart`, `SyncShown`, `SyncFile`, `SyncLoss` and `SyncValue` (`lib/services/sync/sync_store.dart`) are not part of a schema version. They are made when a person sets the automatic backup up, removed with "Forget where it was", and never in a backup. A new table or column of the app has to be named in `sync_schema.dart`, or a test fails. See [sync.md](sync.md).

## Relationships

1.  **UserData to WeightEntry**: One-to-Many.
    *   A single `UserData` record can have multiple `WeightEntry` records.
    *   Each `WeightEntry` belongs to one `UserData` record via `userDataId`.

2.  **WorkoutFolder to WorkoutTemplate**: One-to-Many.
    *   A `WorkoutFolder` can contain multiple `WorkoutTemplate` records.
    *   A `WorkoutTemplate` can optionally belong to one `WorkoutFolder` via the `folderId` foreign key.
    *   **Implementation Note**: Each `WorkoutTemplate` holds a reference (`folderId`) to the `WorkoutFolder` it belongs to. To find all templates in a folder, query the `WorkoutTemplate` table for records matching the folder's `id`.

3.  **WorkoutTemplate to Workout**: One-to-Many.
    *   A `WorkoutTemplate` can be used to start multiple `Workout` sessions.
    *   Each `Workout` session is linked to exactly one `WorkoutTemplate` via `templateId`.
    *   This allows users to reuse templates and track the history of workouts performed from each template.

4.  **WorkoutTemplate to WorkoutExercise**: One-to-Many.
    *   A `WorkoutTemplate` defines multiple `WorkoutExercise` records that form the template structure.
    *   Template exercises have `workoutTemplateId` set and `workoutId` as null.

5.  **Workout to WorkoutExercise**: One-to-Many.
    *   A `Workout` session performs multiple `WorkoutExercise` records.
    *   Session exercises have `workoutId` set and `workoutTemplateId` as null.
    *   When a workout is started from a template, the template's exercises are copied to create session exercises.

6.  **WorkoutExercise to WorkoutSet**: One-to-Many.
    *   A `WorkoutExercise` can have multiple `WorkoutSet` records.
    *   Each `WorkoutSet` belongs to one `WorkoutExercise` via `workoutExerciseId`.

7.  **Workout to WorkoutAchievement**: One-to-Many.
    *   A completed `Workout` can earn multiple `WorkoutAchievement` records.
    *   Achievement rows are snapshots; later rule edits do not rewrite old awards.

8.  **Exercise to WorkoutExercise**: One-to-Many.
    *   An `Exercise` (defined by its `slug`) can be used in many `WorkoutExercise` records across different templates and sessions.
    *   Each `WorkoutExercise` references one `Exercise` via `exerciseSlug`.

8.  **MuscleGroup to Exercise**:
    *   **Primary Muscle Group**: Many-to-One.
        *   Many `Exercise` records can have the same `primaryMuscleGroup`.
        *   Each `Exercise` has one `primaryMuscleGroup` (referenced by `name`).
    *   **Secondary Muscle Groups**: Many-to-Many.
        *   An `Exercise` can have multiple `secondaryMuscleGroups`.
        *   A `MuscleGroup` can be a secondary group for many `Exercise` records.

## Workflow

1. **Creating a Template**: User creates a `WorkoutTemplate` with associated `WorkoutExercise` records and `WorkoutSet` records that define target values.

2. **Starting a Workout**: When a user starts a workout from a template:
   - A new `Workout` record is created with `status = inProgress` and `templateId` linking to the template
   - The template's `WorkoutExercise` records are copied to create session-specific exercises
   - The template's `WorkoutSet` records are copied with target values preserved

3. **During Workout**: User logs actual performance by updating `actualReps`, `actualWeight`, and `isCompleted` in the session's `WorkoutSet` records.

4. **Completing a Workout**: When finished, the `Workout` record is updated with `status = completed` and `completedAt` timestamp.

## Notes

*   **Primary Keys**: Most tables use a String `id` as the primary key, typically a UUID. `Exercise` uses `slug` and `MuscleGroup` uses `name` as natural primary keys.
*   **Foreign Keys**: They are declared but switched off (`PRAGMA foreign_keys = OFF`), so nothing cascades. The DAOs delete child rows themselves, in the same transaction as the parent, for example `WorkoutDao.deleteWorkout`. Use these instead of deleting a row directly.
*   **Data Types**: Data types are mapped from Dart types to common SQL-like types. Actual implementation might vary depending on the database system used.
    *   `DateTime` in Dart typically maps to `TEXT` (ISO8601 string), `INTEGER` (Unix timestamp), or a native `DATETIME` type.
    *   `bool` in Dart maps to `INTEGER` (0 for false, 1 for true) or a native `BOOLEAN` type.
    *   `List` types in Dart are typically serialized to a string format (e.g., JSON) for storage.
*   **Nullable Fields**: Columns that can be null are marked as "Nullable".
*   **Enums**: The `WorkoutStatus` enum is stored as an `int` representing the enum's index.
*   **Separation of Concerns**: The separation of `WorkoutTemplate` from `Workout` provides:
    *   Clear distinction between templates (reusable workout definitions) and sessions (actual workout instances)
    *   Better data organization and query performance
    *   Easier tracking of workout history and template usage
    *   Flexibility to modify session data without affecting the original template

## Adding a backup

A backup can be added to the data on the phone (`lib/services/merge`, `BackupMerge`). It inserts rows and changes none. **A new table or column has to be handled there.** Two tests in `test/services/merge/merge_rows_test.dart` fail until it is named: every table is either in `mergedTables` (added) or in `leftTables` (stays that of the phone), and every column of an added table is in the list of the test. Before adding a column to that list, decide whether it names another row, an exercise or a picture. Then the merge has to follow it: `parentColumns` for rows, `ExerciseMerge.use` for exercises, `MergePlan.pictureColumns` for pictures. `GymMachine` is the one table without an id of its own: its rows are named by their exercise, and come and go with it.

1. The picked file is copied, the copy is checked and upgraded with the normal steps. The picked file is never written.
2. `planMerge` compares both sides. It is pure and gives the rows to insert. The sheet shows the numbers of this plan, and this plan is carried out. If the phone changed since, it is made again.
3. A copy of the database is kept (`.good`), then the pictures are added as new files, then all rows are written in one transaction. Before it counts, the number of rows, rows without a parent and `quick_check` are looked at. Anything wrong takes all of it back. After a killed run the next start removes the pictures that no row shows.

The rules, with the names the tests use:

*   **W1** A workout that is on both sides (same `id`) stays as on the phone. **W2** One that is only in the backup comes with all its rows. **W3** Only finished ones. **W4** An `id` that is taken gets another one, always the same for the same `id` (`otherId`), and the rows below it follow. An `id` that rows without a parent still name counts as taken.
*   **P1** The same `id` is the same template. **P2** So is the same name (without case and spaces around it) with the same exercises in the same order, and `Workout.templateId` follows. **P3** Otherwise both stay. **P4** A ready-made template that was never used or changed makes way for one of the same name. Nothing marks one, so every column has to be what the app writes for it today, and no workout may name it (`untouchedReadyMade`). **P5** Folders are matched by `id`, then by name. Added templates go to the end.
*   **E1** Bundled exercises stay as on the phone. **E2** Own ones are the same with the same name and type. A renamed one is known by a `WorkoutExercise` that both sides have, with the same `id` and `exerciseSlug`. The `slug` alone proves nothing, as different names can give the same one. A `slug` that another exercise has gets a new one, and all rows that name it follow. **E3** `isArchived` stays as on the phone. An archived one that the phone lacks only comes if an added row needs it. **E4** A picture never takes the name of another file.
*   **G1** The `Gym` of the phone stays. An exercise that is added brings its `GymMachine` row of the backup's gym, into the gym of the phone and under the slug it gets. A slug that a left over row names counts as taken. An exercise whose switch was changed since stays when taken back.
*   **B1** One `WeightEntry` for each day without any on the phone. **U1** `UserData` stays. **D1** What was deleted comes back. **I1** Adding the same backup again adds nothing.

Taking it back (`rowsToTakeBack`) deletes the inserted rows by their ids. A workout, template, exercise or body weight that was changed or used since stays whole.

## Version 16

The upgrade to version 16 (`DatabaseRepair`) changes no columns. It repairs what earlier versions left behind:

*   **Oldest databases**: `WorkoutExercise.workoutId` could not be null in databases created before version 4, so templates could not store exercises. The table is rebuilt.
*   **Replaced sessions**: starting a workout did not delete the running one. Replaced sessions without a completed set are deleted. Sessions with completed sets stay.
*   **Orphans**: exercises, sets, achievements and weight entries whose parent is gone are deleted.
*   **Bundled exercises**: the catalog in `assets/gym_exercises_complete.toml` is synchronised with the `Exercise` table (`BundledExercises`). New exercises are added and existing ones updated. Custom exercises are never touched, and an exercise that is already in use keeps its `type`.

To ship a changed catalog to existing users, add a schema version that calls `BundledExercises.sync` again.

## Version 17

All weights (`WorkoutSet.targetWeight`, `WorkoutSet.actualWeight`, `WeightEntry.value` and `totalWeight` in achievement metrics) are stored in kilograms. `UserData.units` only decides how they are shown and typed (`UnitConverter`).

Earlier versions stored the typed number. If the profile is set to `imperial`, the upgrade (`WeightUnitMigration`) converts all stored weights from pounds once. Weights typed before a switch from kg to lbs cannot be told apart and are converted too.

## Version 18

`Exercise.isArchived` marks a custom exercise the user deleted. The row stays, so past workouts and templates keep its name; it is no longer offered for picking (`ExerciseService.exercises` against `ExerciseService.allExercises`). Exercises deleted before this version are gone and cannot be restored.

## Version 19

The upgrade (`RedesignMigration.run`) adds the columns for the redesign.

*   **Profile**: `figure` is 'male' if `gender` is 'male', else 'female'. `weeklyGoal`, `restSeconds` and `vibrate` get their defaults.
*   **One level of folders**: everything in a nested folder moves to the outermost folder above it, listed as before (a folder's own workouts, then those of its subfolders), and the nested folders are removed. A folder whose parent is missing or that is part of a circle counts as outermost and goes to the end of the list. Workouts in a folder that does not exist move to no folder. No workout is deleted. Folders can no longer be created in or moved into another folder.
*   **Covers** (`CoverAssignment`): templates rotate in list order through the styles mosaic, horizon, rings, bloom, thread, braid and the colours orange, peach, steel, night, white. A workout copies its template, or the workout it was started from. The others share one cover per name, continuing the rotation. New templates and workouts follow the same rules when the DAO inserts them. The models leave the two columns out of a write when they are unknown, so an update never erases a cover.

## Version 20

`Exercise.logsLevel` says whether a cardio exercise is logged with a level from 1 to 10 next to the time. It is 1 for every existing exercise and is only changed in the form of an own exercise. Sets that already have a level keep it.

## Version 21

The columns only the old app used are removed: `UserData.birthdate`, `gender` and `theme`, `WorkoutFolder.parentFolderId`, and `iconCodePoint` and `colorValue` of `WorkoutTemplate` and `Workout`. No row is deleted. A workout or template in a folder that does not exist moves to no folder.

SQLite on older Android cannot drop a column, so `RedesignMigration.removeOldColumns` copies each table, creates it again without the columns and copies the rows back with their row ids. Foreign keys are off while the database is opened, so dropping a table changes no other table. The upgrade runs in one transaction: it either finishes or leaves the database as it was.

`Workout.templateId` no longer declares a foreign key. It was declared to refer to a workout but holds the id of a template.

An app of an earlier version cannot open a version 21 database or restore a version 21 backup.

## Version 22

*   **Profile**: `restTimer`, `plateColours`, `platesOffKg` and `platesOffLb` get their defaults.
*   **Exercise**: `loadsPlates` is 1 for the bundled machines in `BundledExercises.plateMachines`, once. A later change of the switch stays. `BundledExercises.sync` does not write the column.
*   **PlanDraft**: not written any more, the workout page stores at once. It stays so that the unsaved changes of earlier versions (also out of a backup) can be stored into their workout at the next start, and is emptied then. It held the unsaved changes of the workout page, one row at most: `planId` (Primary Key), `content` (the plan as JSON, exercises by their slug) and `changedAt`. It refers to no table, because a new workout is not stored yet.

`WorkoutSet.targetWeight` of a running workout stays as planned. The weight that open sets show is worked out from it and the logged sets (`WorkoutExercise.plannedWeightOf`).

## Version 23

*   **Profile**: `dumbbellsKg` and `dumbbellsLb` are added, empty for the usual dumbbells.

## Version 24

*   **ExerciseSwitch** is created, empty. A backup of an earlier version is upgraded in the same way when it is restored.

## Version 25

*   **WorkoutSet**: `kind` is added, `normal` for everything stored before. A backup of an earlier version is upgraded in the same way when it is restored.

## Version 26

*   **WorkoutExercise**: `weightWay` is added, `last` for everything stored before, and `topReps`, empty.
*   **WorkoutSet**: `startReps` and `startWeight` are added, empty. A backup of an earlier version is upgraded in the same way when it is restored.

## Version 30

The upgrade (`GymMigration`) creates `Gym` and `GymMachine`. The one gym takes the plates and dumbbells of `UserData`, or the usual ones without a profile. Each exercise whose `loadsPlates` differs from the usual, also an own or deleted one, gets a `GymMachine` row. Once there is a gym it is left alone. The old columns stay and are not used any more. A backup of an earlier version is upgraded in the same way when it is restored or added. An app of an earlier version cannot open a version 30 database or restore a version 30 backup.

## Version 31

`Gym` gets the column `highestLevel`, 20 for every gym there is. A backup of an earlier version is upgraded in the same way when it is restored or added. An app of an earlier version cannot open a version 31 database or restore a version 31 backup.
