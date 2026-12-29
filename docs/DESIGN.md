# Zenith design spec

This is the binding spec for the redesign. "Must" is checked in review. If something is neither here nor in the pictures, ask before inventing it.

Every change to the interface is tried in the running app on both systems, the Android emulator and the iOS simulator, before it is merged. Tests and pictures do not replace this.

**When sources disagree, the higher one wins:**

1. This file
2. The pictures in [design/screens](design/screens)
3. The text sheets in [design/measurements](design/measurements)
4. The behaviour of the [prototypes](design/prototypes)

How to use the reference files: [design/README.md](design/README.md). Class names (`ZButton`, `ZColors.page`): [redesign_contract.md](redesign_contract.md). Who builds what: [redesign_plan.md](redesign_plan.md).

Rules have codes (CO1, CH3, …) so that packages and reviews can refer to them.

---

## 1. Principles

- **PR1** Fast during a workout comes first. Logging a set as planned takes one tap.
- **PR2** A normal app: tabs, pages, sheets, buttons, rows. No gesture is the only way to do something.
- **PR3** One subject per card, one main button per screen, one big number per card.
- **PR4** No filler text. A line stays only if it changes what the user does or knows. No motivational phrases, no explanations of the interface.
- **PR5** One look on iOS and Android. Only back gesture, scroll physics, text selection, share sheet and file picker follow the platform.
- **PR6** Phone only, portrait only. Light and dark, by the phone or as chosen in Profile. Every colour is used by role.
- **PR7** The same job looks and works the same everywhere. Before drawing something new, look for the component that already does that job on another page, and use it in the same place and size. A new component is made only when none fits, goes into `lib/ui`, and is then used by every page with that job. One exception: a setting never shares its control with a picker of the running workout.

## 2. Colour

Values live in `ZColors` in `lib/theme/zenith_colors.dart` and nowhere else.

| Role | Light | Dark | Used for |
|---|---|---|---|
| `page` | `#EFF0ED` | `#0E0F0F` | Page background |
| `card` | `#FFFFFF` | `#1C1E1E` | Lists, forms, sheets, Workouts topic, header circles |
| `ink` | `#141515` | `#F4F5F2` | Text, main button, anything selected |
| `inkSoft` | `#5A5D5A` | `#A6ABA6` | Second text on `page` and `card` |
| `line` | `#D5D7D2` | `#323535` | 1 px dividers, disabled button |
| `accent` | `#FF5330` | same | See CO2 |
| `onAccent` | `#141515` | same | Text and icons on `accent` |
| `peach` | `#FFD3C6` | `#45190F` | Volume topic, improvements |
| `onPeachSoft` | `#434646` | `#DDB0A2` | Second text on `peach` |
| `steel` | 160° `#E9EBE8` → `#B9BEBA` | 160° `#3E4442` → `#272B2A` | Body weight topic, awards |
| `onSteelSoft` | `#343737` | `#D0D4D0` | Second text on `steel` |
| `gold` | 160° `#FCEFD2` → `#EED7A3` | 160° `#5A4622` → `#3A2D15` | Very rare accent, as an area. Last resort, see CO7 |
| `onGoldSoft` | `#343737` | `#E6DBC2` | Second text on `gold` |
| `goldMark` | `#F3D48E` | same | Very rare accent, as a small mark on `night`, `accent` and dark covers. See CO7 |
| `night` | `#262929` → `#131414` at 70% | `#2E3333` → `#1A1C1C` at 70% | Strength topic, calendar on Home |
| `onNight`, `onNightSoft` | `#FFFFFF`, `#ADB1AD` | `#FFFFFF`, `#B4B8B4` | Text on dark surfaces |
| `training`, `trainingRaised` | `#141515`, `#2C2E2E` | `#2A2D2D`, `#414545` | Open exercise in a running workout, its number fields |
| `nightRaised` | `#3A3D3D` | `#3E4343` | Chips on `night` |
| `noteButton` | `#434646` | `#565B5B` | Undo in the note, Pause on dark |
| `folder` | `#D9DBD7` | `#282B2B` | Folder pocket |
| `switchOff` | `#7A7E7B` | `#656A68` | Track of a switch that is off |
| `grabber` | `#C4C7C2` | `#4C5050` | Grabber of a sheet |
| `dashed` | `#8D918C` | `#747A76` | Dashed outlines, open marks |
| `danger` | `#B3260A` | `#FF8F7A` | Text and icon of a deleting row |
| `backdrop` | black 50% | black 65% | Behind a sheet |
| `fill` | as `page` | `#2C2F2F` | Quiet fills inside cards and sheets: fields, second buttons, steppers, chips, icon squares |
| `paper` | `#FFFFFF` | `#F4F5F2` | What stays white in dark: number fields, the wheel, "Skip", what is chosen on a dark card, second button on orange |
| `onPaper`, `onPaperSoft` | `#141515`, `#5A5D5A` | same | Text on `paper`. Also black buttons on orange |
| `onPeach` | as `ink` | `#FFD3C6` | First text on `peach` |
| `peachOnDark` | `#FFD3C6` | same | Peach as a text colour on the running card |
| `selected`, `onSelected`, `onSelectedSoft` | `#141515`, `#FFFFFF`, `#ADB1AD` | `#F4F5F2`, `#141515`, `#5A5D5A` | What is chosen, and its text |
| `note` | as `ink` | `#363A3A` | Ground of a note |
| `shadow` | `#141515` | black | Every shadow |
| `raised` | as `card` | `#414545` | Button that lies on `fill` |
| `secondOnColour` | white 92% | `#2C2F2F` | Second button on a coloured card that is not orange |
| `steelButton`, `steelArrow` | white 60%, `#434646` | white 12%, `#D0D4D0` | Round button and arrow on `steel` |
| `onFolderSoft` | `#434646` | `#A6ABA6` | Second text on `folder` |
| `goldFrame` | as `gold` | same as light | Gold that shines in both: frame of a day, circle with the initial, "50th time" |
| `usualSwatch` | `#FFFFFF` | `#FFD3C6` 20% | Mark of the usual amount in a legend on `peach` |

- **CO1** Text has a contrast of at least 4.5:1, large numbers and icons at least 3:1.
- **CO2** `accent` means one of: logging a set, "now", the chosen time span in a chart, one single exercise, the main muscle, an orange workout. It is never decoration and never marks an error.
- **CO3** Text on orange is black (`onAccent`), in dark too. White on orange is forbidden.
- **CO4** Topic colours are fixed: Volume peach, Strength night, Body weight steel, Workouts white, one exercise orange. The first card of a page has the colour of the card that opened it, on Body weight the card with the ruler.
- **CO5** "Selected" is ink on light surfaces and white on dark ones. Orange does not mean "selected", except for the current number in the reps sheet.
- **CO6** Colour is never the only signal. A tone, a mark or a word goes with it.
- **CO7** Gold is a very rare accent and the last resort. It is for moments that happen about once a month at most, such as every 50 workouts, every full year since the first workout, every 50th time of the same workout or a great jump in an exercise. It does not stand for one topic.
  - A great jump is measured per exercise: the best estimated one-rep max, divided by the average body weight of the last 28 days (without a body weight, the plain value). It is compared with the average of the last 6 weeks and the average of the last 3 months, whichever is higher. It counts when the weight is the heaviest ever in that exercise and the value is at least 6% above that average, at least twice the usual gain of the last 6 months, and at least 5% of the body weight in kg. It needs 4 workouts with the exercise in the last 6 weeks, 6 in the last 3 months and 8 earlier comparisons. Never within 3 months after a gap of more than 21 days in the exercise, and at most once in 8 weeks in the whole app. Here reps count up to 12. Without a body weight, 75 kg stands in for the 5%.
  - At most one gold thing on a screen, and a small one. Afterwards the place goes back to its normal colour. Only medals keep their gold, so only the Achievements page may show several.
  - Never when another colour would do, never for buttons, text, icons, switches or selection, never to fill a chart, a cover or a topic, never for weekly goals or normal new bests, never as a line or mark on `page` or `card`.
  - A new place for gold needs a decision by the user first. When in doubt, no gold.
  - The places so far: the day of every 50th workout on Home (7 days), the circle with the initial on the day of a full year (light gold in dark too), the set of a great jump in a running workout, its piece of the cover in the opening of Finish, "50th time" on the page of a workout, and the dot of a great jump in the rings of Strength on 7 days.

**Dark mode.** The page is almost black, and what lies on it is lighter, not shadowed.

- **DM1** Orange does not change and is the only large bright colour. Peach becomes ember with peach text, steel dark steel, white charcoal.
- **DM2** What is entered, logged or chosen stays white with dark text (`paper`, `selected`).
- **DM3** The main button is off-white. On an orange card it stays black with white text, in both modes (`ZButton.onOrange`).
- **DM4** Covers, medals, plates and mouths keep their colours, only their ground changes. In dark every cover has a hairline, as black grounds would melt into the card.
- **DM5** On dark more is brighter: muscles by amount and the strips of a muscle. In light more is darker.
- **DM6** A shadow never takes the colour of text, or it glows in dark.
- **DM7** The open exercise is lighter than the rows around it. Its white fields and the orange button carry the focus.
- **DM8** The five colours of a workout have grounds of their own in dark (`ZArt.covers`), the same on its plan, Home, Progress and History: orange, ember, a light steel, nearly black and a flat grey. The picture over a card of Home (9.6) lies on that ground, so its black shapes are white, peach or grey there and what is still to come gets lighter (`ZArt.cards`). Its light buttons keep 3 px of the colour of the card around them, as white pieces can lie behind.
- **DM9** "Same as the phone" is the default. A choice in Profile counts at once. The start screen of the system has it from the next start on (Android). An iPhone gives apps no way to do that, there it follows the phone.
- **DM10** The app paints the ground of the three Android buttons itself: `page` at 80%. The system would keep the colour of the start.

**Palettes for drawings** (covers, figure, plates, medals) live in `lib/theme/palettes`. What differs in dark is a set in `ZArt`, reached with `context.art`, and what is the same in both modes is a constant. The table has the light values, the dark ones stand beside them in the code:

| Drawing | Values |
|---|---|
| Figure, share of the largest group | 0 → `#CDD0CB`; below 0.35 → `#F7B5A2`; below 0.8 → `#FF6A48`; else `#C4320F` |
| Figure, roles | main `#FF5330`, helper `#F7B5A2`, none `#CDD0CB`; none on dark `#4A4D4D` |
| Figure, uncoloured parts | Body `#E3E5E1`, detail `#D3D6D1`, hair `#A9ADA8`, ponytail `#979C96`. On dark `#353838`, `#414545`, `#5E6262`, `#6F7474` |
| Sun and mountain | Sky `#FFD3C6`, sun `#FFFFFF`, pieces `#FFE4DB` to `#FFFFFF`, picked ring `#FF5330`. Layers from the bottom `#1E2020`, `#B92F0E`, `#FF5330`, `#FF9F87` with white names on the lower two and ink on the upper two |
| Plates, kg | 25 `#1E2020`, 20 `#FF5330`, 15 `#B92F0E`, 10 `#FFB9A6`, 5 `#5B615E`, 2.5 `#A9AEAB`, 1.25 `#F6F7F5` (the lighter the plate, the lighter the grey). Competition has its own, with 15 `#F2C230` |
| Weight lifted | `LiftedPalette`: water `#151616`, ripples `#262929`, the newest `#4A271D`, letters white with sides `#43170D` to `#FF5330` |
| Plate text | Ink on the light plates: 10, 2.5 and 1.25 in Zenith, 15, 5 and 1.25 in Competition. White on all others |
| Running workout | Filling of a break `#B3380F`. Open part of the current exercise in the progress line `#FFB9A6` |
| Covers | Tables `COVER`, `TILE`, `SHAPE` and `LOOK` in [plan.html](design/prototypes/plan.html), see 7.2 |

## 3. Type

Archivo, one variable font, bundled with the app. "Wide" is width 118 at weight 800, set with `fontVariations`.

| Role | Size | Weight | Used for |
|---|---|---|---|
| `ZText.clock` | 72 | wide | The time of a break, which scales to its place instead of with the system text size |
| `ZText.number` | 40 | wide | The one number a screen is about |
| `ZText.numberWord` | 20 | 650 | A word behind that number: "max" |
| `ZText.total` | 34 | wide | The total above the sun and mountain of "All" |
| `ZText.lifted` | 92 | 900, width 100 | The block letters of "Weight lifted". Part of the picture: scaled to fit it, not with the system text size |
| `ZText.title` | 28 | wide | Page title, workout name (also on the cards of Home), figures on cards |
| `ZText.heading` | 22 | wide | Sheet title, exercise name in a header, workout name in the list, stepper value |
| `ZText.label` | 17 | 750 | Card title, button, value in a row |
| `ZText.name` | 17 | 650 | Name in a row |
| `ZText.body` | 17 | 400 | Reading text, settings |
| `ZText.small` | 15 | 400 | Second line |
| `ZText.smallStrong` | 15 | 650 | Chips, small buttons, segments |
| `ZText.tiny` | 13 | 400 | Weekdays, chart axes, tab labels (650, selected 750). Nothing is smaller |

- **TY1** Only these roles are used. The only other sizes are the number in a medal (scales with the medal) and the weekly goal at first start (88 wide).
- **TY2** The drawings contain a few odd sizes. Build them like this: weight in the weight sheet 40, not 44; numbers in the reps sheet `heading`; plate numbers `label`.
- **TY3** Numbers that change in place use tabular figures, so nothing jumps.
- **TY4** Names wrap to two lines, then end with "…", in the half-width tiles on Home to three. In the list of exercises they take up to four with text above 130%, so that variants can be told apart. Numbers and units never wrap or get cut. When space is short, the name gives way.
- **TY5** Page titles and names are sentence case. Nothing is all caps.

**Keyboard.** The pages give way only to the keyboard of one of their own fields. Android can go on reporting that of another app.

**Large text.** The system text size is respected up to 200%. Above that the text of the whole app stays at 200%, also in sheets, notes and dialogs.

- **TY6** `number` and `title` grow to 130% at most, everything else to 200%.
- **TY7** From 130% on, half-width tiles stack to full width, and a row's value moves below its name. `hasLargeText` in `lib/ui/text_scale.dart` tells it. Do not measure a large size: Android enlarges it less than the setting, and from 100 on not at all.
- **TY8** Heights in chapter 4 are minimums. Rows, buttons and headers grow with their text. No fixed height may cut text.

## 4. Sizes

| What | Size |
|---|---|
| Page margin on both sides | 12; cards side by side reach the screen edges, also for touches |
| Gap between cards | 10 |
| Padding inside a card | 18, in half-width tiles 16 |
| Header | 68, in a running workout 60 with the progress line below |
| Tab bar | 80, plus the safe area where it is larger |
| Running bar above the tabs | 76 |
| Main and second button | 56 high, corner 28 |
| Small button | 44 high, corner 22 |
| Header button | 48 circle |
| Stepper button | 44 in rows, 52 in sheets about one number |
| Segments, chips | 44 high, corner 22 |
| Row | 68 with a picture, 52 without. Sheet and settings rows 56 |
| Card, top corners of a sheet | corner 28 |
| Card of the open exercise in a running workout | corner 28, 12 from both sides. Rows beside it 60 high, corner 20, 8 apart |
| Text field, filled row inside a card | corner 16 |
| Icon square in a row | 48, corner 12, icon 26 with lines of 2.2 |
| Cover | corner is a quarter of the width, 24 at most. Sizes 48 in rows, 56 on Home, 116 on the workout page |

