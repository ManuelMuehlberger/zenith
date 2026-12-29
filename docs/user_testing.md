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

## Round 4, December 2026

From the first real workouts after a long break, on 30 December, with version 142.

### Fixes

| | What was found | What we do | State |
|---|---|---|---|
| **1** | While a cardio clock runs, sets of other exercises can be logged | Their button is grey until the clock is paused or done. Opening and correcting sets still works | Done |
| **2** | "rdl" does not find the Romanian deadlift | The search knows short forms and other names, plurals, "pullup" in one word, and the muscle and equipment: "bicep dumbbell" finds Dumbbell Curl | Done |
| **3** | While scrolling, the rest timer lies over the next exercise | The filling and the buttons of a break roll with their own exercise. They changed only when the finger left the glass | Done |
| **4** | Seen on a recording: back from another app, Zenith uses only the upper two thirds of the screen | Android went on reporting the keyboard of the other app. The pages now give way only to a keyboard of their own. Not seen on the emulator, so it has to prove itself on the phone | Done, to be watched |

### Ideas to choose from

| | What was found | State |
|---|---|---|
| **5** | Adding an exercise needs many scrolls to the end of a long workout | Sketch |
| **6** | Exercise page after months off: "Not trained in 4 weeks" is unclear and does not look like a button, and the max line disappears behind the bars | Chosen after sketches: the max stands above the bars on one scale, the timeframe is a circle at the top right that opens two by two, and below the number stands the gain or the day of the last workout. Done |
| **7** | Strength page: a break is a dotted line there and folds everywhere else, and the overall line does not show a break at all | Chosen after sketches: all exercises together are folded, as high as the data, and each single exercise goes on in dots. Done |
| **8** | Cardio: the highest level belongs into the settings of the gym, and time and level should turn like the weight | Chosen after sketches: the minutes roll sideways, the level is a solid knob, also in a running workout. The highest level is a plain row in Gym equipment. Done |
| **9** | The bar takes 25 kg plates where some would rather use only 20s | Ideas first |
| **10** | Pull-ups with 15 kg count as "8 reps" | Chosen after sketches: the same chart with a switch for weight and reps. "+40 kg max" on top of the body, or the reps it is worth without weight. The wide switch below the chart was in the way: weight or reps now stands with the timeframe behind three dots. Done |
| **11** | Finer muscle groups, such as lats, lower back and upper chest | Chosen after sketches: Volume, the exercise page and "Switch out for" name the part. In the list of exercises a picture for each part opens under the chips. Done |
| **12** | The small bar of a running workout is easy to overlook | Chosen: the colour of its cover fades inside the bar and at the top of the open page. Done |
| **13** | Plates, highest level and other important settings belong into the first start | Chosen after sketches: a step "Your gym" with the plates and their colours, the heaviest dumbbell, the rest and the highest level, filled in already. Done |
| **14** | "Switch out for": Dumbbell Curl is only tenth for the bicep curl machine. The order learns from switches already, but curls are equal before that and the alphabet decided | A similar name counts a little, and the kinds of equipment take turns: Dumbbell Curl is fourth now. Built, waiting for a look at the lists |
| **15** | Strength says "-3%, weaker" after a break, where Volume says "No comparison yet" | Proposal |

## Round 3, December 2026

Eight agents used the app as different people on 29 and 30 December, one phone each: a parent who is always called away, a nervous beginner, a powerlifter in pounds, someone training at home, someone back after four months, someone with very large text, someone worried about their data, and someone trying to break it. A second agent repeated every finding. Nothing crashed and no saved workout was lost. Their numbers are kept: **N** to look at, **I** works as designed, **W** a wish.

Not covered: real phones, screen readers, dark mode on the iPhone, sharing a backup to another app.

### Fixes

