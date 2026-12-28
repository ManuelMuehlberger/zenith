# User testing

What people said when they tried Zenith, and what became of it. Each round has its own section, the newest on top. A point keeps its number, so that sketches, commits and pull requests can refer to it ("round 1, point 11").

**States**

| | |
|---|---|
| **Now** | Clear enough to build without another decision. Being built |
| **Done** | In the app, with its pull request |
| **Decided** | Stays as it is |
| **First step** | A simple part is built now, the rest needs a sketch |
| **Sketch** | Needs interactive sketches, and a choice, before anything is built |
| **Later** | In [roadmap.md](roadmap.md) |

When something is built, its rules go into [DESIGN.md](DESIGN.md) and its state here changes to Done.

## Round 2, December 2026

The testers had the first round of fixes except for #109 (growth rings) and #110 (opening a set). We checked all 13 reports against main including both. Numbers follow the order of the feedback.

### Small fixes and checks

| | What was said | What to check on the next try | State |
|---|---|---|---|
| **1** | Cardio progress disappears when looking elsewhere | Start a ride and scroll away. The row should count against its target and hold the time when paused. | Done, #113 |
| **2** | The break follows the window | The card that opened the break keeps it. Its row counts down on an orange tile when another exercise is open. Logging elsewhere replaces the single timer. Close the app while looking at another exercise: the break is still on its own card. | Done, #115 |
| **5** | What if a second set beats a new personal best? | A test with a previous best of 60 kg earns medals at 62.5 and 65 kg. A tie earns none. The saved workout compares its heaviest set with earlier workouts. | Decided, #112 |
| **6** | Returning to a finished exercise suggests saving an unchanged set | Keep the fields. Show Save when a value changes and hide it on reverting. An explicitly opened correction still has its way back. | Done, #116 |
| **7** | The cable stack clicks between plates and overshoots | Keep the drag distance and feedback on taps. Click when the visible plate at the pin changes, including during glide. Release glides at most three more plates. Try slow reversals and fast flicks on a phone. | Done, #118 and #121 |
| **10** | The Pixel 10 lags opening and closing weight sheets and runs down quickly | Stop redrawing a held stack once it settles. Measure the rest on a phone, including opening and closing. | First step, #114 |
| **11** | A bike ride at each end was missing from the offer to change the plan | A test with a saved plan offers both logged rides and saves them in order. An unlogged ride is omitted. If it recurs, capture how the workout started, whether Done logged each ride, and whether more changes were collapsed. | Checked in sample stores, #112 |
| **12** | Missing folds in a workout’s progress | A long gap folds both the bars and the exercise lines. An exercise can also have its own break. Scrubbing should still pick the same session in both. | Done, #117 and #120 |
| **13** | Home suggests the workout on “Done for today” | No plan done today is suggested again that day, also under “Week complete”. Match the plan by id. Leave other plans available, even ones with the same name. | Done, #111 |

### Interactive sketches

| | What was said | What to compare | State |
|---|---|---|---|
| **9** | Browsing makes it hard to find the next planned set | Compare a persistent “Next” mark on the first unfinished row with a tappable “Back to …” in the progress header. Alternate two exercises, revisit a finished one and reorder a third. Neither option should force the order or steal focus. | Sketch I |
| **4** | The Android live notification looks unfamiliar and lacks cardio progress | Compare compact and expanded versions with Zenith’s cover, elapsed time against the goal, and the same controls as the app. Try running, paused and resting on the lock screen. Investigate delay separately. | Done, #TBD (our own card; the delay is still open) |

### Roadmap