- **SZ1** Every touch target is at least 44 × 44. The visible shape may be smaller, the target may not.
- **SZ2** Depth comes from colour. Only these cast a shadow: header circles (`0 2 10`, ink 8%), the note (`0 8 24`, ink 30%), covers at 116 (`0 8 18`, ink 24%), the cover on the page of every time (`0 4 10`, ink 20%), stacked workout cards and folder pockets (as measured), the menu of the kinds of sets (as the note), medals, the card of the open exercise, a row that is being moved, the running bar with its tab bar, plates and plate buttons. The gold circle on Home and gold marks and frames glow softly (CO7).
- **SZ3** Content is at most 480 wide and centred on wider screens. The layout must work from 320 on.
- **SZ4** The last card can always be scrolled fully above the tab bar, the running bar and a fixed bottom button.

## 5. Components

Screens are built from these components. A screen must not draw its own button, sheet, chip, field, row or note. See PR7.

### Buttons

- **BT1** One `ZButton` of kind `main` per screen, black, full width of its card. On a night card of Home, where the picture reaches behind it, it is white. In dark it is white on every card but an orange one. It stands inside the card it belongs to, or fixed at the bottom of the page on `page` colour with a 1 px `line` above.
- **BT2** `second`: `page` colour on white, white at 92% on a coloured card.
- **BT3** `training`: orange, only inside a running workout.
- **BT4** `quiet`: no fill, always below the others.
- **BT5** A button that cannot be used yet is `line` coloured and says what is missing: "Give it a name". It never just greys out.
- **BT6** Dashed outline means empty or not reached yet: "Add exercises", open discs. An open medal shows how far it is as a ring of stripes instead: one for each week or workout up to 13, else 40.
- **BT7** Pressed: scale 0.95 in 120 ms. No ripple. The running bar is joined to the tab bar and does not shrink: its background darkens instead.
- **BT8** Keyboard or switch focus: 3 px ink outline with 2 px distance, orange on the dark cards.
- **BT9** Discarding ("Discard workout") is in every sheet a `quiet` button with `danger` text, below the others.
- **BT10** One info button everywhere, `ZInfoButton`: the thin ring with an "i", 20, in `inkSoft` (`onNightSoft` on a dark card), without a fill or circle behind it, target 48. It stands beside the title or picture it explains and opens a sheet with that explanation, for an exercise its page. It never stands where a short word on the page would do.
- **BT11** One button for more everywhere, `ZMoreButton`: three dots side by side, never one above the other, 24, in `ink` (`onNight` on a dark card), target 48. It stands at the right end of what it belongs to. On `page` and on a coloured card it is a header circle, in a row or on a dark card it has no circle. Its label says what it opens. It never hides a single choice: that one shows itself, as the timeframe does ("6m").

### Choices

- **GR7** Segments: two or three choices, always one selected.
- **CH2** Chips: a filter, one row that scrolls sideways. The selected chip scrolls into view. At most one chip row per screen.
- **CH3** Switch: 52 × 32, black when on. The whole row toggles it.
- **CH4** Radio mark: 24, for picking one of several rows. The whole row is the button.
- **CH5** Stepper: minus, value, plus. Holding repeats after 400 ms, then every 80 ms. The button at the end of the range is disabled, not hidden. Minus and plus have the same grey circle, also in a row per set. A screen reader hears what they change, for example "Less weight, set 2", and for counts "Fewer": "Fewer reps, set 2", "Fewer sets".

### Page and header

- **HD1** Tab pages: title at 20 from the left, no back arrow. Other pages: back arrow on the left without a fill, title beside it, one circle on the right at most.
- **HD2** No page title when the first card already shows the name (workout page, past workout, finish).
- **HD3** The timeframe circle is always top right on Insights pages. It opens to the left into "7 days / 4 weeks / 6 months / All", 304 wide. In the first week of a history Insights offers "7 days / All". A choice, or a tap anywhere else, closes it. The chosen timeframe applies to all Insights pages and is remembered on this phone over restarts. Without a choice it is 4 weeks once the first workout is 28 days old, else 7 days. A choice the first week cannot offer shows 7 days and counts again later. "Clear all" forgets it. The chart of an exercise has the same button, which opens two by two with short choices (9.5).
- **HD4** Tabs: Home, Workouts, Insights. The selected tab has a black pill of 60 × 32 behind its icon. Tapping the current tab scrolls to the top. Pages opened from a tab cover the tab bar.

### Sheets

- **SH1** A page is for reading, a sheet is for changing one thing or choosing. Never a sheet on a sheet: the second one replaces the first.
- **SH2** Grabber, title, content, main button. White, top corners 28.
- **SH3** Changes apply at once. "Done", a tap outside, a swipe down and the back gesture all close the sheet and keep them.
- **SH5** **Saving, everywhere:** changing something that exists is stored at once and can be undone. A button "Save" is only on a sheet or page that makes something new (workout, folder, own exercise), or that holds one value until it is confirmed (a name, a set, body weight, workout time, the finish page). Undo is one note after the sheet or page is closed, "Push day changed", which brings back everything as it was when it was opened, and none if nothing differs. This holds for the workout page, an own exercise, Edit profile, the body weight of a past day and the sets and mood of a past workout. A setting that is one tap is undone by tapping back.
- **SH4** With the keyboard open, the field and the main button stay visible. Taller than 90% of the screen: the content scrolls, the button stays.

- **SH6** Work that takes longer keeps its sheet open: the button says "One moment" and no button can be used until it is done. Closing the sheet does not stop the work, and what came of it is said all the same. A button that still misses something says what ("Enter the address"), and stays off. A problem stands above the buttons in `danger` and is read out.

### Notes and problems

- **NT1** `showZNote`: black pill above the tab bar or bottom button, also the one of a sheet. With Undo 5 s, otherwise 3.5 s. A new note replaces the old one.
- **NT2** Deleting happens at once and shows Undo: "Push day deleted". Nothing asks "Are you sure?". Exceptions: finishing early or discarding a running workout, and deleting an own exercise, which changes workouts.
- **NT3** An action that failed shows a note with what did not work: "Couldn't save the backup". What the user entered stays on screen.
- **NT4** Content that could not be loaded shows `ZProblemCard` in its place, with "Try again". The rest of the page works.
- **NT5** No spinners below 300 ms. After that, cards appear as empty shapes in their own colour, without shimmer.
- **NT6** If the stored data cannot be read at the start, the page shows the problem card "Couldn't load your workouts" with "Try again" and, quieter, "Save a backup" and "Restore a backup". Saving shares the database file as it is, with the pictures if it can be read. Restoring asks first ("This replaces everything in the app." with Choose file and Cancel), as there is nothing to compare with, and a failed restore leaves the file. An unreadable file is never shown as an empty app or a first start. A damaged file is found by a read-only look at its header and tables before it is opened for writing, and is not opened then: Android would delete it.

### Rows

- **RW1** Order: picture, name with second line, value or pill, arrow. An arrow means that it opens something. A pencil means that it can be corrected.
- **RW2** 1 px `line` between rows, none above the first or below the last.
- **RW3** The change pill is peach for an improvement, grey for "Same" and for less. Less is never red. On the page of every time of a workout (9.8) the pill is 28 high, and less is white with a `dashed` outline.

### Muscle figure

- **FG1** Only where muscles are the subject: Volume card on Home, volume page, strength page, exercise info, own exercise, first start.
- **FG2** Hands, feet, knees, neck and head are never coloured. The forearms are a muscle of their own on both sides, and the upper trapezius on the front belongs to Back.
- **FG3** Where muscles can be tapped, the target is the shape plus 11 px around it. The front shows chest, shoulders, biceps, forearms, core, quads, calves, and of the back the trapezius and a narrow strip. The back shows back, shoulders, triceps, forearms, glutes, hamstrings, calves and a narrow strip of the core. Every coloured part can be tapped, on both sides.
- **FG4** Every figure has a text label with the same content: "Chest 62 reps, Back 107 reps, …".

### Charts

- **GR1** Bars: 6 px gap, with many bars a third of the space, corner a third of the width, 3 px minimum height, one colour. The chosen span is orange, everything before is dark (the volume page over six months and longer: only the newest bar). On orange cards the chosen span is white.
- **GR2** The usual band is white behind the bars, with the key "usual 24 to 33" below.
- **GR3** Lines: 3 px, round joints, a filled dot at the end.
- **GR4** Dragging across bars selects one and updates number, name and date above. Every value can also be reached with screen reader swipes.
- **GR5** Two or three axis labels at most. No grid except the horizontal lines on the strength page.
- **GR6** Never an empty chart and never "+0%". Too little data shows the words of chapter 6.
- **GR7** A break is a long time without an entry of the thing a chart shows, also after the latest one up to today: six weeks or more, or four times the usual time between two entries where that is longer, but half a year always is one. What is usual is judged by all entries, not only by those in the timeframe. No line runs across a break as if there were values. The large charts of an exercise, a workout and body weight fold it (`foldNight` on a dark card), the others leave a gap or dots. Bars that show nothing, the calendar and the artwork stay as they are. On the page of every time of a workout two breaks fill their whole gap, from just after the last value to just before the next one, not 46: one exercise that was left out while the workout went on, and lifting that paused while the workout was still done without weight. A wider fold has more pleats of about the same width, an even number, at least four.

## 6. Wording

Simple English, no exclamation marks, no emoji. All formatting comes from `lib/domain/wording.dart`.

| Case | Text |
|---|---|
| Every set the same | `4 × 8, 62.5 kg` |
| Reps differ | `8, 8, 8, 7 reps, 62.5 kg` |
| Weights differ | `4 sets, up to 62.5 kg` |
| One set | `40 kg × 8` |
| Weight added to the body | `+12.5 kg`, in the fields and everywhere a set of a bodyweight exercise is written |
| No weight | `4 × 8` and `8 reps` |
| Cardio | `10:24, level 5`, planned `10 min` |
| Part of an exercise | `2 of 3 sets` |
| Weight | Rounded as in UN5, at most two decimals, no trailing zeros. Always with its unit, except in a column headed `kg`. Body weight always has one decimal |
| Thousands | `3,834` |
| Half sets | `12.5 sets` |
| Day | `Today`, `Yesterday`, else `Sat 19 Dec`. The year only for past years: `19 Dec 2025` |
| Durations | `48 min`, `2 h 46 min`, clock `1:12` |
| Volume compared | `More than usual`, `Your usual amount`, `Less than usual` |
| Too little data | `No comparison yet`, `Not trained lately`, `Not yet`, `Repeat an exercise first` |
| Helping muscles | `Helps, counts half` |
| Strength measure | `max`: `76 kg max` as the big number, `max 76 kg` in a list. Explained once, below the list of Strength: `Max is what you could lift once, estimated from weight and reps` |
| Change | `+2.5 kg`, `−2.5 kg` (a real minus), `+2 reps`, `Same`, `First time` |
| Times of a workout | `17 times since August`, from 11 months back `since August 2025` |
| Singular | `1 set`, `1 rep`, `1 workout`, `1 exercise` |

- **WD1** The app is called Zenith. "Workout Tracker" and "Workout Logger" must not appear anywhere.
- **WD2** Muscles always in this order: Chest, Back, Shoulders, Biceps, Triceps, Forearms, Core, Quads, Hamstrings, Glutes, Calves.
- **WD3** A workout is a "workout", both as a plan and when done. The words session, template and routine never appear on screen.

## 7. Shared logic

### 7.1 Muscle groups

The database keeps its 26 finer groups. They are only added up for display:

| Shown | Stored |
|---|---|
| Chest | chest |
| Back | back, lats, lowerBack, trapezius |
| Shoulders | shoulders, frontDeltoids, lateralDeltoids, rearDeltoids, rotatorCuff |
| Biceps | biceps |
| Triceps | triceps |
| Forearms | forearms, forearmFlexors |
| Core | core, abs, obliques |
| Quads | quads, adductors, legs |
| Hamstrings | hamstrings |
| Glutes | glutes, abductors |
| Calves | calves |
| None | cardio, na |

- **MU1** A helper that falls into the same shown group as the main muscle is dropped. Several helpers in one shown group count once.
- **MU2** Equipment: Barbell, Dumbbell, Machine, Cable, Bodyweight. Kettlebell and Plate become Dumbbell. Resistance Band and Band become Cable. None, Medicine Ball, Gymnastics Rings and Gripper become Bodyweight. In the own exercise form the last one is called "None".
- **MU3** Four muscles have parts. They are not stored: Chest (Upper chest, Chest), Back (Lats, Middle back, Lower back, Traps), Shoulders (Front, Side, Rear) and Core (Abs, Obliques). A bundled exercise works one part of each of these muscles most, the one with the strongest `muscle_activation`. Exceptions: chin-ups, chest to bar and towel pull-ups are lats; the data has no upper chest, so incline presses, Decline Push-Up and Smith Machine Reverse Grip Bench Press are named; shoulders take the strongest of the three deltoids, else rear as a helper of a back exercise and front everywhere else; a core without abs or obliques is abs. Own exercises and cardio have no part.

### 7.2 Covers

A cover is the picture of a workout, drawn from its exercises and sets. It is used everywhere the workout appears.

- **CV1** The algorithm is `cover(style, w)` in [plan.html](design/prototypes/plan.html). The port must give the same paths as all 49 cases in [covers.json](design/data/covers.json), with a tolerance of 0.01.
- **CV2** Input: style, colour, and for each exercise its muscle family, number of sets and first reps. Families: Biceps, Triceps and Forearms → arms; Quads, Hamstrings, Glutes and Calves → legs; the rest as named; cardio has its own shape. An exercise without a muscle uses core.
- **CV3** No exercises: the ghost cover at 38% opacity.
- **CV4** New workouts rotate: style mosaic, horizon, rings, bloom, thread, braid; colour orange, peach, steel, night, white. Workout number n takes entry n of both lists, starting again at the end.
- **CV5** A finished workout keeps the style, colour and sets it was done with. Changing the plan later does not change its history.
- **CV6** A workout can have an own picture as its cover, for this workout only. It takes the place of the drawn style everywhere the cover appears, cropped to a square from the middle, with the same corners, hairline and shadow. The colour stays and colours the card. While the cover is built up, the picture is uncovered from the bottom to the top, set by set, and the rest shows at 25% opacity. A finished workout keeps its picture (CV5), and a copy of a workout has it too. A missing or broken file shows the drawn style. Pictures are shrunk to 1024 on the longest side and stored without place or other metadata, and backups hold them.
- **CV7** Two styles are made of strands and are not in the prototype. Their colours follow the exercises as in the others.
  - **Thread:** one line that makes a loop for each set. Loops are taller for large muscles (legs, back, chest) than for small ones (shoulders, arms, core). Up to 7 sets are one line, up to 16 two, up to 33 three, more are four. The far half of a loop is 42% mixed with the ground, ink on orange. Only cardio is a wave for each exercise.
  - **Braid:** each exercise is a band with a stripe for each set. Neighbours change places, over and under in turn. Where stripes would be finer than 3 of 100 the band is whole. Cardio alone has four stripes.
  - While the cover is built up, each loop or stripe is drawn from left to right.

