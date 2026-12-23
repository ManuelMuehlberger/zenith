# Fix list for the redesign

What to change once all pages of `docs/redesign_plan.md` are built. **Design** means: first drawn on the canvas and chosen, then built. **Build** means: can be built as described.

When a point is done, `docs/DESIGN.md` is updated in the same change and the point is removed here.

## From trying the app (23 Dec 2026)

| | Point | Kind | When |
|---|---|---|---|
| 1 | Female figure | Design | After the first version |
| 2 | Running bar over the tabs | Build | Done, the motion is to be tried on a phone |
| 3 | Weight sheet and plates | Build, colours are design | After the first version |
| 4 | Running workout page | Design | Later, on its own |
| 5 | Number beside the month in the calendar | Build | After the first version |
| 6 | Equipment icons | Design | After the first version |
| 7 | Workout cards on Home | Design | After the first version |
| 8 | Running bar and tab bar in one colour | Design | After the first version |
| 9 | Pull the running workout up from its bar | Build | After the first version |
| 10 | Round weights in lb and kg | Build | After the first version |
| 11 | Move exercises with an animation | Build | After the first version |
| 12 | Ask before leaving a changed workout | Build, small design | After the first version |
| 13 | Number and ruler move together | Build | After the first version |
| 14 | Minus and plus of single sets | Build | After the first version |

### 1. Female figure

- The waist is slightly too narrow, seen from behind. Check it from the front as well, so that both sides have the same outline.
- Chest and upper chest are drawn a little more feminine. The figure stays neutral and professional.
- The muscles keep their names and their tap areas.

### 2. Running bar over the tabs

- The two rounded corners at the top show an empty strip beside them. The page behind has to be visible there and scroll through under the bar.
  Cause: `AppShell` puts the bar below the page instead of over it. The page needs room at its end, so that the last card can be scrolled clear of the bar.
- A tap lets the workout come up from the bar, minimising lets it go back down into it. Today it opens like any other page, from the side.
- This also counts for the back gesture, for dragging the page down, and for starting a workout. With reduced motion it only fades.

### 3. Weight sheet and plates

- **Background:** the bar lies on the colour of the sheet, not on black. The light plates then need an edge to stay visible on white.
- **Keep what was put on:** three taps on 20 show three 20 kg plates. Today only the weight is kept and the plates are worked out again with the fewest plates, which turns 3 × 20 into 25 + 25 + 10.
  The plates that were tapped stay as they are for this exercise until the workout ends. Only a weight that was not made with plates (wheel, plan, last time) is worked out.
- **Choose the plates of the gym:** a setting switches every plate size on or off, in kg and in lb. A plate that is off is neither offered nor used when plates are worked out. *(Decided 23 Dec.)*
  Today 25 kg (and 35 lb) is missing in the row on purpose, because five plates fit. With the setting, the row has to hold six.
- **Colours:** a setting with a few presets. In the default one 25 and 20 are hard to tell apart (two reds), 2.5 and 1.25 too (two greys).
  Suggested presets to draw: the own colours, made easier to tell apart; competition colours (25 red, 20 blue, 10 green, 5 white); plain black iron with large numbers. The number stays on every plate, so that colour is never the only difference.
- The settings need a place in the profile and two values in the database.

### 4. Running workout page

A partial redesign, so that it feels better and is clearer. To do at the canvas, not before the rest is done.

- Rest timer as a part of the page instead of a row between two sets.
- A progress bar in the header.
- Clearer what is done, what is next and what can be tapped.

### 5. Number beside the month in the calendar

- The number is how many workouts were done in that month. Nothing says so, and in the closed card "Oct 12" even reads like a date.
- Leave it out in the open calendar and in the closed card. *(Decided 23 Dec.)* For screen readers it stays part of the description ("October, 12 workouts").

### 6. Equipment icons

- Barbell, dumbbell, machine, cable and none are not recognisable in the own exercise form. They are also used in the picker, the library and the exercises of a workout, so the new ones replace them everywhere.
- They have to be clear at 20 and at 24 without their label.

### 7. Workout cards on Home

- The loaded bar shows a single exercise and says little about the workout. It is replaced.
- Several alternatives on the canvas, for example the first exercises as a short list, the muscles of the workout on the figure, or the cover as the picture of the card.
- A card with cardio or bodyweight exercises only has to work just as well.

### 8. Running bar and tab bar in one colour

- The running bar is black and the tab bar below it white. They should look like one piece.
- To compare on the canvas, with rest running and with rest over: both white, both dark, and the running workout as a part of the tab bar.

### 9. Pull the running workout up from its bar

- The page can be pulled down into the bar, but the bar cannot be pulled up. It should follow the finger the same way in both directions, and open or fall back by distance and speed.
- A tap still opens it. Pulling must not scroll the page behind.

### 10. Round weights in lb and kg

- A weight saved in kg shows as "132.28 lb", and plus makes "147.28 lb" of it.
- **Shown:** always a number that exists in a gym. Suggested: lb to 0.5, kg to 0.25.
- **Changed:** minus, plus, wheel and ruler go to the next round step (132.28 → 135 → 140), not a step further from the crooked value.
- A weight that is only looked at keeps its exact value (UN1). This counts everywhere: plan, running workout, history, records, medals, graphs.

