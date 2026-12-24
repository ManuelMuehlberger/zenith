# Roadmap

Internal list of what comes after the redesign. Nothing here is in the app yet. When something is started, its rules go into `docs/DESIGN.md`. When it is done, it is removed here.

| | What | State | Needs first |
|---|---|---|---|
| **1** | [Before the first release](#1-before-the-first-release) | Open | Decisions |
| **2** | [Tries on real phones](#2-tries-on-real-phones) | Open | A phone of each kind |
| **3** | [Health sync](#3-health-sync) | Evaluated, on hold | Final app id |
| **4** | [Later ideas](#4-later-ideas) | Open | See there |

## 1. Before the first release

- **Exercise list:** clarify the source and licence. The profile names "strengthlog.com/exercise-directory", the texts may not be free to use. Otherwise write new ones.
- **App id:** it is still `com.example…`. Stores refuse that, and phones treat a changed id as a different app. Choose it before the first release and move your own data with a backup. On the iPhone it is one setting, `APP_ID` in the Xcode project. The extension of the Live Activity (`….LiveCard`) and the App Group (`group.…`) follow it and have to be registered with the developer account.

## 2. Tries on real phones

- Running workout: feel of the notches, turning the numbers, vibration, moving exercises, 120 Hz.
- The way between running bar and page.
- Screen stays on during a workout, end of the rest while the phone is locked.
- VoiceOver and TalkBack.
- Pictures picked from the camera and the library, HEIC as well, keep their rotation and lose their place.
- Android: the data comes back after the system deleted a damaged database.

## 3. Health sync

Evaluated on 24 December 2026.

**Goal:** body weight goes both ways between Zenith and the health app of the phone. A weight from a scale shows up in Zenith, a weight entered in Zenith shows up in the health app.

### Way

- Apple Health on iPhone, Health Connect on Android. Both are read on the phone, without a server or an account. The Flutter package [`health`](https://pub.dev/packages/health) (14.0.0, MIT) covers both.
- **No direct connection to Garmin.** Garmin Connect passes weight on to Apple Health and Health Connect. Direct access for other people's data needs a business account that Garmin approves. Nothing goes back to Garmin, neither directly nor through the health apps.
- No Google Health API. It is the cloud successor of the Fitbit API and needs a Google account. The Google Fit API ends with 2026.

### Steps

| | What | |
|---|---|---|
| **H1** | Body weight, both ways | The goal, first |
| **H2** | Write finished workouts | Second |
| **H3** | Average heart rate on a finished workout, if a watch was worn | Maybe |
| **H4** | Runs and rides from a watch as cardio | Maybe, can count twice |
| | Sleep, steps, calories | No, nothing for strength training |

### Rules for H1

- One row in Profile, "Apple Health" or "Health Connect", off by default. It switches both directions. The system asks for reading and writing on its own, so one of them can be missing.
- New weights are read when the app comes to the front. No reading in the background.
- **What was entered in Zenith wins** over a weight of the same day from elsewhere, and is never overwritten.
- **No echo:** what Zenith wrote is recognised when it is read and is not added a second time. For this every entry stores where it came from and its id in the health app.
- **Changes and deletions:** changing or deleting an entry of Zenith does the same in the health app. Entries of other apps are never changed there. Deleted in Zenith, they stay hidden and do not come back with the next read.
- **Several weights on one day** (scales, two apps): one a day is shown. To decide: the first or the last.
- When it is switched on: ask whether the older weights of Zenith are written too. They are written once, also after a restored backup.
- Switched off, everything read so far stays.

### To know

- **iPhone:** Apple does not tell when reading was refused. The app can only say "No weights found".
- **Android:** only the 30 days before the permission can be read. Older ones need the extra history permission. Health Connect is part of the system, because Zenith needs Android 16.
- **Build:** the package needs `compileSdk` 37, which is set, and `FlutterFragmentActivity` in `MainActivity`. iPhone needs the HealthKit capability and two texts in `Info.plist`. Not tried yet.
- **Stores:** Google Play needs the health declaration and a privacy policy, which the app also has to show. Apple needs a privacy policy as well.
- **App id first:** permissions and entries in the health apps belong to it.
- **Database:** new columns in `WeightEntry` for the source and the id there, and a list of hidden entries.
- **To check with a real scale:** whether weights typed into Garmin Connect arrive as well, and how late.

## 4. Later ideas

- Dark mode, with "Appearance" in Profile. Needs a design.
- Real 3D medals in the achievement sheet. Needs new models.
- Pictures for the exercises of the list. Needs a source with a clear licence.
- Another look at the design directions of the running workout.
- Choosing the part of an own cover picture that is shown. Today it is the middle.
