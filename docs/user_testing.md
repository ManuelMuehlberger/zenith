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

## Round 1, December 2026

First round with the redesigned app on a phone, partly with the made up history of the debug section. 33 points.

### Workout page (creating a workout)

| | What was said | What we do | State |
|---|---|---|---|
| **5** | The page pushes to start the workout instead of just keeping it. It should be possible to create a workout and save it with an obvious button | A new workout gets "Save workout" as its main button, "Start workout" steps back. Existing workouts stay as they are | Done, #104 |
| **6** | "Last time", "Climbs" and "Fixed" are unclear | An info button beside "Weight" explains the three with an example each | Done, #104 |
| **7** | "Each set" has a button to add a set but none to remove one. Warm-up and wind-down are hidden too well | Together with point 15: seeing, adding, removing and marking sets | Sketch B |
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
| **15** | Sets can be added but not really removed. Marking a warm-up or wind-down is not intuitive. It would be good to change sets that are still to come | The menu gets "Remove a set", "Add a warm-up" and "Add a wind-down". Changing coming sets needs a sketch | First step, #106, then sketch B |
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
| **22** | The trapezius should show a little on the front, and forearms should be there too | New shapes for both figures. Forearms count as biceps today, so it also needs a decision whether they become an eleventh muscle | Sketch E |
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
| **B** | The sets of an exercise, while creating a workout and during one: add, remove, mark as warm-up or wind-down, change those still to come | 7, 15 | Medium |
| **C** | What Back does on the finish page | 19 | Small |
| **D** | Two workouts on a day, and gold in the calendar | 21, 27 | Medium |
| **E** | Trapezius on the front, forearms | 22 | Medium |
| **H** | A page for the weight lifted | 31 | Medium |