| | What was found | What we do | State |
|---|---|---|---|
| **N1** | In pounds, every weight picker saved the wrong weight: 80 lb and two 45s gave 77 lb | The weight is converted once. Sets saved wrong between 27 and 30 December stay as they are, they have to be corrected by hand | Done, #136 |
| **N2** | The weight sheet of a machine is cut off | The drawing gets lower, so that all controls are in view | Done, #136 |
| **N3** | Help on assisted machines counted as weight lifted | Help is no lifted weight, in no total and no medal | Done, #135 |
| **N4** | Strength draws a line across a break of four months | No line across a break, as for a single exercise | Done, #135 |
| **N5** | Body weight on 7 days shows averages of two weeks after a break | Single days up to the break | Done, #135 |
| **N6** | Text grows past 200%, and pages break | One limit of 200% for the whole app | Done, #137 |
| **N7** | At 200% the goal of the open set is cut in half | The open set is always complete | Done, #137 |
| **N8** | At the end of the scroll the Workouts tab hides Start and Edit of a long workout | The end of the open card is always reachable | Done, #137 |
| **N9, N10** | A finished last set looks still to do, and the row of a half-done exercise reads like an untouched one | Chosen after sketches: logged sets are closed rows with a check, also the last one, and a tap opens one to correct it. The row of a half-done exercise has a dot for each set | Done, #140 |
| **I12, W7** | After a long break every exercise says "Same", and the goals are those of before the break | Chosen after sketches: from four weeks without any workout Home greets with "Welcome back" and how long ago the last workout was, the first workout offers 10 or 20% less, and Insights names the day instead of "Same" | Done, #142 |
| **N12** | Restoring a backup drops the running workout without a word | "Finish your workout first", as Clear all data says | Done, #139 |
| **N13** | A deleted own exercise stays in its workouts and is gone for good after 5 seconds | Chosen after sketches: a sheet says which workouts use it, it is taken out of them, and it can be brought back from the end of the list of exercises | Done, #138 |
| **I6** | "Keep this in Push day?" on "Left out today" takes the exercise out | Chosen after sketches: "Change Push day too?", and each row says what its switch does: "5 sets instead of 4", "Add it", "Take it out" | Done, #138 |
| **I11** | One rep at 205 lb shows a max of 212 lb | Chosen after sketches: a single rep counts as itself, from two reps on it is an estimate | Done, #141 |
| **I13** | "Latest medal" on Home is older than the newest in Achievements | Chosen after sketches: always the medal reached last. After 21 days without another one the next medal takes its place | Done, #141 |
| **N14** | Nothing says which backup is being restored, and restoring replaces everything | Chosen after sketches: the name of the file has the date and the time. The app compares it with the phone and says what it would bring. "Add them" adds only what is missing and changes nothing on the phone, with Undo. "Replace everything instead" asks once more. The rules are in [the database](database_schema.md) | Done, #139 |
| **N11** | Nothing names the equipment of an exercise, and the plan has no way to How to | Chosen after sketches: the exercise page shows the equipment. In the plan it stands below the name, with an info ring that opens the page | Done, #141 |
| **N15** | Reps that were changed but not logged are lost when the app is closed | They are kept | Done, #138 |
| **N16** | The exercise chart says "Yesterday" where the month belongs | Always the month | Done, #135 |
| **N17** | Large text cuts long exercise names, so variants look the same | The name takes the lines it needs | Done, #137 |
| **N18** | An empty 20 kg bar reads "Lighter than the 45 lb bar" in pounds | It says "No plates, bar 20 kg" | Done, #136 |
| **New** | Found while testing the fixes: a sheet that is open when the phone turns dark stays white, with white text | It follows | Done, #141 |
| **New** | The plate buttons of a machine are cut in half on a small phone with three buttons at the bottom | The drawing gives way | Done, #136 |

### Roadmap

