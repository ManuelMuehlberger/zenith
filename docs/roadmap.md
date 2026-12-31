# Roadmap

Internal list of what comes after the redesign. Nothing here is in the app yet. When something is started, its rules go into `docs/DESIGN.md`. When it is done, it is removed here.

| | What | State | Needs first |
|---|---|---|---|
| **1** | [Before the first release](#1-before-the-first-release) | Open | Decisions |
| **2** | [Tries on real phones](#2-tries-on-real-phones) | Open | A phone of each kind |
| **3** | [Health sync](#3-health-sync) | Body weight is built, workouts are next | Final app id |
| **4** | [How-to animations](#4-how-to-animations) | Prototype, needs a lot of work | Better movements |
| **5** | [Later ideas](#5-later-ideas) | Open | See there |

What people said in tests, and what still needs a sketch, is in [user_testing.md](user_testing.md).

## 1. Before the first release

- **Exercise list:** clarify the source and licence. The profile names "strengthlog.com/exercise-directory", the texts may not be free to use. Otherwise write new ones.
- **App id:** it is still `com.example…`. Stores refuse that, and phones treat a changed id as a different app. Choose it before the first release and move your own data with a backup. On the iPhone it is one setting, `APP_ID` in the Xcode project. The extension of the Live Activity (`….LiveCard`) and the App Group (`group.…`) follow it and have to be registered with the developer account.

## 2. Tries on real phones

- **Android notifications (round 2, point 4)**. Time Log, +30 s, Skip and cardio transitions from the tap through the session store, LiveSync, the Android service and the visible notification. Compare unlocked, locked and battery saver. The 400 ms delay in LiveSync is for turning fields. Check actual event times before attributing a delay to Android.
- **Pixel 10 power and animation (round 2, point 10)**. Compare idle workout, sheet open and close, repeated drags and a still finger in a profile build. Hold brightness, refresh rate and workout constant. Record frame timing, CPU/GPU activity and power over equal intervals. Separate the screen staying awake and the notification from the picker drawing.

- **Sound when rest ends (round 2, point 8)**. Locked, in front and closed, with vibration off, on silent and Do Not Disturb, and that music gets quieter and goes on.
- Running workout: feel of the notches, turning the numbers, vibration, moving exercises, 120 Hz.
- The way between running bar and page.
- **Own live card of Android (round 2, point 4)**. Both sizes, light and dark, locked and unlocked, the buttons on the lock screen, TalkBack, large text, and another maker than Google.
- **Automatic backup** ([sync.md](sync.md)). Speed in release mode with ten years, on both systems. Two phones and a real WebDAV server: leaving the app right after a workout, a hotel network, a phone restarted and still locked, a restored backup, joining and going back.
- Screen stays on during a workout, end of the rest while the phone is locked.
- VoiceOver and TalkBack.
- Pictures picked from the camera and the library, HEIC as well, keep their rotation and lose their place.
- Android: the data comes back after the system deleted a damaged database.

## 3. Health sync

The body weight goes both ways between Zenith and Apple Health or Health Connect. The rules are in `docs/DESIGN.md` 9.9, the code is in `lib/data/health_sync.dart`.

### Next steps

| | What | |
|---|---|---|
| **H2** | Write finished workouts | Next |
| **H3** | Average heart rate on a finished workout, if a watch was worn | Maybe |
| **H4** | Runs and rides from a watch as cardio | Maybe, can count twice |
| | Sleep, steps, calories | No, nothing for strength training |

### Before the release

- **App id first:** permissions and entries in the health apps belong to it. After a change of the id Zenith takes its own earlier weights there for those of another app.
- **iPhone:** the HealthKit capability has to be registered for the app id with the developer account. Apple needs a privacy policy.
- **Android:** Google Play needs the health declaration and a privacy policy, which the app also has to show. Today `HealthInfoActivity` shows a short text instead.
- **To check with a real scale:** whether its weights arrive, whether weights typed into Garmin Connect arrive as well, and how late.

### Decided

- **No package.** [`health`](https://pub.dev/packages/health) brings all kinds of data and an early version of a Google library. Both systems can read and write weights on their own, so Zenith has a small bridge for each: `HealthBridge.swift` and `HealthBridge.kt`.
- **No direct connection to Garmin.** Garmin Connect passes weight on to Apple Health and Health Connect. Direct access for other people's data needs a business account that Garmin approves. Nothing goes back to Garmin.
- **No Google Health API.** It is the cloud successor of the Fitbit API and needs a Google account.

## 4. How-to animations

A figure shows how an exercise is done on its machine, locks included, for example on the exercise page or from the weight sheet. The page of an exercise is ready for them: a video becomes the first of the cards at the top (`MediaDeck`), before the muscles. With the times at which its steps start, a tap on a step could hold the video there. The [prototype](https://claude.ai/artifact/Bh9g3WmNeq4rrp2K43Fz6H) (private) moves for 7 of the 17 exercises that have a machine: leg press, hack squat, Smith squat, Smith bench press, T-bar row, landmine press and seated calf raise. The machines are in the app already (`lib/ui/training/machines`), the figure and its movements are not.

- **Movements:** the main work. They have to look natural and be right, checked by someone who coaches them.
- **Figure:** a design of its own, so far it is a plain dummy.
- **Texts:** short steps beside the movement. Lift the weight a little first, then unlock. Do not say which way the bar of a Smith machine turns, as it differs.
- **The other 10 exercises:** the rest of the Smith machine and the landmine.
- **Speed:** measure on an older phone, as figure and machine move all the time.
- **Reduced motion:** still pictures of the start and the end.

## 5. Later ideas

- **Cardio progress on a collapsed exercise (round 2, point 1)**. Start a ten-minute ride and scroll to Bench press. Compare 60 stripes behind the bike row with a thin strip of stripes along its bottom edge. Keep elapsed time and the target legible. Check pausing, resuming and going past the target.
- **Rest progress on a collapsed exercise (round 2, point 2)**. Scroll away during a rest. Compare a continuous fill behind the resting row with a thin continuous bar along its bottom edge. Both shrink from right to left as time runs out. Keep the countdown on the exercise that started the rest. Try adding 30 seconds, skipping and logging another exercise.
- **Exercise icons (round 2, point 3)**. Try removing equipment pictures from running workout rows after testing how people find the next exercise. Keep completion and timer information.

- **Several gyms**: each with its own plates, dumbbells, machines with plates and highest level, and a quick way to say which one you are in.
- Real 3D medals in the achievement sheet. Needs new models.
- Pictures for the exercises of the list. Needs a source with a clear licence.
- Another look at the design directions of the running workout.
- Choosing the part of an own cover picture that is shown. Today it is the middle.
- Entering a forgotten workout from the calendar.
- Completing a past workout: add or remove an exercise, change the date, use the weight picker.
- Perceived exertion of a finished workout, or of a set (user testing round 1, point 18).
- Widgets for the home screen (user testing round 1, point 33). The weekly goal, the next workout and the calendar are the first candidates.
- One answer to "am I getting stronger" across the finish page, Insights, Strength and the exercise page. Needs research first.
- **Holds in seconds (user testing round 3, W1)**. Plank and L-Sit are logged as reps. A third kind of set beside strength and cardio: a time to hold, with or without weight, that counts up or down on the card. It touches plans, sets, volume, new bests, the exercise list and own exercises.
- **Help from a band (round 3, W2)**. A band on pull-ups cannot be noted. It could be weight that helps, as on the assisted machines, or a word on the set.
- **More cardio (round 3, W3 and W4)**. The list has only ball slams, a rowing machine and a bike. Running, walking, stairs and jump rope are missing, and distance with them: one more field beside time and level, with a pace.
- **Reps for each side (round 3, W5)**. One-sided exercises should say "each side" at the number. The exercise list needs to know which ones are.
- **A failed set (round 3, W6)**. Reps start at 1, so a failed attempt can only be left open.
- **Better order in "Switch out for" (round 3, I3)**. For the bench press seven barbell variants come first. When the bench or the bar is taken, a dumbbell or machine press helps more: one of each kind of equipment first.
- **Goals after a single heavy set (round 3, I4 and I5)**. After 205 lb × 1 the goal says 205 lb × 10, and planned lighter sets that were not logged come back as copies of the heavy one. The goal should be something that was done or can be done.
- **The first time with an exercise (round 3, I1)**. It starts at 0 kg, without advice. Sketched: a short line and a button "Choose a weight" on the card, with or without a question how the set felt. Version A, the line alone, is recommended. The sketches are on the [canvas of round 3](https://claude.ai/artifact/Y7AXdGwHn6xhoQBPdkKo1t) (private).
- **Which plan suits me (round 3, I2 and I10)**. The first start does not say which plan is for whom. Sketched: the plan that fits the goal comes first, with or without its content. Version A is recommended. Same canvas.
