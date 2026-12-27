# Design reference

The finished light-mode design of Zenith, frozen on 23 December 2026. The running workout, weight pickers, plates, icons, Home cards, running bar and the question before leaving a changed workout were replaced on 24 December 2026. The rules are in [../DESIGN.md](../DESIGN.md) and win over everything here.

For the running bar `running-bar` counts, not the older pictures. The cards of Home follow 9.6 in DESIGN.md, no picture here shows them yet. The page `exercise-progress` is gone: its chart and workouts are on the page of the exercise, for which the text of 9.5 in DESIGN.md counts, not `exercise-info`. The pictures of the workout page and of a past workout do not show the Progress card yet, see 9.8. The exported pictures `weight-barbell`, `weight-dumbbell` and `weight-plates` lack the metal bar and grip because of the export; the app has to draw them, as in the prototypes.

| Folder | What | Use it for |
|---|---|---|
| [screens](screens) | 107 pictures, 390 wide at double resolution, full scroll height | How it has to look |
| [measurements](measurements) | One text sheet per picture | Exact positions, sizes, colours, texts, labels |
| [prototypes](prototypes) | 67 clickable pages | How it behaves |
| [data](data) | Figure, icons, covers, sample history, expected results | Assets and tests |

`<screen>.webp` is a screen, `<screen>--<state>.webp` the same screen after an action. Pictures, sheets and prototypes share their names. States have no prototype of their own, click there from the screen.

## Prototypes

Open a file in a browser, 390 × 844 works best. They run offline, but need a connection for the Archivo font. They are throwaway web code: copy behaviour and algorithms, never structure.

The scripts are at the end of each file. The useful parts:

| What | Where |
|---|---|
| Covers | `cover(style, w)` and the tables `COVER`, `TILE`, `SHAPE`, `LOOK` in `plan.html` |
| Running workout: notches | `NOTCH`, `down`, `at`, `follow`, `glide` in `workout.html` |
| Running workout: moving an exercise | `lift`, `haul`, `letgo`, `settle`, `fold` in `workout.html` |
| Running workout: heights and places | `hOf`, `renderVals` in `workout.html` |
| Weight pickers, plate colours, equipment icons | The drawings in `weight-*.html`, `plates-*.html`, `equipment-icons.html`. They do not move |
| Cards sliding under each other | `pile` in `workouts.html` |
| Volume, usual, gains | The script in `insights-7d.html` |
| Turning the medal | `hold`, `spin`, `let` in `achievements.html` |

## Measurement sheets

One line per visible element, indented like the page:

```
x,y WxH  tag  label="read out"  "text"  size/weight  colour  lh line height  ls letter spacing  bg= gradient= r= corner  border= shadow= gap= pad= top right bottom left
```

- All numbers are logical pixels at a width of 390.
- Weight 800 always means the wide cut, width 118.
- `#141515@0.5` is a colour with opacity.
- Positions are the result of the layout. Rebuild the layout, do not place elements at coordinates.

## Data

| File | Content |
|---|---|
| `body.json` | Paths of the figure, female and male, front and back, one path for each muscle, and its colours. Newer than the pictures and prototypes, which still show the first drawing |
| `app_icon.svg` | The app icon. The files for iOS and Android are made from it |
| `icons.json` | All icons, equipment and mood faces as strokes on 24 × 24 |
| `covers.json` | 49 covers with every path. Test cases for the port of `cover` |
| `sample_history.json` | 51 workouts, 12 exercises, body weights. The data in every picture |
| `expected_insights.json` | Correct results for that history: volume, usual, strength, averages |

The figure and icons were drawn for this project. No licence is needed.