In [later ideas](roadmap.md#5-later-ideas): **W1** holds in seconds, **W2** bands, **W3** more cardio, **W4** distance, **W5** reps per side, **W6** failed sets, **I3** a better order in "Switch out for", **I4** and **I5** goals after a single heavy set, **I1** help with the first weight, **I2** and **I10** which plan suits whom.

### Stays as it is

| | What was found | Why |
|---|---|---|
| **I7** | Weight lifted leaves out body weight | ST10. The page behind the card can say so |
| **I8** | With all sets logged, Finish asks nothing | Back on the next page offers "Discard workout" (round 1, point 19) |
| **I9** | Muscles add up to more reps than the workout has | A helping muscle counts half, the info button explains it |
| **I14** | "Rest between sets" does not change workouts you already have | Each exercise of a workout keeps its own rest |
| **I15** | Dragging the list opens another exercise | The exercises roll on purpose, longer ways since round 1 |
| **I16** | "New best" shows before the set is logged | It is the reward for turning the weight up |
| **I17** | A lighter restart is listed as "-22.5 kg" | HI1, grey and never red |
| **I18** | Leaving an edit keeps the change | SH5, with Undo |
| **I19** | Deleting a workout asks nothing | NT2, with Undo |
| **I20** | A backup is saved through the share sheet | It offers Files and Drive on a real phone, still to be checked there |
| **W8** | "Clear all data" does not remind of a backup | It is in the debug section, which goes before the release |

## Round 2, December 2026

The testers had the first round of fixes except for #109 (growth rings) and #110 (opening a set). We checked all 13 reports against main including both. Numbers follow the order of the feedback.

### Small fixes and checks

| | What was said | What to check on the next try | State |
|---|---|---|---|
| **1** | Cardio progress disappears when looking elsewhere | Start a ride and scroll away. The row should count against its target and hold the time when paused. | Done, #113 |
| **2** | The break follows the window | The card that opened the break keeps it. Its row counts down on an orange tile when another exercise is open. Logging elsewhere replaces the single timer. Close the app while looking at another exercise: the break is still on its own card. | Done, #115 and #129 |
| **5** | What if a second set beats a new personal best? | A test with a previous best of 60 kg earns medals at 62.5 and 65 kg. A tie earns none. The saved workout compares its heaviest set with earlier workouts. | Decided, #112 |
| **6** | Returning to a finished exercise suggests saving an unchanged set | Keep the fields. Show Save when a value changes and hide it on reverting. An explicitly opened correction still has its way back. | Done, #116 |
| **7** | The cable stack clicks between plates and overshoots | Keep the drag distance and feedback on taps. Click when the visible plate at the pin changes, including during glide. Release glides at most three more plates. Try slow reversals and fast flicks on a phone. | Done, #118 and #121 |
| **10** | The Pixel 10 lags opening and closing weight sheets and runs down quickly | Stop redrawing a held stack once it settles. Measure the rest on a phone, including opening and closing. | First step, #114 |
| **11** | A bike ride at each end was missing from the offer to change the plan | A test with a saved plan offers both logged rides and saves them in order. An unlogged ride is omitted. If it recurs, capture how the workout started, whether Done logged each ride, and whether more changes were collapsed. | Checked in sample stores, #112 |
| **12** | Missing folds in a workout’s progress | A long gap folds both the bars and the exercise lines. An exercise can also have its own break. Scrubbing should still pick the same session in both. | Done, #117, #120 and #126 |
| **13** | Home suggests the workout on “Done for today” | No plan done today is suggested again that day, also under “Week complete”. Match the plan by id. Leave other plans available, even ones with the same name. | Done, #111 |

### Interactive sketches

| | What was said | What to compare | State |
|---|---|---|---|
| **9** | Browsing makes it hard to find the next planned set | Compare a persistent “Next” mark on the first unfinished row with a tappable “Back to …” in the progress header. Alternate two exercises, revisit a finished one and reorder a third. Neither option should force the order or steal focus. | Done, #129 |
| **4** | The Android live notification looks unfamiliar and lacks cardio progress | Compare compact and expanded versions with Zenith’s cover, elapsed time against the goal, and the same controls as the app. Try running, paused and resting on the lock screen. Investigate delay separately. | Done, #128 (our own card; the delay is still open) |

### Roadmap

The timer text stays in place. Revisit **1** (striped cardio progress) and **2** (continuous rest progress) in [later ideas](roadmap.md#5-later-ideas).

See [phone checks](roadmap.md#2-tries-on-real-phones) for **4** (timing) and **10** (performance), and [later ideas](roadmap.md#5-later-ideas) for **3** (removing equipment icons).

| | What was said | What we do | State |
|---|---|---|---|
| **8** | A sound when the rest ends | A switch "Sound when rest ends", off at first, with three soft rising notes | Done, #128 |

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
| **19** | Going back opens the active workout again, although it was finished | Back asks "Is Push day done?": save and close, keep training or discard | Done, #126 |
| **20** | While typing the note, "Done" moves above the keyboard and looks as if it ends typing. It saves and closes the page | "Done" is not there while the keyboard is open | Done, #105 |

### Home, calendar and achievements

| | What was said | What we do | State |
|---|---|---|---|
| **2** | Hold the workout card on Home to edit or delete the workout | Holding opens a menu | Done, #105 |
| **3** | The workout cards on Home scrolled very fast and it was hard to stop at one. Once, after generating debug data, gone after a restart | Found: the row kept stopping at the number of cards from before. Same mistake after any change of the number of cards | Done, #105 |
| **4** | "Times your body weight" is unclear | Clearer title and a line that explains it | Done, #105 |
| **21** | Two workouts on one day should be supported everywhere | Every calendar shows the two covers one in front of the other, the dots on Home a ring. A tap offers both | Done, #126 |
| **27** | Are special workouts gold in the calendar page, as on Home? | No. On Home only the newest 50th workout is gold, for seven days. Gold is kept rare on purpose | Decided: stays as it is for now |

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
| **31** | "Weight lifted" on Insights is the only card that opens nothing | Its own page | First version built from sketch H, idea A |
| **32** | Strength on 7 days: less about the trend, more about where I am now compared with the past, like Volume | Growth rings: the last 7 days against the average of the last 8 weeks, and only what was done in them | Done, #109 |

### Gym equipment and widgets

| | What was said | What we do | State |
|---|---|---|---|
| **1** | The colours of the 1.25, 2.5 and 5 kg plates are confusing | In the Zenith colours they are grey now, the lighter the plate, the lighter the grey | Done, #126 |
| **33** | Widgets for the home screen | | Later |

### Sketches to make

| | What | Points | How much |
|---|---|---|---|
| **A** | The bar: taking plates off, less than the bar, bars of other weights | 12, 14 | Medium |
| **E** | Trapezius on the front, forearms | 22 | Medium |
| **H** | A page for the weight lifted | 31 | Medium |