### 7.3 Volume

- **VO1** Volume is reps, so sets × reps. Counted: the reps of all completed sets of strength exercises other than warm-ups (ST11), in rolling blocks of 7 days. The newest block ends today. Cardio never counts.
- **VO2** The main muscle gets all reps and each helping muscle half of them. "All" counts each rep once, not the sum of the muscles.
- **VO3** In kg: reps × weight, with the same shares.
- **VO4** 7 days shows the newest block. 4 weeks shows the average of the newest 4 blocks, 6 months of the newest 26 (182 days, as far as a change looks back). Blocks before the first workout are not part of the average, so a shorter history is divided by its own blocks, at least one.
- **VO8** "All" is everything since the first workout, cut into calendar months up to 36 months, quarters up to 120, then years. A value "a week" is divided by the real weeks since the first workout, at least one; the value of a period by its own weeks. It has no usual and names the busiest period. Changes of strength and body weight are measured from the first value.
- **VO5** Usual is the average of the four blocks before the oldest block shown, 15% either way and at least 10 reps. Both ends are rounded to 10 reps, or to 100 in kg and lb. The amount itself is compared unrounded and shown in whole reps. 6 months has no usual and names the busiest week instead.
- **VO6** If the average of those four blocks is zero, or the history starts after the first of them, it says "No comparison yet". If nothing was trained in the shown span either, "Not trained lately".
- **VO7** "Less than usual" on the overview names two muscles at most, then "and 2 more".
- **VO9** The view of the Volume tile on Home follows the latest day with strength sets within the last 7 days. That day's reps count by main muscle. Legs are quads, hamstrings, glutes and calves, the upper body is all others. With 70% or more in one of the two, the tile shows that part close, else the whole body, as without a set in 7 days. Of a close part it shows the front or the back, whichever has more of that day's reps, a tie is the front. Front: chest, biceps, core, quads. Back: back, triceps, hamstrings, glutes, calves. Shoulders and forearms are on neither side. A close view counts the reps of the last 7 days whose main muscle is in the part. The tones stay those of the last 7 days.

### 7.4 Strength

- **ST1** Estimated one-rep max: weight × (1 + reps ÷ 30), from two reps on. A single rep counts as the weight itself. The best set of an exercise in a workout counts.
- **ST2** The gain in a timeframe compares the last value with the last one at or before its start. If there is none, with the first value.
- **ST3** The curve of an exercise is its gain in percent since its first workout. "Overall" is the average of all exercises (of a muscle) on each day, each as its value against its first workout, unchanged before it, so that a new exercise makes no step. Its gain in a timeframe is (100 + end) ÷ (100 + start) − 1, not the difference of the two.
- **ST4** An exercise belongs to its main muscle only. A chip appears only for muscles that have data.
- **ST5** The axis of the waves has lines at round percents (5, 10, 25 or 50 by the largest gain or loss), up to the highest wave. The axis of other strength lines is the maximum rounded up to 20%, at least 20%.
- **ST6** Exercises done without weight are left out of strength, but see ST10. Their own page shows "Most reps" instead of the one-rep max. Where weight was added only sometimes, that page and the page of every time follow the weight only if the latest time and at least half of the times shown had weight, else the reps with all times in it. A time without weight is then a gap, never 0 and not weaker. Added weight is written "+10 kg". The page of an exercise with the body weight has both views instead (9.5).
- **ST7** New best: the heaviest completed set is heavier than in every earlier workout, also as it is written (UN5). The first time an exercise is done is not a new best. Adding weight to an exercise that was always done without is one, shown without the weight before. On assisted pull-ups, chin-ups and dips the weight is help, so they have no new bests and no great jump.
- **ST8** The waves of the page: for each muscle the exercise done most often in the timeframe (ties by sets), five at most, filled up with the next most done when fewer than three. With a muscle, its own, five at most. Only exercises done twice, once anything was. Without a muscle all others are faint lines. All share one scale.
- **ST9** A wave is sampled along the timeframe and smoothed, and the hill is the average of those very curves. In a long time without an exercise (GR7) its wave is only dotted. "Overall" and the hill are broken only where every exercise that had begun rests. A break of all training (GR7, judged by all workouts) takes 46 instead of its real length, and dates, scrubbing and the glide between timeframes follow this axis. The hill is folded there, as high as on both sides. The waves of single exercises cross it in dots of their colour with a dark edge, "Overall" as a line stops. "5 months off" stands below in bold, a date that would touch it goes. One exercise alone has only the dots and the words. After the latest workout the fold is at the right edge and the waves end before it. A day dragged onto a fold is said as "5 months off". The line on the Strength card of Insights stops and starts again around a light fold.
- **ST11** A strength set is a normal set, a warm-up or a wind-down; cardio has no kinds. A warm-up counts for nothing: not the number of sets, volume, weight lifted or the pieces of a cover. A wind-down counts for those and nothing else. Only normal sets give the estimated max, the strength pages, new bests, great jumps, medals for a weight, "Best 80 kg" and the weight a new exercise starts with. For the week, minutes and moods a workout counts whatever it holds. `lib/domain/set_kind.dart` decides it.
- **ST10** Once a body weight was entered, pull-ups, chin-ups and dips count it: body weight and added weight together are what is lifted, also without added weight. On the assisted machines it is the body weight less the help. It is the body weight of that day or the last one before, for earlier workouts the first one. The list says so below, and on assisted machines below the number of the exercise stands "with body weight". The stairs and line of an exercise show only the added weight; its page has the switch of 9.5, the page of every time follows weight or reps by ST6. New bests, medals and the pages of a workout count the added weight only. Help on an assisted machine is not lifted weight: its sets add 0 kg wherever kg are added up, and still count as sets and reps.
- **ST12** The rings of 7 days. The week is the last 7 days, today counted, the 8 weeks before are 8 blocks of 7 days. An exercise done in the week compares its best estimate with the average of its best ones of the blocks in which it was done, without any with the last one before. A first time has no gain and is in no average. A muscle is the average of its exercises of the week (ST4), without any it is on the line. Earlier rings: one for each 4 full weeks between the first workout with weight and the 8 weeks, 6 at most, evenly spread, the average of all exercises of the muscle that have a value before the week, each as it was then (before its first one, that one) against its average. A muscle without any goes with the average of the others. Dot: great jump (CO7), else new best (ST7), else trained, also without weight, else not trained, at most one great jump.

### 7.5 Changes and history

- **HI1** Change since last time compares, exercise by exercise, with the latest earlier time of the same workout (plan) that had the exercise, and only if there is none with the latest earlier time in any workout. "First time" only when there is none at all. The past workout, Finish and the page of every time use this one rule. The header names the day, "Change since 9 Dec", when all rows compare with that day, else "Change since last time". First the weight of the heaviest set, equal when it is written the same (UN5); a change of weight is the difference of the two written numbers. If that is equal, the total reps, of as many sets as were done now. For cardio, the time.
- **HI5** Where two weights of one exercise are shown with a change, the change is the difference of the two numbers as they are written, in the shown unit ("101 to 103 kg", "+2 kg"), "Same" when they are equal, never a percent. Percent is only for averages of several exercises, for muscles and for the waves, whose axis is percent. Where the weights behind them are written the same, these say "Same" too.
- **HI2** "This week" is Monday to Sunday. "Last 7 days" is rolling. Never mix them up.
- **HI3** Achievements are five kinds, all worked out from the history, nothing stored. Of each kind all reached ones are shown and, except of new bests, the next open one.
  - New bests (ST7), each with how many its exercise has had so far (the medal has a ring for each), and the number of all.
  - Weeks in a row: calendar weeks that reached the weekly goal. The running week counts once reached and does not break the row before it is over. 3, 7, 13, 26, 39, 52, then every 26.
  - Workouts: 1, 10, 25, 50, 100, then every 100.
  - Times the body weight, in quarters from 0.5: the heaviest set of a barbell or dumbbell exercise against the latest body weight of that day or the 14 days before; without one the workout does not count. Of several quarters first reached on one day only the highest is listed. The open one lies above the heaviest such set so far, names its exercise and the kg needed, or asks for a body weight when the latest is older than 14 days.
  - Weight lifted in all: 10, 50, 100, 250, 500, 1,000 t, then every 1,000 t.
- **HI4** Workouts per week: number of workouts divided by the weeks since the first one, one decimal.

Everything in 7.3 to 7.5 is tested against [sample_history.json](design/data/sample_history.json) and [expected_insights.json](design/data/expected_insights.json). "Today" there is Tuesday, 22 December 2026.

### 7.6 Suggestions on Home

- **SU1** Candidates: every workout outside folders, and workouts in folders that were done in the last 30 days. If that leaves none, all workouts are candidates, so that Home is not empty after a long break. A workout without exercises is only suggested if all are without. Never done ones first in list order, then the longest ago.
- **SU2** A workout whose first main muscle was trained today or yesterday moves behind all others.
- **SU3** Only the first card says why: "Chest and shoulders are rested", with the main muscles of its first exercises, two at most, and only if none of them was trained in the last two days. All others say "Last trained on Saturday", "Last trained yesterday", from 7 days on "Last trained 2 weeks ago".

### 7.7 Weights and units

- **UN1** Stored in kg, always. Converted only for display and input. An untouched value is never converted back and saved again.
- **UN2** Steps in kg: barbell 2.5; dumbbell 2, up to 10 kg 1; machine 5; cable 2.5; bodyweight 2.5. In lb: 5 for all, dumbbell up to 25 lb 2.5. Minus, plus, wheel and ruler stop at the multiples of the step. A dumbbell stops at the sizes of the gym instead (Profile, Gym equipment): one step up to 10 kg (25 lb), one above, the heaviest one, and odd sizes such as 28.5. Above the heaviest one it goes on in the larger step.
- **UN3** Bars and plates: 20 kg bar with 25, 20, 15, 10, 5, 2.5, 1.25, of which 15 is off until switched on in Profile. In lb 45 bar with 45, 35, 25, 10, 5, 2.5. Only the plates switched on in Profile are offered and used. A T-bar row and the landmine exercises have the same bar with one end on the floor, so their plates count once. The bar of a Smith machine and the own weight of a machine are not counted, as they differ from gym to gym. On a bar and a machine the heaviest are inside, on the loading pin at the bottom, then the lighter ones. The plates show the written weight (UN5). A weight that cannot be loaded shows the nearest lower load and keeps its number. The empty bar of the other unit, 20 kg seen in lb or 45 lb seen in kg, is named as it was used: "No plates, bar 20 kg".
- **UN7** Plates that were tapped stay as they are: three taps on 20 are three 20 kg plates, and two on 10 do not become a 20. Only their order is by size: 20, 10, 20 shows 20, 20, 10. They are kept for the exercise until the workout ends or the app is closed, and shown as long as they weigh what the set shows. Any other weight (plan, last time, wheel, minus and plus) is worked out with the fewest plates. A tap on a plate button, or on a plate of the bar, goes on from what is on the bar. They also tell whether a machine is loaded on both sides or on one.
- **UN8** A barbell can be set to 5 kg or 10 lb at the least, never to 0, as there are lighter bars than the usual one.
- **UN4** Bodyweight exercises start at 0 kg, so weight can be added. At 0 the text leaves the weight out.
- **UN5** A training weight is written rounded, in lb to the nearest 0.5 and in kg to the nearest 0.25: 60 kg is 132.5 lb. This counts everywhere: plan, running workout, notification, history, records, medals and screen readers. Changes such as "+5 lb" are the difference of the written numbers, so that no two numbers contradict each other. The stored weight is not rounded (UN1). Volume and body weight keep their own rules.
- **UN6** A value beside the steps, such as 132.5 lb, moves to the next one in that direction: plus gives 135, minus 130. A wheel shows it in its middle until it is left, a ruler shows it between two lines.

### 7.8 Mood

`lib/domain/mood*.dart`. Only rated workouts count. No average and no overall verdict is ever shown.

- **MD1** A change sets the last 7, 28 or 182 days against the same before. "All", or a timeframe that holds the whole history: the last 91 days from 182 days of history on, 28 from 56 on, else its half. Both sides need two moods. A difference of the means of 0.25 is "Brighter" or "Darker", else "Steady".
- **MD2** Columns: days up to 31 days, weeks up to 190, then VO8.
- **MD3** Darkest or brightest stretch: columns at least 0.42 from the usual, three workouts or more, under 70% of all. Biggest drop or lift: 0.7 between two columns of three workouts each, not between days. Good or great four times in a row, unless mostly inside the brightest stretch. The card names the darkest stretch if it is brighter since and the stretch ended under 200 days ago.
- **MD4** By weekday and by time of day (before 11, before 16, later): from 20 rated workouts and 3 in a group. Named from 0.2 off the usual.


## 8. Motion and touch feedback

| What | Duration and curve |
|---|---|
| Page opens | 240 ms ease-out, from 28 px to the right, fading in. Back uses the platform gesture |
| Strength and Mood on "All" become their page | 620 ms, back 460 ms: the card flies and grows, its waves or mouths move to their places on the page, its words fade out in the first third, the page around it fades in, what is below the card comes last. Not with large text (from 130%), then as any page. A swipe back moves the page as usual |
| Sheet opens | 250 ms ease-out, from below |
| Body of the Volume tile on Home changes its view | 800 ms ease-out, the tones blend along. Only when it is seen, never again for the same view |
| Note | 220 ms ease-out |
| Timeframe circle | 320 ms with slight overshoot |
| Cards on Insights after a new timeframe | 320 ms `(.2,.9,.3,1)`, 50 ms apart |
| Plate or disc drops in | 350 ms `(.3,1.4,.6,1)` |
| Folder opens | 420 ms |
| Workouts and folders make room for a carried one, and it lands | 250 ms, slows down |
| Number wheel after a flick or tap | 200 ms, slows down |
| "New best" below the name and its small medal | 220 ms fade |
| Card of the open exercise changes its height, break begins or ends, cover shrinks into the header | 420 ms with slight overshoot |
| Exercises fold into a list to be moved, and back | 280 ms, slows down |
| The body weight chart goes to another timeframe, and its card for today folds | 900 ms `zoom`, `glide`: starts and ends softly |
| Finished cover | See screen 9.2 |

- **MO1** Motion shows where something comes from or that something was reached. Nothing loops, nothing moves while the user reads. The only exceptions are the rest line, the cover that sinks with the rest on Home and the cardio clock.
- **MO2** With "reduce motion" every screen shows its end state at once. No replacement effects.
- **MO3** An animation never blocks input. A tap skips it.
- **MO4** Haptics: light on each step of a wheel, ruler, stepper, knob or strip of minutes, a softer selection click for each plate of the weight stack, as many pass by; medium when a set is logged, when the workout clicks over to another exercise, when a card on Home is held and when an exercise, workout or folder is picked up to be moved; light when a moved one changes places; strong when rest ends (if switched on) and when a workout is finished. None anywhere else.
- **MO5** While a ruler rolls, the number beside it is the line under the mark, and a light tick goes with the lines that pass. The value that counts is the one it stops at: that one is saved and read out, also when the page is left while the ruler still rolls.
- **MO6** Text never changes its size letter by letter while something moves. The engine keeps a picture of every letter for each size, and with too many of them the screen hangs and all text can vanish for a moment. What gets larger or smaller with text in it moves as a picture (`filterQuality` of `Transform.scale`), and text on solids goes through `SolidCanvas.flatAround`.