The timer text and existing folds stay in place. Revisit **1** (striped cardio progress), **2** (continuous rest progress) and **12** (fold width and cardio-only sessions) in [later ideas](roadmap.md#5-later-ideas).

See [phone checks](roadmap.md#2-tries-on-real-phones) for **4** (timing) and **10** (performance), and [later ideas](roadmap.md#5-later-ideas) for **3** (removing equipment icons).

| | What was said | What we do | State |
|---|---|---|---|
| **8** | A sound when the rest ends | A switch "Sound when rest ends", off at first, with three soft rising notes | Done, #TBD |

## Round 1, December 2026

First round with the redesigned app on a phone, partly with the made up history of the debug section. 33 points.

### Workout page (creating a workout)

| | What was said | What we do | State |
|---|---|---|---|
| **5** | The page pushes to start the workout instead of just keeping it. It should be possible to create a workout and save it with an obvious button | A new workout gets "Save workout" as its main button, "Start workout" steps back. Existing workouts stay as they are | Done, #104 |
| **6** | "Last time", "Climbs" and "Fixed" are unclear | An info button beside "Weight" explains the three with an example each | Done, #104 |
| **7** | "Each set" has a button to add a set but none to remove one. Warm-up and wind-down are hidden too well | A set opens in place, with its fields, its kind and a bin | Done, #110 |
| **8** | Exercise sheet, Swap, then Back: lands on the page instead of the sheet | Back returns to the sheet | Done, #104 |
| **16** | A new exercise always gets 3 sets. Make it a setting, or learn from earlier | It learns how you usually do it: sets, reps, rest and warm-ups, from your last times with newer ones counting more, for a new exercise from similar ones, else 3 sets of 10 | Done, #104 |

### Running workout

| | What was said | What we do | State |
|---|---|---|---|
| **9** | "Add exercise" in an empty workout should open the exercise picker, not the small sheet. Replace the sheet everywhere | The sheet is gone, the picker opens at once | Done, #106 |
| **10** | The sheet for reps ends at 15 | It goes up to 50 | Done, #106 |
| **11** | Turning weight or reps rolls on to the next exercise far too easily | The area around the fields never rolls the exercises | Done, #106 |
| **12** | Taking plates off by tapping them is unclear, as minus only takes off the smallest weight. Maybe minus should take off the outermost plate | With point 1 and 14 | Sketch A |
| **13** | The page feels twitchy: easy to scroll, close a sheet or move something by accident | Longer ways and faster flicks are needed before something happens. More after the next try on a phone | First step, #106 |
| **14** | Below 20 kg the bar is still shown, with only a small text. It still looks like part of the weight. Bars of other weights, such as 15 kg, should be a setting | With point 1 and 12 | Sketch A |
| **15** | Sets can be added but not really removed. Marking a warm-up or wind-down is not intuitive. It would be good to change sets that are still to come | Every set can be removed and marked, and the coming ones changed, in the plan and in the running workout | Done, #110 |
| **29** | An option to switch off the vibration on touch | A switch in Profile | Done, #106 |

### After a workout

| | What was said | What we do | State |
|---|---|---|---|
| **17** | The achievement on the finish page should be clickable | A tap opens the medal | Done, #105 |
| **18** | Add perceived exertion | | Later |
| **19** | Going back opens the active workout again, although it was finished | Needs a decision what Back means there | Sketch C |
| **20** | While typing the note, "Done" moves above the keyboard and looks as if it ends typing. It saves and closes the page | "Done" is not there while the keyboard is open | Done, #105 |

### Home, calendar and achievements

| | What was said | What we do | State |
|---|---|---|---|
| **2** | Hold the workout card on Home to edit or delete the workout | Holding opens a menu | Done, #105 |
| **3** | The workout cards on Home scrolled very fast and it was hard to stop at one. Once, after generating debug data, gone after a restart | Found: the row kept stopping at the number of cards from before. Same mistake after any change of the number of cards | Done, #105 |
| **4** | "Times your body weight" is unclear | Clearer title and a line that explains it | Done, #105 |
| **21** | Two workouts on one day should be supported everywhere | Two are stored and counted today, the calendar shows both covers small and opens History. Needs a sketch for all places | Sketch D |
| **27** | Are special workouts gold in the calendar page, as on Home? | No. On Home only the newest 50th workout is gold, for seven days. Gold is kept rare on purpose, so this is a decision | Sketch D |

### Volume, Strength and the figure

| | What was said | What we do | State |
|---|---|---|---|
| **22** | The trapezius should show a little on the front, and forearms should be there too | Forearms are the eleventh muscle, on both figures and both sides, and the trapezius on the front is part of Back | Done, #125 |
| **23** | On "All" the body is orange to red, the muscles beside it grey to black | Both use the same colours | Done, #105 |
| **24** | The growth rings of Strength on 7 days: ten muscles around the average of the last 8 weeks | Done, #109 |
| **25** | The bars beside the muscles on 4 weeks are unclear: is it the grey or the orange one? | The key names both, and an info button explains them | Done, #105 |
| **26** | Do the reps of a set count? | No, a set is a set. The same info button says so | Done, #105 |
| **28** | On Strength, "Overall" is hard to see, even alone, because it lies behind the grey waves | Chosen, it becomes a clear line in front | Done, #105 |
| **30** | Strength looks very busy with a long history | Decided after sketches: 4 weeks, 6 months and All stay as they are, 7 days is new (32) | Decided |
| **31** | "Weight lifted" on Insights is the only card that opens nothing | Its own page | Sketch H |
| **32** | Strength on 7 days: less about the trend, more about where I am now compared with the past, like Volume | Growth rings: the last 7 days against the average of the last 8 weeks, and only what was done in them | Done, #109 |

### Gym equipment and widgets

| | What was said | What we do | State |
|---|---|---|---|
| **1** | The colours of the 1.25, 2.5 and 5 kg plates are confusing | New colours to choose from, seen on the bar | Sketch A |
| **33** | Widgets for the home screen | | Later |

### Sketches to make

| | What | Points | How much |
|---|---|---|---|
| **A** | The bar: colours of the small plates, taking plates off, less than the bar, bars of other weights | 1, 12, 14 | Medium |
| **C** | What Back does on the finish page | 19 | Small |
| **D** | Two workouts on a day, and gold in the calendar | 21, 27 | Medium |
| **E** | Trapezius on the front, forearms | 22 | Medium |
| **H** | A page for the weight lifted | 31 | Medium |