### 11. Move exercises with an animation

- While an exercise is dragged in the workout page, the others jump to their new place. They should slide there, and the dropped one should settle into its place.
- Also for "Move up" and "Move down". With reduced motion nothing slides.
- Check the order of exercises in the running workout for the same.

### 12. Ask before leaving a changed workout

- Today every change in the workout page is saved at once, so there is nothing to save, but also no way to drop changes. The page does not say so.
- Wanted: leaving with changes asks, with Save, Discard and Keep editing. Without changes it just closes. This counts for the arrow and the back gesture.
- This replaces "All changes save at once" (DESIGN 9.4). The page then needs a visible Save. An interrupted app must not lose the changes: they are kept and offered again.

### 13. Number and ruler move together

- After a flick the ruler keeps rolling, but the weight above already shows where it will stop. The number has to follow the line that is under the marker, in every ruler: body weight, first start and weight sheet.
- Only the place where it stops is saved and read out. The wheels of the running workout are checked for the same.

### 14. Minus and plus of single sets

- In "Each set" the minus stands bare and the plus lies in a white circle with a shadow. It is drawn that way, but looks like a mistake. Both get the grey circle, as in the sheet for correcting a past workout.

## Found with real data

From a check with a real backup (54 workouts, none in the last five months). Nothing was lost. To be built right away, together with the rules they change in `docs/DESIGN.md`.

- [ ] **6 months of volume are only 18 weeks** (VO4). After a break the page says "Not trained in these 6 months", although there were workouts in that time, and strength and body weight count the full 182 days. 6 months are 26 weeks everywhere, also in the graph.
- [ ] **The Workouts card for 6 months shows all workouts ever** and the average since the first one. It has to count the last 26 weeks, like the dots above it.
- [ ] **Home suggests nothing after a break** (SU1). If all workouts are in folders and none was done in the last 30 days, only "Empty workout" is left. If there is no candidate, all workouts are candidates.
- [ ] **A database that cannot be read** only offers "Try again". The page also has to offer saving a backup of the file.
- [ ] **Android may delete a damaged database** when it is opened. It has to be kept.
- [ ] **The question about notifications** comes at the very first start. It should come when it is first needed, with the first rest.
- [ ] **A restored backup without a profile** leaves the welcome page as it was. It needs a note.
- [ ] **The time of a past workout can be corrected**, with the pencil beside the minutes and the sheet of Finish. The start stays. A workout that was finished a day late in the old app counts with 23 hours and spoils the average. *(Decided 23 Dec.)*
- [ ] **Backups contain the pictures of own exercises.** It stays one file: the saved copy gets an extra table with the pictures, which is unpacked and removed when restoring. Backups without pictures, also those of the old app, can still be restored. *(Decided 23 Dec.)*

## Found while building

Small things from the reports of the packages. **I3** is a package of the plan.

- [ ] The three dots in page headers are thinner than drawn (stroke 2.2 instead of 3.4). The workout page has its own button for this, which can then go.
- [ ] `ZTap` should be its own node for screen readers (`container: true`). Then the wrappers in `picture_row.dart` and `volume_exercises.dart` can go.
- [ ] The minus and plus of a single set are read as "Less" and "More", without what they change.
- [ ] `ZSegments` with `hug` measures wrong inside `IntrinsicWidth`.
- [ ] A cover in the choice of covers has corner 19 instead of 16.
- [ ] The first medal without a unit is drawn in Home and in Finish. It belongs in `Medal`.
- [ ] The calendar of a single month (first weeks on Home) is 26 higher than drawn: `ZCalendar` needs lower rows and a ring around today's cover.
- [ ] Bars and lines for one exercise have no limit. After years the bars get very thin.
- [ ] The formats of months, dates, percentages and time spans are written more than once (`finish_data.dart`, `volume_texts.dart`, `insights_texts.dart`, `body_weight/weight_data.dart`). They belong in `wording.dart`.
- [ ] Pages in the tabs end with 16 or with 20 free space. One value for all.
- [ ] Home and Workouts each have their own card for the first workout and their own list of ready-made workouts. One shared place.
- [ ] Mood faces are built twice (Finish, a past workout), and so are the minus and plus of a set (`ZStepper` does not match the picture).
- [ ] A new workout cannot be created inside a folder, it has to be moved there afterwards.
- [ ] The name field in the folder sheet is regular instead of bold.
- [ ] The time of day ("14:20") is written in `open_workout.dart` and belongs in `wording.dart` as well.
- [ ] Before a release: check the source and licence of the exercise list. The profile shows "strengthlog.com/exercise-directory" for now.
- [ ] In lb, the ruler of the body weight stops at even tenths only (154.2, 154.4), its buttons also reach odd ones.
- [ ] The first start shows fixed covers for the ready-made workouts. They should be the covers the workouts get later.
- [ ] If the profile is saved but the body weight or the workouts fail in the first start, they cannot be tried again there.
- [ ] If the very last change of a workout cannot be saved and the page is closed, it is lost.
- [ ] On real phones (I3): the feel of the wheels, vibration, 120 Hz, screen stays on, end of the rest while locked, VoiceOver and TalkBack, covers after the app was in the background.