## 9. Screens

Each screen lists its pictures and what they do not show. `workout--options` means [design/screens/workout--options.webp](design/screens).

### 9.1 Running workout

Pictures: `workout-start`, `workout`, `workout-rest`, `workout-weight`, `workout-different-weights`, `workout-moving`, `workout--options`, `workout--switch`, `workout--cardio`. The prototypes of the same names show the behaviour and win over the text sheets for motion.

**The window**

- One dark card stands still and the exercises roll through it. The exercise before it is a row above the card, the following ones are rows below it, then "Add exercise". The card always shows exactly one whole exercise.
- **Between two exercises:** the filling and the buttons of a break roll with their own exercise, also while the finger is still down. Two buttons of the same kind, such as Log set, stand still and change half way.
- **Notches:** 170 px of finger movement for each exercise. The list follows slowly at first and pulls back until 0.6 of a notch, then it clicks over with a medium vibration. Let go earlier, it springs back. A flick (over 0.9 px per ms and at least 70 px) moves exactly one exercise. A long slow drag can pass several, one click each. The card shrinks by up to 4.5% between two exercises. Movements below 22 px do nothing. The constants of the prototype are the reference, except these three, which are longer against accidents.
- A tap on the name on the dark card opens the page of the exercise (9.5) above the workout. Read out as "Bench press, open exercise".
- A tap on a row rolls it into the card. Every row can be reached this way without dragging (AX3).
- **Height:** the card is as high as its sets need. If all sets do not fit above the bottom edge, logged ones fold into one row "3 sets done", then following ones into "and 2 more". The active set, its fields and the button are always complete: with large text the large cover gets smaller or goes, and a later card moves up over the row above it. A tap on such a row unfolds it, the card then scrolls inside. With very large text the card scrolls inside as well.

**Start and header**

- A new workout starts with its cover (large), name and "5 exercises, about 50 min" above the first exercise. The header then shows only the time.
- With the first logged set, or when scrolling down, cover and name shrink into the header. Scrolling back up brings them out again as long as no set is logged.
- **The way back:** **Next** is the exercise with the break, else the one with a running cardio clock, else that of the set logged last while it has open sets, else the unfinished one that follows. Before the first logged set and when all is done there is none. While another exercise is open than the next one, cover, name and time in the header turn into a button: ink as high as Finish (touch 48), an orange circle with an arrow up or down, where the exercise is in the list, its name in one line with "…" and below "Set 3 of 4", for cardio "10 min". With a break "1:10, then set 3", and the rust shrinks behind as on the card. A tap rolls to it as a tap on its row does. The change takes 260 ms, with reduced motion it only fades. Dark mode: the colours of the open card. Read out as "Back to Bench press, set 3 of 4". Nothing is forced: any set can be logged anywhere, and that makes its exercise the next one.
- **Progress line:** one piece for each exercise, as wide as its number of sets. Done is ink, the current exercise orange on the darker peach (`#FFB9A6`), the others `line`. Read out as "5 of 13 sets done".
- Pulling down at the very top minimises the page. The pull starts after 32 px and only when it goes clearly down (1.5 times as far down as sideways). Let go, it minimises from a third of the way, or with a fling over 900 px per s after 40 px.

**Sets**

- Each set is a row in the card: number, weight and reps, and an arrow at the right end. A logged set is always a closed row with the grey check, also the last one and also in a finished exercise. The next set is open and has two large white fields, kg and reps, and above them "Goal" and "Last time" in small text. Last time is the set of the same kind and number within its kind, of the last workout started from the same plan that has the exercise with a logged normal set, else of the last one of any, and is left out if there was none.
- **Open a set:** a tap on a coming set opens its row in place, on a lighter ground: the two white fields and below them the small line "Warm-up", "Set", "Wind-down" (the chosen one filled) with a bin at the right end. The set that is up stays the same, the button still says "Log set 2". Its own row has the same arrow at the right edge as the other sets. The whole row is one button, "Set 2, change the kind of set", that opens and closes the small line below its fields. Only one row is open, another tap closes it. It is forgotten once its set is logged, removed or becomes the one that is up. A tap on a logged set closes the open row, and while a set is corrected, a tap on a later coming set goes back to logging and opens it, on the next one it only goes back. The open row is never folded away. Fields, wheel and pickers of a coming set work as above, what they set is stored at once. Rows are read as "Set 3, 60 kg × 8", with the expanded state.
- **Kinds of sets** (ST11): a tap in the small line changes the kind at once, moves no set and changes no value. The labels say what each counts: "Warm-up, does not count". The bin, "Remove set 3", is not there while only one set is left, and answers with "Set 3 removed" and Undo. Both ignore taps for half a second after a log, as the buttons do. A warm-up has a rising curve in its circle, a wind-down a falling one, only normal sets are numbered. An open warm-up or wind-down says its kind instead of goal and last time, plus "Last time 40 kg × 10" where it fits, and the button says "Log warm-up" or "Log wind-down". Other rows say the kind at the right end. "Add a set" below the last row adds a normal one after the last normal one and opens it. It is there while the card has room for it, else only in the options. "2 of 13 sets done", the progress line and "14 sets left" count every row. A logged set can change its kind too, also in a past workout.
- What is entered is always white on dark and large. Goal and last time never look like something to enter.
- A set whose plan has no weight starts with the weight of last time. A barbell done for the first time starts with the empty bar. The goal still names only the reps.
- **Fields:** dragging up or down turns the number, 48 px per step, with flick. The values above and below appear while it turns, as a white wheel over the field. A tap on the number or unit opens the weight, reps or level sheet. The level sheet is the knob (Cardio below) with minus, "Done" and plus. A long press does nothing.
- **Around the fields:** a finger that comes down on the row of the fields, between them or up to 12 px above or below never rolls the exercises or pulls the page. There a vertical drag does nothing, and the fields turn as above. While the white wheel shows it takes drags over all of it, also on the values above and below, and for 0.6 s after it has faded. Taps reach what lies under it.
- **Arrows:** the right end of a field (48 wide, over its full height) opens the wheel, and it stays. A drag turns it, a tap on the value above or below goes to it, a tap on the middle closes it. The prototype opens the sheet here.
- **Prefilled:** with weight and reps of the same set last time, by the way of the plan (9.4). A further normal set takes the last normal one of last time. Without a last time, and for a warm-up or wind-down without its own, from the plan. A repeated past workout starts with its own values. If all normal sets start with the same weight, the following ones take over a logged weight, else every set keeps its own. Reps are never taken over. A warm-up or wind-down neither passes its weight on nor takes one. What is changed on the set that is up and not logged yet is still there after the app was closed. It changes neither the plan nor "Goal". A set still to come can be changed ahead: weight and reps are stored at once and are what it starts with and what its goal says, a changed number of reps without a range. One whose weight was changed takes over no logged weight, the others, also those with only changed reps, do as before. This changes nothing about the plan.
- **Goal:** the weight the set starts with and the planned reps, "Goal 80 kg × 8". An exercise that climbs says "Goal 8 to 12 reps".
- **Rows outside the card** have the amount below the name, in the words of chapter 6: "4 × 8, 62.5 kg", "3 sets, up to 24 kg". An exercise with some sets logged has a dot for each set after it (9, 4 apart): filled is done, a ring is still to come, warm-ups and wind-downs count. Not for an untouched or finished exercise, nor in the dark row of a break or a clock. The text gets smaller first, the dots never wrap. Where the text would get under 12, "3 of 12 done" stands for both. Screen readers hear "1 of 3 done" once after the amount.
- **Start lighter:** the first workout after a break (9.6) has a peach card above the exercises: "Start lighter?", "You last worked out 4 months ago." and **As before** / **10% less** / **20% less**, 10% chosen at first. It changes the start weights and goals of this workout only, to the nearest weight the equipment has (UN2), never up, and a loaded bar not below the usual empty one. "Last time" stays real and the plan is never changed, so the next workout starts with what was lifted. Exercises without weight, cardio and assisted machines stay as they are: more help is another thing than less weight. A weight entered by hand stays when the choice changes. Added and switched exercises follow. The card goes with the first logged set, and there is none without a weight to change. While it is there the cover is in the header. It steps aside for an open sheet. From 160% text on it leaves out the sentence, which Home says too, and it scrolls in two fifths of the page at most.
- **While a cardio clock runs** no other exercise can be logged: its button is grey, and sets can still be opened and corrected. Paused or done, it is back.
- **Log set:** stores at once, starts the break, moves to the next set. After the last set of an exercise the next unfinished one rolls into the card.
- **Best:** below the name of a strength exercise, small and soft, "Best 60 kg" from the saved and the logged sets. While the weight on the wheel is a new best (ST7, and above every set logged before it) it says "New best" in `peach`, and a small still medal without a number (48) stands left of the options. Without a best before and with reps only, nothing. The medal is left out where it would break a word of the name.
- **Correct a set:** a tap on a logged set opens its row in place: "Logged 14 kg × 10" beside the check, the two fields and the small line with the kinds and the bin. A second tap closes it and forgets what was not saved. Nothing is stored by opening or closing. "Save set 1" is there only once a value differs, else the card has no button. No goal and no orange number. No break starts. While it is open the set that was up is a closed row, and a tap on it goes back to logging. A finished exercise has no set up: all rows are closed, with "Add a set" below, and a set added there is up as usual. Screen readers hear the row as "Edit set 1" with its values and whether it is open.
- When everything is logged, the card says "All sets done" with Finish workout as its button.
- **Great jump** (CO7): the check of its set is `goldMark` with a soft glow, and "+9% in 6 weeks" stands small and soft at the right of its line, left out where it does not fit. Worked out as if the workout was finished, after each logged or corrected set.

**Break**

- For half a second after a set was logged, or the clock was started, paused or resumed, the buttons of the card ignore taps, so that a double tap does not act twice.
- Only if "Rest timer" is on in Profile. The card closes into a small break card: name, large time, which set is next, "+30 s" (white at 16%) and "Skip" (solid white). An orange filling shrinks from right to left with the time. White text on the darker orange as drawn.
- **New best:** after logging one, the break card shows its medal above the time until this break ends: "New best", weight and reps, the gain and the day of the best before ("+2.5 kg since 9 Dec", left out after a time without weight), and beside them the turning medal (176), whose number falls onto the medal of the best before. After the last set of the exercise the exercise is named: "Bench press, 62.5 kg × 8". The filling then covers only the time and the buttons. In a low window or with large text the medal gets smaller, down to 96, then the whole part is left out. The entrance plays once. A drag on the medal turns it. "New best, 62.5 kg" is announced once (AX4). The medal stays on the card with the break. A set logged on the lock screen while the page was closed has no medal here.
- The break stays on the card of its set, after the last set on that of the next unfinished exercise. While another exercise is in the window, its closed row looks like a small card: dark, white text with the next set ("Set 3 of 3, 40 kg × 7"), the time on a small orange tile in place of the equipment, for screen readers "resting", and behind it the rust that shrinks as in the card. Other exercises stay usable. Logging a set replaces the single break, starting cardio ends it.
- At zero it vibrates once if switched on and the card opens by itself. Skip opens it at once. There is no break after the last set of the workout.
- **Switched off:** the card never closes, nothing counts down, nobody is asked about notifications, and the bar above the tabs shows the workout time.
- **Notifications** are asked for when the first break starts in a workout, once per run of the app at most. Started on the lock screen, they are asked for when the app is opened next. Without them everything else works, but Android shows no live card (9.10).

**Sheets**

- **Only closing:** while a sheet or the open wheel is there, a tap or drag anywhere outside only closes it. Nothing below reacts, the header included. Back, Escape and the arrow down close it first. A sheet can also be pulled down: the sheet of a value follows the finger and closes from a third of its height, or with a flick over 900 px per s after 48 px, and springs back else. Never while its content scrolls or a picker is turned. A screen reader finds only the sheet and a button "Close". The prototype leaves the page in use, this differs on purpose.
- **Darkening:** a sheet darkens everything behind it, header and status bar included, as strongly as the other sheets of the app. Only the exercise card stays bright, because its number changes while the sheet is used. The darkening fades and the sheet slides in and out together, at once with reduced motion. No blur. The open wheel darkens nothing.
- **Weight:** the card shrinks to name and fields, without a button, so that nothing looks usable that is not. The sheet has the picker for the equipment, and below it minus, "Done" and plus. The number stands in the card only.
- **Pickers:** pictures `weight-*`, there with their own title and number, which are left out in the workout.
  - *How they move:* barbell, dumbbell, weight stack, machines and loading pin are simple solid models, drawn by the app itself (`lib/ui/solid`), without a package. They stand still when nothing changes, and change at once with reduced motion. On a small phone they get smaller, so that Done stays in reach. The drawing of a bar, stack, machine or loading pin is as high as the sheet leaves, so that every control is in view, and the card moves up to make room. Where even the lowest drawing leaves too little, at very large text, the sheet scrolls and a control is cut in half: "Both sides" and "One side" if the plate buttons fit, else the first control below the drawing.
  - *Barbell:* the end of the bar with its plates and one button for each plate size of the gym. The plates sort themselves: a heavy one opens a gap behind the lighter ones and slides in. A plate button adds one per side, a tap on a plate takes that pair off. A screen reader takes the outer pair off. The buttons are in one row while each is at least 48 wide with 6 to 8 between them, else in two balanced, centred rows, heaviest first. They never scroll.
  - *Machine and cable:* the weight stack close to its pin. A swipe moves the plates past the pin with a selection click when the nearest plate changes, gliding at most three more plates on release. A tap picks one with touch feedback. What hangs on the pin comes down, the pin comes out, the plates move, the pin slides in, and what is chosen lifts off. "Exact", "+ 1.25" and "+ 2.5" add a small weight (in lb "+ 2.5" and "+ 5").
  - *Machine with plates:* the machine of the exercise, with its plates on: leg press, hack squat, Smith machine, seated calf raise, and a bar with one end on the floor for the T-bar row and the landmine exercises. Every other exercise shows one arm close up. What a hand turns or pulls is orange. Once the sheet of the picker is up, the lock closes first and then the weight comes down on it, as in the gym: handles turn the catches of the leg press and the hooks of the hack squat, the bar of the Smith machine turns into a hook, a lever holds the calf raise. A plate that goes on pushes it down a little. "Both sides" and "One side" stand below the plates. Changing it keeps the plates and changes the weight. The Smith machine and the bar on the floor have no such choice and say in a line what is counted. The models are in `lib/ui/training/machines`. The switch "This machine takes plates" stands above the picker of every machine, so that it is seen without scrolling, and is remembered for the exercise in the gym. It is on at first for the usual plate machines and off for all others.
  - *Dumbbell:* a dumbbell that rolls along a ruler and grows with the weight. The ruler stops only at the sizes of the gym (UN2), odd ones are orange. A swipe rolls it, a tap picks a size. A weight that is no size stands among them while it is chosen. Below it "For one dumbbell" and "Your dumbbells", which opens the sizes in a sheet over the workout.
  - *Bodyweight:* plates that lie on the foot of a loading pin, which hangs from a chain, from 0. The numbers are on their edges, a tap on a plate takes it off. "Your body weight is not included".
- **Reps:** 1 to 50 in rows of five, a tap picks and closes. Three rows show and a cut fourth, the others scroll. It opens with the chosen number in sight. Dragging there neither closes the sheet nor moves the exercises. More than 50 by turning the field.
- **Options** (three dots): Do later, Switch out for, Add a set, Remove a set, Add a warm-up, Add a wind-down, Remove from today (with Undo). The four about sets are not there for cardio.
  - "Remove a set" takes out the last set that is not logged, with Undo: "Set 3 removed". It is not shown when every set is logged or only one set is left. An exercise that is done with it gives way to the next unfinished one.
  - Any set can be removed, also a logged one, except the only one. A weight it passed on goes with it. A break ends when the set it follows is removed, or when no set is open anymore. Undo puts the set back at its place with all it had, and the break too if nothing else was logged or started since.
  - A warm-up goes before the first open normal set, a wind-down to the end. Each starts as the same one did last time, else like the last of its kind in the workout, else like the last normal set.
- **Switch out for** opens the exercise picker for one choice: a tap on a row takes it and returns. Without search or filter the list is "Closest to Bench press": the main muscle counts by far the most, then the helping muscles, a little the equipment, the same words in the name and how often and lately it is done, and above all what was switched out for it before (half as much after 90 days). Within the same part, and within the other parts of the muscle, the equipment takes turns: each further exercise with equipment that came before moves down a little, as the bench or the machine is often just taken. Cardio only replaces cardio, and what shares no muscle only moves up by switches (`lib/domain/similarity.dart`). For an exercise with a part (MU3) the list has headings instead: "Also for the lats", "Other back exercises" ("Back exercises" when the first is empty) and "Others", each in this order. Exercises done before show "Last time 30 kg × 10" as their second line. What is in the workout is left out of this list and says "In this workout" in a search.
- **Swap** keeps logged sets under the old exercise. If there are any, the new exercise is added after it instead. Each switch is noted: two in a row count as one, switching back counts nothing, and a discarded workout counts nothing.
- **Add exercise:** opens the exercise picker at once, in an empty workout, below the exercises and from the live card.

**Order**

- Every row of an unfinished exercise has the handle of the workout page. Picked up, the card folds into a row and all exercises become a list under the finger. The row follows the finger, the others slide (250 ms), the list scrolls at the edges. Let go, the row settles and the card opens again.
- Moved above the current exercise, it becomes the current one. Logged sets stay with their exercise. Finished exercises stay at the top and cannot be moved.
- **Do later** changes places with the next exercise. Not shown for the last one.
- With a screen reader: "Move up", "Move down". With a keyboard the arrow keys.
- The order, like every change here, counts for today. The plan changes only if the person says so on the finish page (9.2).

**Cardio** in the same card: 60 lines against the planned time, orange while it fills, over it they turn white from the start. Fields for time and level (1 to the highest level of the gym). Start, then Pause and Done. A tap on the time stops the clock and opens the time ruler. Done logs it. A logged one is a closed row with its check, without lines, goal or fields. A tap opens the two fields below it, "Save set 1" once they differ. An own exercise with "Log a level" switched off shows no level and is logged without one. Each cardio exercise has its own clock. Its closed row, while the clock runs or is paused, is dark like the card and 104 high: below name and time all 60 lines over its width, 28 high, orange up to now, white from the start over the goal, and the equipment on a square a little lighter than the row. In the card it takes no room of its own. It grows and shrinks in 250 ms, also with the way while the list rolls; while a row is moved all are short. Outside the card its row says "2:31 of 10:00", "Paused, 2:31 of 10:00", without a planned time only the time. It stays with its exercise when another one is looked at, and starting another one pauses it with its time.

**Leaving**

- **Finish** with open sets asks: "8 sets left. Only the sets you logged are saved." with Finish workout, Keep going, Discard workout. Discard asks once more: "Discard 5 logged sets?". With no logged set it offers Discard workout and Keep going only.
- **Minimise** (arrow down or back gesture) goes back to the tabs with the running bar.
- **Colour of the cover:** it fades from the top edge of the running bar into the card colour, and from the top of this page over 330 into the page ground, with no glow outside either. Orange, peach and white covers tint in `peach`, steel and night covers in grey; the bar turns solid orange when the rest is over.
- The screen stays on while this page is open.

### 9.2 Finish

Pictures: `finish`, `finish--keep`, `finish-short`, `finish-first`, and their states.

- **Opening:** the cover builds up set by set in the middle of the screen. Starts after 420 ms, each set takes 1500 ÷ sets ms, limited to 55 to 120. Then 750 ms pause, then it shrinks into the card in 600 ms while the page appears. A tap skips it.
- **Great jump** (CO7): the piece of its set is `goldMark` while the cover is built: rings the piece, mosaic the tile (ground ink), horizon the sun, bloom the outer petal of the exercise, thread the loop, braid the stripe. On the peach ground (white workouts, all but mosaic) `#DDB26A`. An own picture gets a frame of 5 in `gold` with a soft glow. Once the cover is complete the name gives way to the exercise and "+9% in 6 weeks", centred, and the pause is 1.6 s. The gold fades while the cover shrinks. With reduced motion no gold. "Front squat, plus 9% in 6 weeks" is announced once (AX4).
- Minutes can be changed (1 to 300). They start as the time from start to now, rounded up.
- **New best** shows the exercise with the largest gain in percent and "and 2 more", on the peach of its medal. Without one, "This week" takes the full width, see `finish-short`.
- **This week:** one disc per workout, the new one drops in. Goal reached says "Weekly goal reached". Above the goal it says "4 workouts".
- **First workout:** no comparisons, medal "First workout".
- A tap on the medal tile opens the medal in its sheet as on Achievements, where it is turned; with several new bests the one the tile shows. Nothing is saved by it.
- **A new medal** (times body weight, weight lifted, workouts but the first, weeks): Done saves and then shows it on a full dark screen, large to be turned, with its name, one line ("since August", "Romanian deadlift, 80 kg") and "Continue" to Home. Of several only the rarest, as on Achievements. Back does the same as Continue. If saving fails there is no such screen.
- Mood and note are optional. Tapping the chosen face again removes it.
- Body weight can be added for today. If there is one today it is shown and can be changed.
- **Change Push day too?** is a card above "How was it?", only if the plan still exists and something was arranged differently. Under the title stands "What is on counts from now on.", and each row says what its switch does: a set added ("5 sets instead of 4"), more warm-ups or wind-downs logged than planned ("1 more warm-up", with the values of today; with sets "5 sets instead of 4, 1 more warm-up"), an exercise added ("Add it"), removed ("Take it out") or switched ("instead of Bench press"). Sets not logged, other weights or reps and another order are no change. An added set or exercise counts once it is logged. One row per change with a switch, all off. Over four, "3 more" opens the rest in place. Read out as "Bench press, 5 sets instead of 4, change Push day" (`lib/domain/plan_changes.dart`). An empty workout, or a repeated one without a plan, has no card.
- **Keeping:** Done saves the workout and then changes the plan by the switches that are on: more sets like the last planned one, an added exercise at its place of today with the usual sets and weight, a removed one taken out, a switched one in the old place with sets, rest and way kept and the weight of last time. Name, cover, folder and order stay. What no longer fits a plan changed meanwhile is left out. Home then shows "Push day updated" with Undo, which brings back the plan only, after the screen of a medal if there is one.
- **Back** (the arrow, the back gesture, Escape) does not leave on its own. It opens a sheet "Is Push day done?" with "48 minutes, 13 sets": "Save and close" does what Done does, "Keep training" returns to the running workout with nothing lost, "Discard workout" asks once more as the running workout does. Closing the sheet stays here. An open keyboard or another sheet closes first.
- **Done** saves and opens Home.
- While the keyboard is open for the note, "Done" is not shown, as it would look like the end of typing (an exception to SH4). A tap beside the field or a scroll puts the keyboard away, and "Done" is back.
- If the app is closed here, the workout is still running, see 9.10.

### 9.3 Workouts

Pictures: `workouts`, `workouts-folder`, and their states.

- A stack of cards, one is open. A tap on another opens it. The open one lists exercises and has "Start workout" and "Edit".
- While scrolling, cards slide under each other at the bottom as in the prototype. With reduced motion they scroll normally. The open card is not held where the end of the scroll would hide its end: its buttons show there in full.
- Folders are pockets that open in place. One level, workouts only. The three dots rename or remove a folder. Removing keeps its workouts and offers Undo.
- **Moving:** held for 350 ms, a workout or folder is lifted: it closes, tilts a little and follows the finger. Taps and scrolling work as before.
  - *Its room* is always open where it would land, and the others slide there (250 ms). What was pushed together at the top comes apart, and the page moves so that the room is below the finger. Near the upper or lower edge the page scrolls.
  - *A workout* goes between others, inside and outside of folders. Over a closed folder it gets small and moves above the finger, the folder has an outline in `accent`, and letting go puts it at the end. After 750 ms there the folder opens, to choose the place. Below the folders is a dashed "New folder", which asks for a name. Until that is saved, the workout stays where it was. With no workout outside of folders, one goes out when it is pulled over the top of the first folder.
  - *A folder* only changes places with other folders, never into one. An open one closes.
  - *Taken away:* Back puts it down in its old place, another tab or page does too.
  - *Afterwards* a note: "Push day moved", "Push day moved to Travel", "Push day moved out of Travel", "Travel moved", with Undo. For a new folder, Undo removes that too. Let go in the old place, nothing happens. Of the folders only the one it was put into by place stays open, or else the one that was open.
  - An open, empty folder says "Hold a workout to move it here". The workout page also has "Folder" in its menu. Screen readers have "Move up" and "Move down" on every workout and folder.
- Plus: Workout or Folder.
- Below: "Empty workout" starts without exercises, "Exercises" opens the library.
- No workouts yet: the card "Create your first workout" as in `home-no-plan`.

### 9.4 Workout page

Pictures: `plan`, `plan-new`, `plan-sets`, `plan-cover`, and their states. `plan-changed` and `plan-changed-leaving` show a "Save changes" button and a question that are gone.

- The name is a field in the card.
- **Saving:** every change (name, cover, exercises, sets, order) is stored at once (SH5). Nothing has to be pressed for it. A name, steppers and dragging are written after a pause of half a second, and at once when the field loses focus, the page is left, the app goes to the background or a workout is started. A write that fails says "Couldn't save the workout", keeps the change on the page and is tried again with the next one.
- **Leaving:** the arrow and the back gesture just close the page. If something differs from when it was opened, a note says "Push day changed" with Undo, which brings the workout back as it was, also its folder. No note after "Start workout".
- **A new workout** is stored with its first name, exercise or cover, and leaving it says "Push day added" with Undo. Left without any of them, nothing stays.
  - It has a main button at the bottom, "Save workout", so that nobody has to start it to keep it. It stores what waits, closes the page and says "Push day saved" with Undo. Disabled while there is no name, exercise or cover. "Start workout" on the card is the second button then. After a start from the page there is no note.
- "Start workout" starts with what is on the page. Moving to a folder and deleting happen at once. Duplicate copies the workout.
- **Unsaved changes of an earlier version** are stored into their workout at the first start, with the note "Push day changed" and Undo. An unsaved new workout is stored as a new one, "Push day added".
- Without a name a workout is called "Workout".
- **Duration:** for each set 60 s plus rest, for each exercise 3 min, for cardio its planned time, rounded to 5 min.
- **Weight of an exercise** has one of three ways, chosen with three pictures of small bars (never gold) under "Weight", one below the other from 130% text on:
  - An info button (BT10) beside "Weight", "What the three mean", opens a sheet with each way, its bars and one or two sentences with an example, the climbing one with the step and unit of the exercise. Closing it returns to the exercise.
  - *Last time* (the default): the weight lifted last. "What you lifted last".
  - *Climbs:* reps are a range, "8 to 12". Once every normal set of the plan reached the upper number last time, each starts one step heavier (UN2) with the lower number, else as last time. "2.5 kg more once every set has 12 reps". Minus and plus move both numbers, a tap on the range opens a sheet with "From" and "To", 1 to 50, never crossed. Choosing it starts with the planned reps to planned reps plus 4, leaving it keeps the lower number.
  - *Fixed:* the weight set here, in every workout, with a stepper. Reps as last time if it was the same weight, else as planned. "The same in every workout".
  - Under the pictures "Next time 80 kg", the weight the next workout starts with ("up to 80 kg" where the sets differ). An exercise never done has no "Next time": a stepper sets "The weight to start with", in all ways. In "Each set" a weight can be changed only where it is used (Fixed, or no last time).
  - A bodyweight exercise with no weight planned or lifted has the stepper only. Cardio has none of this.
  - Short texts of a plan say the weight of next time and the range: "4 × 8 to 12, 80 kg".
- **Exercise sheet:** "Same sets" or "Each set". 1 to 10 normal sets, reps 1 to 50, rest 0 to 10 min in steps of 15 s, not shown while the rest timer is off in Profile. Swap opens the picker for one exercise, Back there returns to the sheet as it was, and after a choice the page shows it, with the note. Remove offers Undo. Cardio has time and level instead.
  - **Time:** numbers that roll sideways in a black capsule, 1 to 180 minutes, an orange mark below the chosen one. Swipe, flick or tap a neighbour, a light tick for each minute. The numbers are pictures of the digits, so no letter changes its size while they roll (MO6).
  - **Level:** a solid knob on a plate, 270 degrees from 1 to the highest level. A mark for each level, orange up to the chosen one, numbers at 1, every fifth and the highest (a fifth one too close to the highest has none). A finger anywhere on the plate turns it, a tap on a mark goes there, and it rests on a whole level. The knob covers no mark and no number. A higher level from before stays and stretches the way to it. The same knob is in the running workout, where a change counts at once. A screen reader hears time and level as two sliders.
- **Each set:** a short list in the scroll of the sheet, one row per set: its circle, "60 kg × 8" (the weight of next time, the planned reps, "8 to 12" for one that climbs), "Warm-up" or "Wind-down" in small soft text, an arrow. A tap opens the row in place (at once with reduced motion), one at a time, and scrolls it into sight. It holds the two fields of 9.1 and one small line: "Warm-up", "Set", "Wind-down" with the chosen one filled, and a bin, not there while only one set is left. A screen reader hears what each kind counts ("Warm-up, does not count"), and the row as "Set 3, 60 kg × 8" with whether it is open. A weight that is not set there, and the reps of one that climbs, stand flat without white ground and arrows, "next time" or "reps" below; a tap on the flat range opens its sheet. A drag on a field turns it and never moves the sheet. A tap on a field opens the weight picker of 9.1 or the grid of reps in place of the sheet, "Set 3" as title and the large number beside it; closing it in any way brings the sheet back with that set open. "Add a set" adds a normal one after the last normal one and opens it. Removing says "Set 3 removed" with Undo, over the sheet.
- **Kinds in the sheet:** only in "Each set". "Same sets" does not mention kinds: it shows and changes the normal sets and leaves the others. A plan with another kind opens on "Each set". Switching from "Each set" to "Same sets" takes over the first normal set. Short texts of a plan are about its normal sets.
- **Order:** drag by the handle. With a screen reader: "Move up", "Move down". The dragged row follows the finger and settles into its place, rows that change places slide there (250 ms). With reduced motion only the dragged row moves with the finger.
- **New exercise**, added to a workout or a running one, starts as the person usually does it, else 3 sets of 10. The weight is the best of last time, or 0, the way *Last time*.
  - From its last 10 times within a year. A time counts half after every 3 newer ones and every 60 days, and half again if it was broken off.
  - Normal sets: the number with the most weight. Reps: set by set where they mostly go down or up, else one number for all (weighted median). Warm-ups and wind-downs from two thirds of the weight and 3 times on. Rest: from the history, else from the plans with this exercise, else from Profile.
  - Done once or never: as the 4 most similar exercises that were done 3 times, the one time counting with them. Nothing similar: the habit over all strength exercises of at least 5 workouts.
  - Cardio: the usual time and level, else 10 min.
  - A swapped or switched in exercise is not an added one: it keeps the sets as before.
- **Swap** keeps the way of the weight, with the weight of the new exercise.
- **Cover sheet:** six styles of 88 in two rows of three, five colours, visible at once behind the sheet. Below them one row for an own picture (CV6): "Your own picture" with an icon opens the photo library. With a picture it shows a thumbnail of 48, "Change" and "Remove", and no style is marked. A tap on a style, or "Remove", brings back a drawn cover. If a picture cannot be taken: "Couldn't use this picture".
- **Menu:** cover, folder, duplicate ("Push day copy"), delete.
- Changing a plan while it is running does not change the running workout.

### 9.5 Exercises

Pictures: `exercise-picker`, `exercise-picker-none`, `exercise-info` (from before the chart moved here), `exercise-own`, `exercise-own-cardio`, and their states.

- **Picker:** search, equipment, muscle chips and Cardio. Several can be added, the button counts them: "Add 2 exercises". The mark on an added one takes it out again.
- **Parts of a muscle** (Chest, Back, Shoulders, Core): the chosen chip has an arrow, and below the chips is a card for each part, a close view of the body of the user with only that part in colour and its name. A tap on the selected chip closes and opens the cards. A tap on a card turns it peach and the list shows only exercises with this as their main part, a second tap or another chip clears it. Closed with a part, the chip says "Back, lats". Scrolling down the list closes the cards, they do not open again by themselves. Above the keyboard of a small phone they are hidden. Own exercises have no part. A row names the part in place of the muscle where one is known: "Lats, machine".
- Search finds parts of words and small typing mistakes, best match first. It knows common short forms and other names ("rdl", "ohp", "skull crusher"), and after the names it looks at the muscle and the equipment ("bicep dumbbell"). Without a search the most used come first.
- Nothing found: "Create “Zercher squat”" opens the form with the name filled in.
- **Library** is the same page without adding. A tap opens the page of the exercise.
- **Page of an exercise:** the one page of an exercise, from the library, a running workout, Strength, Volume and the progress of a workout. Its header has only the name, there is no way to switch to another exercise. From the top:
  - *What it looks like:* the muscle card has the main muscle as its title, "with shoulders and triceps" below, and front and back of the figure in the middle. With a part (MU3) the title is the part, "Lats", and below it the muscle, the other parts of it from an activation of 0.5 and the helping muscles with their part: "Back, with middle back and biceps". The main part is in full colour, the others in the light one. Upper chest lights the rest of the chest too. Several cards stand side by side and swipe like the ones on Home, the next one visible at the edge. A tap on that edge brings it in. The order is video, picture of an own exercise, muscles. There are no videos yet (see the roadmap). One card alone is as wide as the page.
  - *How to:* one row that unfolds the steps. For someone who has never done the exercise they are open and cannot be folded. The notes of an own exercise stand below.
  - *Chart:* one orange card over the workouts of the timeframe. The number of the latest one is big, with "max" in `numberWord` behind an estimate. At the top right is the round timeframe button of HD3. Here it grows into a white square of 108 with corners of 29, its top right corner staying where the circle is: "7d 4w" above "6m All", each a circle of 48 with 4 around and between. The number leaves this room and never lies under it. With large text the circles grow up to 130%. A timeframe without a workout of the exercise is grey and cannot be chosen. If that is the timeframe of the app, the card shows the next longer one with a workout and leaves the app's as it is.
    - *Bold line* below the number: the gain ("+5 kg in 4 weeks", ST2), after a long break (GR7) "Last on 14 Jul", with a picked workout its date. After a single workout its date. Reps and time have no gain.
    - *Picture:* dark stairs for the heaviest set of each workout and the estimate as a white line, both on one scale. A dot with a dark ring stands on the shown workout. Without weight and for cardio there are only the stairs, of reps or time. Below it the heaviest (or best) set. A number stands on a step only where it touches no other number, the line or an edge. Dragging or tapping picks a workout for the whole card, a tap on it again or outside lets it go. The newest step is at least 28 wide, also for a workout of today. With "All", where a workout has less than 3 across, stairs and line show the best of each month, quarter or year (VO8); dragging still picks days.
    - *Break:* a long time without the exercise is folded like paper: four hatched pleats, 46 wide, with "7 months off" in bold below. Between two workouts the line goes on in dots across it, after the latest one there are none. What a break is: GR7. A break that is narrower than its fold stays as it is. Screen readers get "then 7 months off".
    - *With the body weight* (pull-ups, chin-ups, dips, not the assisted machines): once a workout had added weight, the chart can be shown by reps or by weight. The circle at the top right then has three dots (BT11) instead of the timeframe, and its square has one more row below a line: "Reps kg" ("lb"), 108 wide and 169 high. A choice in either part closes it. The timeframe stands before the words under the number: "Last 6 months, on top of your 78 kg", "All time, most reps". The view starts as the latest workout was and is not kept. *Weight:* stairs of the added weight, nothing is a low step, and the max on top of the body as line and number, "+40 kg max", "on top of your 78 kg". *Reps:* stairs of the most reps in a set, and as line and number what the best set is worth without added weight (ST1 turned round, never less than was done), "15 reps max", "without weight, worked out". Without a body weight there is no line and no "max": "Heaviest added weight", and "Most reps".
  - *Workouts:* the three latest, "All 17 workouts" unfolds the rest and "Fewer" folds it. Up to four are shown without it. A row opens that workout.
  - Never done: "Your chart starts here with your first workout." in a dashed outline. Cardio has no muscles, so with results its chart comes first and "How to" last. A deleted exercise keeps its chart and workouts.
  - Own exercises can be edited and deleted from the three dots in the header.
  - "Delete exercise" opens a sheet "Delete Sled press?": "It leaves your list and these two workouts:" with their covers and names, "You can bring it back from the end of the list of exercises.", "Delete" and "Cancel". In no workout it names none. It leaves the workouts it is planned in. Past workouts and a running one keep it, and "Change Push day too?" does not offer it again. The note "Sled press deleted" has Undo, which puts everything back as it was.
  - At the end of the list of exercises, not where exercises are chosen, each deleted one stands in a dashed card: name, "Deleted", "Bring back". Search and filters apply. It comes back to the list, not into workouts. Its picture is kept.
- **Editing an own exercise** stores at once (SH5), with "Zercher squat changed" and Undo after leaving. While something is missing the button at the bottom says what: a missing muscle or equipment holds the changes back, an empty or taken name only keeps the old name. A new exercise keeps "Save exercise".
- **Own exercise:** name, Strength or Cardio, main and helping muscles on the figure, equipment, picture, notes. After the main muscle is chosen, the next taps choose helpers. Cardio has the switch "Log a level" instead of the figure, on for a new exercise. Hints below the figure as in the prototype. A picture comes from the library of the phone and is kept at most 1200 pixels wide and high.
- Button texts in this order: "Give it a name", "This name is taken", "Choose a main muscle", "Choose the equipment", "Save exercise".

### 9.6 Home

Pictures: `home`, `home-calendar`, `home-after-workout`, `home-no-plan`, `home-first-day`, `home-after-first`.

- Greeting with first name, workouts this week against the goal, circle with the initial to Profile.
- **After a break** (28 days or more since the last finished workout of any kind, never of one plan): "Welcome back, Sam" and "You last worked out 4 months ago" in place of the week. Below three months in weeks ("5 weeks"). Not while a workout runs, not after one is done, never without a finished workout. A full year keeps its line. The first card stays as it is.
- **A full year** since the first workout (CO7), on that day only: the circle is `gold` and the line says "One year today, 151 workouts", later "2 years today, 298 workouts".
- **Every 50th workout** (CO7), for 7 days from its day, only the newest: in the dot months a `goldMark` dot of 11 with a glow, in the calendar a frame of 3 in `gold` around the cover of 38, instead of the ring of today. A first tap on that day in the open calendar chooses it: the row below says "50 workouts", the date and its medal (without one its cover) and opens the workout, as a second tap on the day does. A full year comes first: then, and for a 50th workout on such a day, the calendar stays as always.
- **Cards** as suggested in 7.6, swipe sideways, next one visible at the edge. The older pictures of Home, also `home-cards`, still show a loaded bar or a list there. The last card is "Empty workout".
- **Picture of a card:** the cover of the workout fills the card below the name, down to its edges and behind the buttons. It is drawn anew for that room from the same style, colour, exercises and sets, never in another style than the chosen one. An own picture fills the same room. Tiles start where the words end.
- The round button beside "Start workout" fades from the picture to the first three exercises with sets and reps, "4 × 8", or the time for cardio, then "and 1 more, about 50 min", and back. Reps that differ are written as "3 sets".
- **Swiping** moves the pieces of the picture, so that a card is whole when it is in the middle: tiles and rings turn (a ring of one set stays whole at every turn), hills shift, petals open, the braid slides. The thread stands still. When the first card changes, such as when a workout starts or ends, the row goes back to it. These pictures have no blur, it is too slow for every frame of a swipe: soft edges are a few faint lines.
- **Moments:** only the first card has one, the first of these that fits. It changes how the own cover is shown, not which.
  1. A workout is running: the name of the exercise that is up and "Set 2 of 3, 50 kg × 8", with this set seen close in the own style, those done in full colour, those to come faint. While resting "Then set 2 of 3, …", and the cover sinks into a sea as the rest runs out. All sets done or no exercises: the usual picture.
  2. Trained today: "Done for today", "Push day, 13 sets in 52 min", its cover as a large disc, "See workout". The workout that reaches the weekly goal: "Week complete", "3 of 3 workouts", the covers of the week as discs, "See the week", which opens History. The suggestions follow after it, leaving out the plans done today.
  3. 10 days or more without a workout: "Start again, about 50 min", the cover rises from the sea once.
  4. One workout is missing for a weekly goal of 2 or more: "One more makes 3 of 3 this week", the covers of the week as discs and that of the card faint in an outline.
- Tap on a card opens its page, "Start workout" starts it. The cards for today do the same as their button.
- **Holding** a card of a workout plan opens a sheet with its name: "Edit workout" opens its page, "Delete workout" deletes at once with Undo (NT2). Screen readers have both as actions of the card. Cards of no plan have nothing to hold.
- **Volume** is a large body (VO9): "377 reps, last 7 days" with front and back whole, or close "269 reps, upper body, 7 days" and "108 reps, legs, 7 days" with one side. Close, the body fades into the card below the heading and above the words, legs at the sides too, so that no hands float. When Home opens with a close view, the body starts whole and glides there once, later from view to view. A screen reader hears "Volume, 108 reps for legs in the last 7 days" and the reps of each muscle.
- **Volume** opens the volume page. The medal tile beside it opens achievements: heading, medal or ring, a strong and a small line. A reached medal stands on the colour of its card.
  - The medal reached last, new bests too: the one Achievements shows on top. Today and the day after under "New best" or "New medal", later "Latest medal".
  - 21 days after it without another one: "Next medal", white with the ring, the open medal that is furthest along, with its name and what is left: "400 workouts", "74 to go". Never both. With nothing left to reach the last one stays. A medal dated after today counts as new.
  - No medal at all: Volume takes the full width.
- **Workouts** expands in place to the calendar with covers. A day opens that workout. "All workouts" opens History. A day with two workouts also has a thin ring around its dot.
- **Two workouts on a day**, in every calendar with covers (History, Insights, the opened calendar on Home): two covers, the earlier one in front at the lower left (28 of 40), the later one behind at the upper right (26 of 40), parted by 2.5 in the colour of the card. Of three or more the first two show. A tap opens a sheet "Wed 9 December", "2 workouts, 109 min", with a row for each (cover, name, "52 min, 07:10") that opens that workout. A screen reader hears "Wednesday 9 December, Push day and Pull day". With one workout chosen above in History, a day that has it shows only that cover.
- In the card, open and closed, a month stands without its number of workouts, which would read like a date. Screen readers get it: "October, 12 workouts".

### 9.7 Insights

Pictures: `insights-7d`, `insights-4w`, `insights-6m`, `insights-empty`, `insights-first-week`, `strength`, `volume-7d`, `volume-4w`, `body-weight`, and their states.

- The timeframes have different cards on purpose. Follow each picture.
- **All**, from the first workout on: sun and mountain, Strength, then Volume and Body weight tiles.
  - **Sun:** a quarter sun that rises in the bottom left corner, behind the mountain. The card is 264 high at 366 wide. One ring per period (VO8), the oldest inside, its width by its share of sets; a period without a workout is a thin line. One piece per workout, from quarters on per week, with years per month. Sun and hill grow with the history. It is art and has no legend.
  - **Mountain:** total weight lifted over time, from the bottom Legs; Back; Chest, shoulders; Arms, core. The weight of a workout is split by its sets, main muscle full, helping muscle half. A name that does not fit its layer is cut to its first word or left out; if large text would lose names, all are written at normal size. Without any weight it counts workouts.
  - In the sky at the top right, in ink: "716,107 kg", "244 workouts", "since January 2025", one line each, shrunk to fit. Large text makes the sky higher, so that it stays above the mountain. A touch or sideways drag picks a ring (on the sun) or a period (on the mountain), lit in both: "+18,198 kg", "6 workouts", "in May 2026" (quarters: "Jan to Mar 2026"). A second tap or the empty sky clears it. Screen readers get the totals and step through the periods.
  - **Strength:** dark card, 180 high: one wave for each of the 12 most done exercises, thicker and further apart the more it gained. "+146%" "since January 2025", before anything was repeated "Your start" "repeat an exercise". Without any weight there is no card.
  - **Volume** tile: a bar a period, "240 reps", "a week, by month". **Body weight** tile: line over time with the first value below it, without dots beyond 40 entries. The line of 6 months is over time too. Both leave a gap at a break (GR7).
  - **Mood**, last: every rated workout is the mouth of its face, woven in order of time on orange. "Mood", the change (MD1) and its line or the dark stretch (MD3). No card without a mood.
- **Mood page** (from the card): timeframe as on Strength. Orange card: headline, the mouths in columns of time with the brightest on top, higher when the column felt better, a dark red line through them that stops at a break without a column (GR7), and the five moods with their counts. A tap on a mood dims the others. A tap or sideways drag picks a column, X or a second tap clears it. White cards: "What changed" (a tap lights it up), "By weekday", "By time of day". The workouts of a pick are listed, and always under 8 rated workouts. The mouths move from the woven pattern to their places, with the card as it opens (chapter 8).
- The Strength and Body weight pages offer "All" too. Beyond 18 months their axes name years.
- 7 days without a workout: "No workouts in the last 7 days" in the Workouts card, the other cards stay.
- **Weight lifted:** on 7 days after the workouts, on 4 weeks after the calendar, on 6 months after Volume, not on "All", and only when weight was lifted. A dark card 180 high: the title, the unit and all that was lifted as block letters. Each workout (7 days), week (4 weeks) or sixth of six months (6 months) with weight is one layer of the sides and one ripple, its size by the kg then, the newest nearest the face and reddish. The ripples give way to the letters. Large text grows the card above the picture. It opens the page below. A screen reader gets "Weight lifted, 18,340 kg".
- **Weight lifted, the page** (first version): one card, then "Exercises" with the kg of each, the most first, a tap opens the exercise. The card has the span ("Last 7 days", "Since January 2025"), the unit, the number, and a line below.
  - *7 days and 4 weeks, how it splits up:* the dark water of the card on Insights with the number in block letters, and a wall of blocks. A row for each layer of the mountain, Legs at the bottom, then Back, Chest and shoulders, Arms and core. In it a block for each exercise, the more weight the larger, at most five, the last then stands for the rest. An exercise belongs to its main muscle only. The blocks have no words, so that nothing gets cut on a small phone. Below the wall the four names with their colours. A tap on a block or a name presses it in, dims the others and sends a ripple through the water, and the head says "Leg press", its kg and "20% of the weight". A second tap or a tap beside it goes back.
  - *6 months and All, how it went:* the sky, sun and mountain of "All". The hill is the kg a week, as a soft average over 7% of the time on both sides, so that it shows the direction and not each week off. Its layers are the rows of the wall. The sun has a ring for each month, quarter or year (VO8), as wide as its share of the weight, with a piece for each workout. The line says "+36% since July", the last 4 weeks against the first 4, from 12 weeks on, else "from 11 workouts", which counts those with weight only. A tap or sideways drag picks a month in both, as on "All".
  - *From one to the other* 1.1 s: the gaps between the blocks close, each row bends into its layer, and the day opens as a circle around the sun. Between two short spans the blocks glide to their new places, between two long ones the hill does, while the rings go into the sun and come out again. With reduced motion it is there at once.
- **Nothing in the timeframe:** the Strength card says "On pause" and "Last on 29 December" in place of the gain, without its line. The body weight says "on 28 December" in place of the change. In the list on Strength an exercise not done in the timeframe shows its day, "29 Dec", in place of "Same"; screen readers hear "last on 29 December".
- A number or graph on a card of a timeframe is from that timeframe. The Workouts card of 6 months counts the last 26 calendar weeks, the same as its dots, and divides by them for the average. A shorter history is divided by its own weeks, at least one.
- **Strength over 7 days** (ST12) has growth rings in place of the waves, without chips or figure button. A night card, then the list of the week's exercises.
  - *Headline:* "+3%", "−7%" or "Same" with "against the last 8 weeks", in the first week "Your start", "more rings will grow around it". Only new exercises: "New", "nothing to compare yet". Only trained without weight: "Trained", "without weight, last 7 days". Nothing trained: "Not trained", "last 7 days". With a muscle: "Quads, against the last 8 weeks", "Core, without weight", "Core, last 7 days".
  - *Rings:* eleven muscles clockwise from the top: Chest, Shoulders, Triceps, Forearms, Core, Quads, Calves, Hamstrings, Glutes, Back, Biceps, in a drawing 366 × 312. The white circle (radius 95) is the average of the last 8 weeks. The week is bright orange where it reaches past it and a dent, showing the card, where it falls short. It flattens towards both sides, so that large gains still differ: 15 × (1 − e^(−gain/5.5)) outward, 35 × (1 − e^(−loss/17.5)) inward, in percent. Inside, earlier rings from dark to orange (`RingPalette`), one scale for all, the oldest at 38% of the circle on average and 1.5 to 6 px for 1%, none past a later one. In the first week a disc in the middle and the dots on a grey circle.
  - *Dots:* trained small orange, not trained an open ring, new best larger peach, a great jump larger `goldMark` with a soft glow (CO7). Names white, soft where not trained.
  - A tap on a name or its piece shows that muscle alone, the others dimmed, headline and list following, a second tap brings all back. The timeframe keeps it. The names are the buttons for screen readers ("Chest, plus 4%, new best"), 44 high. With large text they grow to 130%.
  - The rings open from the middle, one after the other, each in 0.6 s. With reduced motion they are there at once.
  - *List:* name, "126 to 134 kg", "+6%" ("Same" with one number, without anything before only "134 kg"). A tap opens the exercise. The line about the max stays below (ST10).
  - *Info button* "How to read the rings": sheet "Your last 7 days" with a small picture, three sentences (white line, orange and dent, rings) and the dots, "Great jump" only while there is one. From 130% text the picture stands above.
  - *Card on Insights:* the rings without names and dots, only a great jump keeps its dot. Below "+3%" and "stronger", "weaker" or "as before", in the first week "Your start", "more rings to come", without a workout the words of before.
  - Without any weight ever, page and card have only their words, as the other timeframes.
- **Strength over 4 weeks, 6 months and All:** one dark card, 560 high, then the list. Gain and "stronger in 4 weeks" or "stronger since January 2025", with a muscle "Chest, since …". The waves (ST8, ST9) with the hill behind them, lines at round percents, dates below, legend with "Overall" first in two columns, muscle chips. A tap on Overall fades the waves far back and draws its curve as a clear orange line in front of everything, as thick as the strongest wave, with the hill below it; a second one brings them back. The line fades in and out with the change and is grey after the day dragged back to, as the waves are. A tap on a wave, name or row shows that exercise alone with its first and latest estimate, the headline then being their difference in kg, thin and dotted in a break (GR7), X or a tap brings all back, and "Open exercise" stands below the card. Dragging sideways goes back in time and returns when let go. A round button switches to the figure, where a muscle is brighter orange the more it gained and brighter steel the more it lost, with a scale below that parts at zero, and a tap picks its chip. Changes glide over 480 ms, the views cross-fade over 360. The list shows every exercise with its estimates and their difference (HI5), "All lifts" the difference since the first workout. Before anything was repeated: "Your start". Without any weight only the words.
- **Volume:** a tap on a muscle row filters everything and turns the figure if needed. A second tap clears it. Dragging the bars picks one block and names its dates. Over six months the bars and the strips begin with the first trained week (18 bars at least). The card of 6 months on Insights shows the same weeks. With All there is one bar and one field for each month, quarter or year since the first workout. In both only the newest bar is orange, and each muscle shows a strip in place of its gauge: one field for each bar, in the four tones of the figure from nothing to the most, with the steps of the figure and "0 to 169 reps" below. Below the gauges a key names both parts: the orange mark "last 7 days" or "4 week average" ("chosen week" for a picked bar) and the grey "your usual". An info button (BT10) beside the turn button, "How volume is counted", opens a short sheet: every rep of every set counts, for helping muscles half (VO2), warm-ups and cardio do not count (VO1), what the usual is (VO5), and with the chart in kg that it adds reps times weight (VO3).
- **Parts on Volume** (MU3): the chosen row of a split muscle opens in one field with a row for each part, with the same gauge or strip. It slides open, with reduced motion it is just there. Reps count for one part, so the parts add up to the muscle; reps of own exercises are a last row "Your own exercises", only when there are any. A tap on a part filters the whole page as a muscle does, a second tap goes back to the muscle, a second tap on the muscle closes it, "Show all" clears both. The figure turns to where the part is seen. A screen reader says "Lats, 62 reps, more than usual, part of back".
- **The figure on Volume** is always coloured by part, with the steps of the largest part or whole muscle. A muscle that only own exercises trained is coloured whole. A tap selects the muscle, a tap on a part of it that part. The dark outline is around the chosen part, else around all parts of the chosen muscle. On Volume the rows grow below the figure, which stays where it is.
- **Body weight:** a dark card with the chart, and below it at the bottom of the page a steel card for today. The chart takes the room that is left, and where that is less than 126 the page scrolls. The card is led by the weight and the day of the chosen entry, else the latest, with the change at the right ("+0.7 kg", "in 4 weeks").
  - *Up to 4 weeks* each day is a white dot, 10 wide, on a thin line at its true distance in time, below it weekdays or dates. *Longer* the days are averaged: by week for 6 months, by two weeks with less than three entries a week, for All also by month, quarter or year (VO8). The average is a white line 5 thick, a smooth curve that never goes beyond the averages, and the days stay as dust around it. It is named "7 to 13 Dec, average". No average reaches across a break.
  - *Another timeframe* is a zoom in time: the days gather into the line or spread out from it, while today stays where it is. Nothing jumps, also when it is interrupted. With reduced motion it is there at once.
  - *A break* (GR7) is a fold, 46 wide or less where there are many, with "5 months without an entry" in bold below, or only "5 months" where there is less room.
  - *Looking back changes nothing.* A tap or drag chooses a day or an average, a tap on it again lets it go. A chosen average has the button "See days", which opens the days behind it, and there "Back". Only a chosen day has the button "Change". It opens a sheet with the full date as its title, "Before: 78.2 kg" once it differs, the ruler, "Save for Friday" and "Delete", with Undo afterwards. Today opens its own card instead. A day without an entry cannot be filled in here.
  - *Today:* ruler and buttons in steps of 0.1, in kg and in lb, 20 to 300 kg. After "Save for today" the ruler folds away and leaves "Today" with a check mark, the weight and "Change", so that the chart gets the room. Saving again replaces it. First time: starts at 70 kg, with the ruler alone.

### 9.8 History

Pictures: `history`, `history--list`, `history--overview`, `past-workout`, and their states.

- Calendar or list, newest month first. The card on top opens "Workout time".
- **One workout** (from two different ones on): above everything a row without a card that runs off the right edge, a chip "All" and then each workout of the history, the most done first, its latest cover with its name below. Workouts of the same plan or the same name belong together. A tap shows only that one: the list only its rows and the months with them, the calendar keeps its cover and dims the others. One line says "Push day, 83 times". "All" or a second tap goes back. The chosen cover has an ink line around it. The choice ends with the page.
- **Progress card:** "Progress", `17 times since August`, the last 12 times as small bars and an arrow. On a past workout below its first card (its own bar is orange), on the workout page below the card with "Start workout" (the latest is orange). Only for a workout with a plan that was done twice or more. It opens every time.
- **Every time of a workout:** the name of the plan as title, size `heading`. A plan is followed by its id: also after exercises were changed, skipped, added or renamed. A deleted plan keeps the stored name and cover.
  - First card in the colour of the cover: kg lifted on the chosen day (sets if nothing), date and minutes, cover, one bar per time, first and last date. Long breaks fold (GR7), as high as the bars beside them, and in the lines below fainter, from the line down. A break of the whole workout is 46 wide at most. Where one exercise was left out for long, its fold fills the gap between its two dots. Where lifting paused for long (GR7) while the workout was still done without any weight, such as with rowing alone, the bars fold over that whole gap, with one small dot on the base line below the fold for each of those times. A dot is chosen as a bar is, the chosen one larger, and the card then shows the minutes of that time and "without weights" below the day. A few single times without weight stay small bars. Lines stay unbroken where their exercise was done. The chosen bar is white on orange and night, else orange. A workout that never had a weight shows sets in the bars.
  - More than 40 times: 40 are shown, with "Earlier times" and "Later times" beside the dates.
  - White card: a row per exercise of the chosen day with its best set, the change since last time (HI1), and a line over all times with gaps where it was not done. It follows the one-rep max, without weight the most reps, for cardio the time (ST6). A dot per time, hollow where weaker than the time before, an orange dot and upright line on the chosen one.
  - Tap or drag on the bars or a line chooses a time everywhere. Arrow keys and screen reader swipes too. A tap on a name opens the exercise, "Open this workout" the past workout.
  - Opens on the latest time, from a past workout on that one.
  - When the chosen time is the 50th, 100th, ... time of this workout, "50th time" stands before its day, ink on a `gold` pill of 28 (CO7).
- **Past workout:** results with changes, mood and note. The pencil corrects sets. The pencil beside the minutes corrects the time with the same sheet as in Finish: the start stays, and a longer workout shows its real minutes until a new time of 1 to 300 is saved. "Repeat workout" starts it again with the logged values.
  - **Medals:** an exercise with a new best or a body weight medal comes first, on a row in the colour of its medal that reaches 8 past the padding, with the medal at the right and "New best" (for a body weight medal alone its name) as an orange pill, without the change pill. Two medals of one exercise: the body weight one in front. Workouts, weeks and weight lifted are tiles above, two in a line, and open the medal as on Achievements. From three tiles and coloured rows on the rows are low and say "New best" in their second line. From 130% text on the medal stands below the text.
- Deleting goes back to where the user came from and offers Undo there.
- Correcting or deleting updates every number in the app at once.

### 9.9 Profile, achievements, first start

Pictures: `profile`, `profile-edit`, `achievements`, `start-*`, and their states.

- **Rest timer** (picture `profile-training`): one switch for the whole app. When it is off, "Rest between sets", "Vibrate when rest ends" and "Sound when rest ends" are not shown.
- **Sound when rest ends:** a switch under the vibration, off at first, with the line "Quiet when the phone is on silent or Do Not Disturb." It works with and without the vibration.
- **Gym equipment** (picture `profile-plates`): a page with the colours Zenith, Competition and Iron, and a switch for each plate size of the chosen unit, all on at first except 15 kg. The last one cannot be switched off. In all colours the number stands on the button of every plate. The page has the headings "Weights" and "Cardio". Below the plates are the dumbbells of the gym: "Up to 10 kg" and "Above 10 kg" with two steps each, "Heaviest", and "Other sizes", which are added one by one and removed with a tap. They are kept for kg and lb. Under "Cardio" is "Highest level" with minus and plus, 5 to 40, 20 at first. It is a plain row and not the knob: settings and workout share no control.
- **Gym:** the plates, the dumbbells and which machines take plates belong to a gym, not to the person or the exercise. There is one gym, with no name, and nothing shows it. Plate colours stay with the profile.
- **Profile:** a list of settings. Each opens a sheet. "Appearance" offers "Same as the phone", "Light" and "Dark" (DM9), is kept on the phone and is in no backup.
- **Vibrate on touch:** a switch in the group "App", on at first, kept like "Appearance". Off, nothing vibrates on a touch. The end of a rest has its own setting. All vibration goes through `lib/ui/haptics.dart`.
- **Backup:** "Save a backup" says in a second line when one was last saved, "Last one today", "Last one yesterday", "Last one 3 December" (the year if it is another), or "Never saved" once there is a workout. Kept on the phone only. Saving opens the share sheet. The file is named after the day and time, `zenith_backup_2026-12-30_14-05.db`. Wrong files: "This is not a Zenith backup", "This backup is from a newer version". Nothing is changed then. A backup is one file and also holds the pictures of own exercises, in a table that only the backup has.
- **Restore a backup:** opens the file picker, compares the file with the phone and then shows a sheet. Nothing is changed before a button is tapped.
  - "Backup from 3 December", over "214 workouts come back". Without a date in the file name it says "Last workout on 3 December". A bar shares out "Only in the backup" (orange), "In both" and "Only on this phone", each with its number below. Then what else comes, only what there is: "Also 31 body weights, 2 of your own exercises and the workouts Push day and Legs." More than three workouts to start are a number.
  - Buttons: "Add them", "Replace everything instead", "Cancel". With nothing new "You have all of it already" and no main button. On a phone without a finished workout, own workout to start, own exercise or body weight there is only "Restore", which also brings the settings.
  - **Adding never changes or deletes what is on the phone.** What is in both stays as it is on the phone, also name, unit, goal, settings and the gym with its plates, dumbbells and machines. An exercise that is new on the phone brings whether it takes plates. A workout that runs in the backup is not added, one that runs on the phone goes on. What was deleted on the phone since comes back, as part of the number.
  - A workout to start with the same name and the same exercises in the same order counts as the same one. Own exercises are matched by name and kind. One that was renamed since stays one, with its new name. A day has one body weight, that of the phone.
  - The one exception: a ready-made workout that was never used and never changed makes way for one of the backup with the same name.
  - After it "214 workouts are back" with Undo. Undo takes out exactly what was added, but not what was changed or used since. All or nothing: if it fails, everything is as before.
  - "Replace everything instead" asks once more and says how many workouts are lost. While a workout runs it says "Finish your workout first" and does nothing.
- **Automatic backup** (rules in `docs/sync.md`): the last row of "Your data", off at first. Below it is how it is going: "Saved today at 18:32", "Not all saved yet", "Has a question", "Wrong name or password", "Stopped, as a backup was restored". It opens a page.
  - **Off:** one card says what it does, with "Set up". **On:** a card with the state and "Save now", then "Phones" with the time each one last saved, and "More" with "Earlier days", "Server", "Go back to before joining" and "Turn off". Turning off needs no question, as nothing is lost.
  - **Setting up** is one sheet after the other: the server, then either a password for the data and the recovery key, or what joining would do. That one says how many workouts come, what goes to the server, what is not the same on both and that the server counts there, and that a copy is kept. Nothing is changed before its button.
  - **A question** ("12 workouts were deleted") is a card above the state, with "Keep them" as the orange button and "Delete them" in `danger`. It stays until it is answered and never pops up.
  - **Nothing pops up at all.** What came from another phone appears only on a main tab or this page, with nothing above it and nobody typing, and never during a workout.
  - **What is not safe is said:** data without a password, a way to the server without encryption, files that cannot be read. The last line says that it is a trial and to save a backup now and then.
  - While it is on, the line at the end of Profile says "Your data is on your phones and on cloud.example." instead of "Your data stays on this phone."
  - "Replace everything" of a restored backup says that the automatic backup stops.
- **Health app:** "Apple Health" or "Health Connect" is the first row of "Your data", with "On" or "Off", and is off at first. It is hidden on a phone without one and before iOS 15.4. The sheet says what goes where or what is not allowed, and has one button to switch both directions on.
  - Only the body weight is read and written. New weights are read when the app starts and when it comes to the front, not in the background. One entered in Zenith is written at once.
  - One weight a day is shown. The one entered in Zenith counts, otherwise the last one of the day. Entries of other apps are never changed.
  - A past weight that is changed in Zenith is changed there too, if it was written by Zenith. One that is deleted in Zenith stays there, but does not come back.
  - Changed or deleted in the health app, a weight of another app changes here too. One that was entered in Zenith stays here, also when it was deleted there.
  - Weights from before are written only with the switch "Also add your 12 weights from before", which is off.
  - Switched off, everything read so far stays. The switch belongs to the phone and is in no backup.
  - Only what this phone has read before can count as deleted. Weights from a backup of another phone stay.
  - Weights below 20 or above 300 kg, and those dated more than a day ahead, are left out. Made up weights of the debug section are never written.
  - An iPhone does not tell that reading was refused. So as long as no weight came from there, the sheet says where to allow it.
- **Exercise list** and **Version** show information only.
- **Achievements:** on top the medal reached last (on one day: body weight, weight lifted, workouts, weeks, new best; on the day of the first workout that one), large on peach, steel or `gold` as its kind is. Below a card each for New bests (the latest three exercises), Workouts, Weeks in a row, Lifts and your body weight and Weight lifted (the last two reached and the next open one). Below "Lifts and your body weight" a soft line: "Your heaviest lift, compared with what you weigh". "All 12" opens every one of a kind, newest first. Three in a row, two from 130% text on. Without a current body weight the open step has the button "Add body weight". A tap opens the medal in a sheet, where it is turned by dragging; a tap plays its entrance again. In lb the weight lifted is written in pounds, on the medal in thousands ("110k").
- **Medals** (drawn by `shaders/medal.glsl`, the number is on the medal, the unit is not):
  - New best: an orange disc with one ripple ring for each new best, up to 13, and a black number that stands out.
  - Weeks in a row: a flower with a petal for each week and a new row every 13 weeks, a gold middle every 52.
  - Workouts: hills and a sun in a ring, later in the day with each milestone, a gold sun every 100.
  - Body weight: a cut steel stone with a corner for each quarter, a new row of faces at 1 and 1.5 times.
  - Weight lifted: a light gold ribbon wound around a ring, more windings with each milestone.
- **First start:** welcome, name, figure, body weight (can be skipped), your gym, goal, plan. Back keeps what was entered. No question about gender, age or e-mail. "Restore a backup" on the first page skips everything else.
- **Your gym** (first start): everything is filled in, "Continue" works at once, no "Skip". Under "Weights" the plate colours, then all plate sizes of the unit in one line (two on very narrow phones; a tap switches one off and on, the last one stays), "Heaviest dumbbell" and "Rest between sets". Under "Cardio" the "Highest level". Colours, steppers and limits are the same controls as in Gym equipment and Profile. kg and lb keep their own choices.
- **A restored backup without a profile** keeps the welcome page, with the note "Backup restored. Now set up your profile." The first start then keeps the restored workouts and body weights, and "Your gym" starts with the gym of the backup.
- **Ready-made workouts:** Push pull legs (3), Full body (2), Upper lower (2). They are normal workouts that can be changed and deleted.
- Closing the app during first start begins again at the welcome page.
- **Debug** (for now in every build): the last section of Profile. "Generate history" adds two years of made up training without changing what is there. "Clear all data" deletes everything, also the copies kept for safety, and opens the first start.

### 9.10 While a workout is running

Pictures: `running-bar`, `running-home`, `running-home-rest-over`, `running-workouts`, `running-insights`, `running-resume`. In all but the first the bar still has its old colour.

- Bar and tab bar are one white piece with one shadow above. Only when rest is over, the bar part is orange.
- While a break runs, the bar, the card on Home and the live card name the exercise with the break, not one that is only looked at.
- The bar above the tabs shows cover, current exercise, "Set 2 of 3" and the rest. When rest is over it turns orange and says "Go", after 10 s it shows the workout time.
- **Bar and page are one:** a tap on the bar lets the page come up out of it. A pull up moves the page with the finger from the first pixel, a pull down on the page takes it back. Both open or close from a quarter of the way or with a flick, and fall back otherwise. A page on its way can be caught. A pull that falls back opens nothing: the screen is not kept on. With reduced motion the page only fades, and a swipe up opens it. Screen readers tap the bar.
- The first card on Home belongs to the running workout, see Moments in 9.6: the next set and "Continue workout". Its round button lists the next three unfinished exercises with "1 of 3 sets". A warm-up or wind-down says its kind (ST11). The picture has no piece for a warm-up: while one is up, the first set that counts is in the middle.
- Starting another one shows a sheet: "Push day is still open" with Continue Push day, Finish and start new, Discard and start new.
- **Quiet time:** since the last logged set, else since the start. A running cardio clock counts from 3 hours after it was started, "Keep going" starts it anew.
- **Notification** after 60 quiet minutes, also with the app closed: "Push day is still running", "Last set at 19:04. Finish it or keep going." or "Nothing logged yet.". It moves with every set, also one from the live card, and goes with the workout. It uses the permission that is there. Android: channel "Workout reminders", it may come some minutes late. A tap opens the workout.
- **Still training?** When the app is opened or comes back after 60 quiet minutes, once per quiet time, not on the finish page: the sheet in `running-resume` over the workout, "You logged the last set at 19:04." ("yesterday at 19:04", "on Sat 19 Dec at 19:04"). "Finish with 58 minutes" (start to last set, opens the finish page with this time), "Keep going", "Discard workout" (red, asks again when sets are logged). Without a set: "Nothing logged yet." and no first button.
- **A set from the live card that cannot be stored** stays with the phone and is tried again. Until then the app does not ask, and says "Couldn't save the last sets". Finishing and discarding do not work either and say so.

**Outside the app: the live card**

On an iPhone a Live Activity on the lock screen and in the Dynamic Island, on Android one notification in two forms: a Live Update while the phone is unlocked, our own card on the lock screen. `lib/domain/live_card.dart` decides every word and button, the phones only draw it.

- It is there from the start of the workout until it is finished or discarded. It always shows the set that is up, never an exercise that is only looked at.
- **Buttons work without opening the app,** also when it was closed. What is tapped counts with the time of the tap, each tap once. Within half a second after a tap others do nothing. A tap on the card elsewhere opens the running workout.

| | iPhone | Android, lock screen, closed | Android, lock screen, open |
|---|---|---|---|
| Set up | Name, "Set 2 of 3", workout time, large "40 kg × 8", "Log set 2" (orange) | Large "40 kg × 8", "Set 2 of 3", "Log set 2" | Name, "Set 2 of 3", large "40 kg × 8", "Log set 2" (orange) |
| Break | Name with "40 kg × 8", "Set 3 of 3" or "Next exercise", large time in orange, "+30 s", "Skip", line that shrinks | Large time, "Then set 3 of 3, 40 kg × 7" or "Next exercise, 40 kg × 7", "Skip" | Name, the same line, large time, "+30 s", "Skip", the area shrinks |
| Rest is over | The whole card is orange with black text: "Rest is over", "Log set 3" | "Rest is over, set 3 of 3" below the set, orange "Log set 3" | The same line, orange "Log set 3" |
| Cardio | "Goal 10 min", clock, "Start", then "Pause" and "Done", line up to the goal | "Goal 10 min" and the name, "Start", then the clock and "Pause" | Clock with "of 10 min", "Pause" and "Done", the area grows to the goal, "Paused" when it stands |
| All sets done | Name of the workout, "Finish workout", which opens Finish | "All sets done", the name, "Finish workout" | The same |
| No exercises yet | "Add exercise", which opens the picker | The name of the workout, "No exercises yet", "Add exercise" | The same |

**Android, unlocked:** a Live Update, the only kind of notification that gets a time in the status bar. The system draws it in the colours of the phone, so no layout of ours is in it. Beside the icon in orange: the name, two large values with a small line above each, and the buttons.

| | Left | Right |
|---|---|---|
| Set up | "Set 2 of 3" 112.5 kg | "Reps" 8 |
| Set without weight | "Set 2 of 3" 10 reps | "Sets done" 4 of 17 |
| Break | "Rest" 1:55 | "Set 2 of 3, 8 reps" 112.5 kg |
| Rest is over | "Set 2 of 3, 8 reps" 112.5 kg | "Rest is over" Go |
| Cardio | "Goal 10 min" or "Paused" 1:22 | "Sets done" 4 of 17 |

Cardio before its start, all sets done and no exercises yet are one line of text. There are always two values: with one the name is cut off, with three the weight. Android 16 has no large values and shows the same as text.

**The card on the lock screen of Android** is its own layout in two sizes, always ink (`#141515`) on a light and a dark phone, first in the list, and closed at first (48 high beside the icon of the system). An unlocked phone shows it too where it does not allow Live Updates. The times are large and bold in the font of the system, which ignores any other, and count by themselves, also with the screen off. The closed button is white, the open ones are orange, white or see-through as their weight is. Behind the open card a rest or a cardio time is an area in `#B92F0E` with round ends on a track of 12% white, which moves once a second and only while the screen is on. The cover is the icon on the lock screen and nowhere else: a second one in the card would get a white plate from Android when it is dark. Text grows with the phone's setting up to 115% closed and 130% open, as the height is fixed.

- **A cardio clock that runs** goes on while the sets of other exercises are logged, and the card shows it when the cardio is up. Starting another one stops it.
- **Log** stores the values that the card shows. Other values are entered in the app.
- **Warm-up and wind-down:** the card says "Warm-up" or "Wind-down" in place of "Set 2 of 4", and the numbers are of the normal sets only.
- **Rest is over:** in the app only the buzz and the sound, each if it is on. Outside of it an iPhone shows the notification "Rest is over" with the next set, which goes with the next tap. It is silent when "Vibrate when rest ends" and "Sound when rest ends" are off. Android buzzes and sounds once, also after the card was wiped away or the system ended the app. In that case it can come some seconds early or late.
- **The sound** is three soft notes, each a little higher, 0.95 s (`rest_end.wav`, one copy for each phone). Once for each rest, never after a rest that ended long ago, and never from both the app and the phone. Music goes on: on Android it gets quieter for that moment. Android is quiet on silent, on vibrate and with Do Not Disturb. An iPhone follows the silent switch, and Do Not Disturb holds back its notification; while the app is open it cannot see Do Not Disturb. With the sound on, the notification of an iPhone vibrates as the settings of the phone say, also with "Vibrate when rest ends" off. With only the vibration on it has the sound of the system, as iOS has no vibration without one.
- **Dynamic Island:** always black. Left "Set 3", right the break in orange, "Go" when it is over, else the weight. Beside another app only the break or the number of the set in an orange circle.
- **Dimmed screen of an iPhone:** dark, without buttons, and "Rest until 18:08" in place of the time, because it does not count there.
- **Status bar of Android:** the time of the break or of the cardio clock, "Go", or the set. **There is never a second notification for it:** one with a layout of its own cannot stand there, so the one of the workout changes its form when the phone is locked or unlocked.
- **Long names** take two lines on an iPhone and end with "…".
- **Wiped away,** the card comes back at once by itself on Android, without a sound, also when the app is closed: it stays as long as the workout runs. An iPhone does not let an app prevent the swipe, and it comes back when the app is opened.
- **An iPhone switches to "Rest is over" late:** the system decides when. If the app is closed and the break was shorter than two minutes, the card can stay at 0:00 with "+30 s" and "Skip" until about two minutes after the last tap. The notification is on time.
- **Oldest systems:** Android 16 for the app. The live card of an iPhone needs iOS 16.2 and has buttons from iOS 17 on, before that the values stand in their place. With an older iOS there is only the notification.

## 10. Accessibility

- **AX1** Every control has a name, a role and a state. Icons alone always have a label. The labels in the measurement sheets are the wording to use.
- **AX2** Reading order follows the screen. Decoration (covers in a row that has the name, plates, dots) is hidden from screen readers.
- **AX3** Everything done by dragging can also be done by tapping and with a screen reader: wheels, rulers, bars, order, medal.
- **AX4** Notes and the end of rest are announced. The countdown is not read every second.
- **AX5** Works with 200% text on a 360 wide screen without cut text.

## 11. Not decided yet

Do not build these and do not leave visible gaps for them: exercise pictures for the bundled list.
