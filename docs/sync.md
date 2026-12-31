# Automatic backup and sync

How the training of a person gets from one phone to a server or a cloud folder and to their other phones. In the app it is called "Automatic backup" (`docs/DESIGN.md` 9.9). It is a **trial**: off at first, and the page says so.

- [1. In short](#1-in-short)
- [2. What lies in the place](#2-what-lies-in-the-place)
- [3. One run](#3-one-run)
- [4. When it runs](#4-when-it-runs)
- [5. Setting up, joining, turning off](#5-setting-up-joining-turning-off)
- [6. Much was deleted](#6-much-was-deleted)
- [7. Password and secrets](#7-password-and-secrets)
- [8. Beside the app](#8-beside-the-app)
- [9. Safety rules and their tests](#9-safety-rules-and-their-tests)
- [10. What is weak](#10-what-is-weak)
- [11. Trying it](#11-trying-it)
- [12. Later](#12-later)

## 1. In short

- **Each phone writes whole files under its own names, and never changes one.** There is no file that two phones write, so there is nothing to lock. Any place that can list, read, write and delete files will do.
- **Every phone reads the files of the others and joins them.** The training is cut into parts: a name, one set, the order of a list. For each part the later change counts. The result does not depend on who reads what first.
- **The phone comes first.** All data is on the phone. Without a network, a password or a server the app works as before and notes what was changed and when.
- **Nothing exists before a person sets it up:** no call, no table, no isolate, and no work at the start but one look whether there is a table.

| Folder | What |
|---|---|
| `lib/services/sync/` | Everything below, without a widget or a store |
| `lib/data/auto_backup.dart`, `auto_backup_setup.dart` | When it runs, and the steps of setting it up |
| `lib/domain/auto_backup.dart`, `auto_backup_wording.dart` | What the page knows and says |
| `lib/features/profile/auto_backup_*.dart` | The page and its sheets |

## 2. What lies in the place

One folder in a place that the person chooses.

| File | What |
|---|---|
| `state.<book>.<phone>.<time>.<random>.zen` | All parts that this phone knows. One is enough to get everything back |
| `before.…zen` | What a phone had before it joined. No phone reads it by itself |
| `picture.…zen` | One picture of an own exercise. Never changes |

- **Book:** a random id for the person's data. Two people can use one folder.
- **A file** is one readable line with the format and the names, then compressed JSON with a checksum. With a password the rest is encrypted, and the line is bound to it. The name of the file is part of the checksum, so a renamed file is refused.
- **A part** is a key, a stamp and a value: `set:<id>`. A deleted thing stays as an empty part, so it does not come back. Fields and kinds that this version does not know are kept and passed on.
- **A stamp** is a time, a counter and the phone (hybrid logical clock). A phone whose clock is behind still writes later stamps than all it has seen.
- **Old files:** each phone thins only its own, and only after a newer one was read back in the same run. All of the last 7 days stay, then one a day for 30 days, one a month for 2 years, and always the last 10. A day is one on which the phone sent something, so a wrong clock deletes nothing.

`Place` has four calls: list, read, write and delete. Nothing is asked of times, versions or locks.

| Place | Where | Reached with |
|---|---|---|
| WebDAV server | A folder "Zenith" below the address | Name and password |
| Picked folder, iPhone only | The folder itself, in iCloud Drive or another app of Files | A bookmark of the system |

`FolderPlace` in `lib/dev/` is one for trying.

**A picked folder** needs no entitlement and no paid account ([access to directories](https://developer.apple.com/documentation/uikit/providing-access-to-directories)). What the iPhone shows of it can be behind: a folder that was not downloaded can look empty, and after a change of the account another one can have its place. So:

- The folder has a **mark**, the file `place.<id>.zen`, and every phone keeps its id with the bookmark. Without the mark the folder is "not the one from before", never empty.
- The first phone leaves the mark while the person sets it up. It counts once iCloud says that it was uploaded, and then the folder is looked at again. So an empty folder is only believed while the way to iCloud works in both directions.
- Without a network a cloud folder gives no answer at all, though the iPhone could show what it remembers.
- A file is read in coordination with the system, which downloads it first ([files without their content](https://developer.apple.com/documentation/technotes/tn3150-getting-ready-for-data-less-files)). After 2 minutes that counts as no connection. A listed file that cannot be had is never gone.
- A new file counts as saved once iCloud has it. After 2 minutes, or if there is no room, it is taken away again and the page says why.

## 3. One run

`SyncEngine`, in this order. Each step can be the last one if the app is closed.

1. Compare the tables with what was last shown there, and note each difference with a stamp. This finds every change, whoever wrote it. The code of the app does not know of the sync.
2. List the place. Read the newest file of each other phone that is not known yet, and older ones where something is missing.
3. Join them into the book.
4. If something is new here, write the whole book as a new file and **read it back**. Only then does it count as saved.
5. Show what came in the tables: in one transaction that compares the tables once more, writes, reads the result and checks it. If anything differs, all of it is taken back.
6. Send and fetch pictures, and thin the old files.

Step 5 waits while a page, a sheet or the keyboard is open. The rest does not.

## 4. When it runs

| Moment | After |
|---|---|
| The app starts | 3 s |
| A workout is finished | 2 s |
| Something was changed | 30 s, at most every 5 minutes |
| The app comes back | At once, if 15 minutes have passed or something waits |
| The app is left | At once, as long as the phone allows |
| "Save now" and answers | At once |
| There was no network, or the run was ended | 5 minutes |

- **Never during a workout.** One that starts ends the run at once, and what is not finished is taken back. Logging a set waits a few milliseconds at most.
- If it may not run (the server refuses the password, or the backup is off but remembered) it only notes changes.
- It does not run while the app is closed.
- What another phone did is no change to send: two phones do not answer each other for ever.

## 5. Setting up, joining, turning off

- **The place** is the first question, if the phone knows more than one. While it is on, another place takes everything only after a question, and never if other data is there.
- **Address of a server:** https only. `http://` only for an address in the own network, after a question that says what others can see. Redirects only within the same server.
- **Empty folder:** the phone starts a book. "Protect with a password" is offered.
- **Data is there:** the phone joins it. First a sheet says how many workouts come, what goes to the server, what is not the same on both (there the server counts), and that a copy is kept. If anything changed on the phone meanwhile, it asks again.
  - What the phone had goes to the place first, as a `before.` file.
  - A safety copy of the database is made beside it and opened once. Without it nothing is joined. The last three stay.
  - "Go back to before joining" puts it back. What was done since is sent first, or the page says that it would be lost.
  - No stamps say what is older, so a workout that was deleted on only one side comes back.
- **Turning off** forgets login and key, and changes nothing else. The tables stay and changes are still noted, so turning it on again **goes on**: nothing is taken back, and nothing is joined as if it were new. "Forget where it was" removes the tables.
- **A restored backup** leaves the phone without a sync, as nobody can say which side should count. The page asks: "Put both together" is a join, "Use the backup everywhere" deletes on the other phones what the backup lacks. They ask before they do.
- **No backup and no copy ever holds the tables of the sync.** It would go on elsewhere as if it were this phone.
- **A copied phone:** the id under which a phone writes is in the database and among its secrets. If they differ, or a file is found under the own id that this phone did not write, it takes a new id.

## 6. Much was deleted

A mistake must not empty all phones. If within 24 hours more than 10 workouts, 10 body weights or 5 own exercises are gone, or more than half of the workouts to start (at least 3), a person is asked: on the phone where it happened, and on each phone that would delete them too.

- Emptied counts like deleted: a workout that lost more than half of its sets, or of one kind of value.
- Until there is an answer both sides stay as they are, and everything else goes on.
- An answer is only for these things in this state.

## 7. Password and secrets

- **Encryption:** XChaCha20-Poly1305 with a random key for the book. Every file holds that key, locked twice: with the password (Argon2id, 64 MiB, 3 rounds) and with the recovery key. So any single file can be opened with either.
- **The library is libsodium** 1.0.22, used in one class (`Crypt`). An audit in 2017 (of 1.0.12 and 1.0.13) found nothing critical. The package `sodium` brings the source along and builds it with the app: for Android with the NDK, for the iPhone with Xcode, for the tests with the compiler of the computer. Nothing else is fetched. `pubspec.lock` holds the checksum of the package, and so of the source.
- **In memory** libsodium wipes what it was given, and the key made of the password is wiped after its use. The key of the book is in the memory of the app while it saves, and the password as long as Dart keeps the text.
- **A joining phone** tries what was typed on the newest file first, and then on the others with another lock.
- **After a new password** the older files still open with the old one, until they are thinned. The key of the book stays the same. The app has no page to change it yet.
- **Password and recovery key lost:** nobody can open the files. The phones that are on still hold the key.
- **What the server sees:** that it is Zenith, the number of phones, when they save, and sizes.
- **Login, bookmark, key and id** are in the keychain of the iPhone, only for this device, and on Android in a file outside of backups, encrypted with a key of the Keystore. Never in the database, a backup, a log or the text of an error.

## 8. Beside the app

Reading and packing years of training takes far longer than a frame, so all of it runs in an isolate (`SyncWorker`). The database, the secrets and the stores stay with the app, which is asked for each step. Large answers come in pieces of 500 rows.

`abandon()` ends the isolate and takes back its transaction, as if the app were closed. That is why a workout, a restore or turning it off never has to wait for a server.

## 9. Safety rules and their tests

Each rule was switched off in the code, one at a time, and the named test failed. Only for those with a star there is no single line to switch off: the test looks at what comes out. `sync_rules_test.dart` checks that the tests named here exist. The files are below `test/` and end in `_test.dart`.

### Sending

| Rule | File | Test |
|---|---|---|
| What was sent is read back before it counts | `services/sync/sync_engine` | does not count after ${fault.name}, and is done again |
| An own file that is gone, cut or emptied is sent again | `services/sync/sync_engine` | is done again if the file is gone, cut or emptied |
| Only what was in the file counts as sent | `services/sync/sync_engine` | counts only for what was in the file, $when |
| A file is noted before it is written, and half files are removed | `services/sync/sync_faults` | in every $kind: $names |
| What only the file of a lost phone had is passed on | `services/sync/sync_engine` | passes on what only a lost phone had sent |
| Every change is noted before something of others can replace it | `services/sync/sync_engine` | of a change made during a run comes before it is replaced |

### Reading what others wrote

| Rule | File | Test |
|---|---|---|
| Checksum over the whole file | `services/sync/state_file` | with any byte changed it is refused |
| The name is part of the checksum | `services/sync/state_file` | under another name it is refused |
| A file that unpacks to a huge one is refused | `services/sync/state_file` | a small file that unpacks to a huge one is refused |
| A damaged file stops nothing, and is not read again until it changes | `services/sync/sync_engine` | that are damaged stop nothing and are read only once |
| A cut answer is no damaged file | `services/sync/sync_engine` | that arrive cut are read again the next time |
| A newer format waits for the update | `services/sync/sync_engine` | of a newer app wait for an update and are then read |
| Unknown fields and kinds are kept and passed on | `services/sync/sync_engine` | with fields and kinds that this app does not know |
| A part that cannot be read leaves out the part, not the file, and it is read again after an update | `services/sync/sync_engine` | with a part that only a later version can read |
| Only the own book is joined | `services/sync/sync_engine` | of somebody else are not joined, and it is said |

### Which version counts

| Rule | File | Test |
|---|---|---|
| A stamp is later than all that were seen, whatever the clock says | `services/sync/sync_engine` | is the later one, also if a clock is years behind |
| Equal stamps choose by value, on every phone the same | `services/sync/sync_engine` | is the same one with equal stamps |
| The order of reading does not matter | `services/sync/part` | joining does not depend on the order or on repeats |
| What was deleted stays deleted, unless it is changed later | `services/sync/phone_book` | a change of one phone against a deletion on the other |
| A version that lost without being seen is noted, and its file kept for 2 years | `services/sync/phone_book` | without being seen is noted with the file it is in |
| A phone without a profile empties nobody | `services/sync/compare` | without a profile nothing says that it is gone |
| The exercises of the app only fill gaps | `services/sync/compare` | the exercises of the app are noted once, before anything |

### One id for one phone

| Rule | File | Test |
|---|---|---|
| A copy whose id differs takes a new one | `services/sync/sync_engine` | a copy without the id takes a new one, the first keeps its |
| A copy with the same id is found by its files | `services/sync/sync_engine` | a copy with the id is found by its files |
| Two that write at the same moment lose nothing | `services/sync/sync_engine` | two copies that write at the same moment lose nothing |
| Under a new id everything is sent again | `services/sync/sync_engine` | what a new phone skips under a shared id comes from $who |

### Showing it in the tables

| Rule | File | Test |
|---|---|---|
| Nothing during a workout, and one that starts ends the run | `services/sync/sync_engine` | a workout that starts at any step stops the run |
| The running workout is never written to | `services/sync/show_writes` | a running workout and all of it stays as it is |
| Not while a page or sheet is open, also one that opens meanwhile | `services/sync/sync_engine` | what came is taken back if a page opens in the middle |
| The tables are compared once more in the same transaction | `services/sync/sync_engine` | a change at any step is neither lost nor written over |
| The result is read and checked, or all is taken back | `services/sync/phone_book` | what cannot be shown is taken back whole |
| What waits is remembered | `services/sync/sync_faults` | the app is closed at a step, and again in the next run, ${part + 1} of $parts |
| The parts of a deleted plan do not come without it | `services/sync/show_target` | parts of what is gone, or never came, are not shown |
| One id is used once on a phone | `services/sync/show_writes` | a set in two exercises gets the same other id on every phone |
| Rows without a parent do not get into what comes | `services/sync/show_writes` | do not get into what comes |

### Much was deleted

| Rule | File | Test |
|---|---|---|
| Asked where it happened, and not told to anybody before | `services/sync/sync_engine` | asks on the phone, and sends the rest |
| Asked on each phone that would delete it | `services/sync/sync_engine` | asks on every phone that would delete a lot |
| Emptied counts like deleted, for each kind of value | `services/sync/sync_engine` | sees workouts that lost $name: ${isEmptied ? 'asks' : 'goes on'} |
| Small steps of a day count together, whatever the clock does | `services/sync/sync_engine` | for a day, whatever the clock does |
| An answer is for the same things in the same state | `services/sync/brake` | an answer is for the same rows in the same state |
| Bringing back brings the content too | `services/sync/sync_engine` | deletes $name here, asks there, and brings it back there |
| What is replaced by something else is not asked | `services/sync/phone_book` | and is replaced by something else: only then unasked |

### Setting up and joining

| Rule | File | Test |
|---|---|---|
| A safety copy first, checked, or nothing is joined | `services/sync/sync_setup` | that cannot be made stops the join |
| It is never written over, and the last three stay | `services/sync/sync_setup` | is never written over, and the last three stay |
| What the phone had is in the place first, and read back | `services/sync/sync_setup` | nothing is joined if that did not arrive whole |
| A change since the sheet makes another sheet | `services/sync/sync_setup` | something new since the offer makes another offer |
| A phone that is on cannot join again | `services/sync/sync_setup` | a phone that is set up cannot join |
| Not during a workout, also one that starts in the last moment | `services/sync/sync_setup` | a workout that starts in the last moment stops the join |
| A join that empties a lot is asked about | `services/sync/sync_setup` | is asked about, and nothing has happened by then |
| The profile of a phone that was only set up does not count | `services/sync/sync_setup` | of a phone that was only set up does not count |
| Nothing is lost on either side | `services/sync/first_join` | nothing is lost on either side, seeds from $from |
| A file that is too new stops the join | `services/sync/sync_setup` | is not joined if a file, or a part of it, is too new |
| After a cut answer no older file is joined instead | `services/sync/sync_setup` | is read again, not from an older file, if an answer is cut |

### Turning off, going back, backups

| Rule | File | Test |
|---|---|---|
| Turning off ends a run and forgets the secrets | `services/sync/sync_switch` | turning off stops a run that is going on |
| Turning on again takes nothing back | `data/auto_backup` | turned off and on again it takes nothing back |
| A known book goes on, and is never joined as if it were new | `services/sync/off_and_on` | a known book is not joined, and an unknown one not gone on |
| What was deleted while off is asked about like always | `services/sync/off_and_on` | much that was deleted while off is asked: ${answer.name} |
| A phone goes on under its old id, and a copy of it does not | `services/sync/off_and_on` | a phone goes on under its old id, and a copy of it does not |
| Going back sends first what was done since | `services/sync/sync_switch` | does not happen if something was not sent |
| No backup and no copy has the tables of the sync | `services/sync/sync_with_backups` | a $name has no tables of the sync, the phone keeps them |
| A restored backup leaves the phone without a sync | `services/sync/sync_with_backups` | a backup is restored $name |

### Old files

| Rule | File | Test |
|---|---|---|
| Only after the newest one was read back in this run | `services/sync/thinning` | only after the newest file was read back in this run |
| Never those of another phone, or of an earlier id | `services/sync/thinning` | nor are those of this phone under an earlier id |
| The last ten stay, and the newest whole one | `services/sync/thinning` | the last ten stay, however old they are |
| A wrong clock deletes nothing | `services/sync/thinning` | a clock of the year 2900 deletes nothing |

### Pictures

| Rule | File | Test |
|---|---|---|
| Read back, and never written over | `services/sync/sync_pictures` | a picture that is there is never written over |
| Names that lead out of the folder are not followed | `services/sync/sync_pictures` | names that lead out of the folder are not followed |
| A damaged one is not kept, and not deleted from the place | `services/sync/sync_pictures` | a damaged one is not kept, and its phone sends it again |
| A problem with one does not stop the training | `services/sync/sync_pictures` | a run without a network for pictures is still done |

### Password

| Rule | File | Test |
|---|---|---|
| Nothing opens with a changed byte, another name or another book | `services/sync/book_lock` | is refused under the name of another, and in another head |
| Files that are out there can be read for years | `services/sync/locked_files` | files that were locked once can still be opened |
| Every file is locked anew | `services/sync/book_lock` | is never the same twice |
| A lock that would use up the phone is refused | `services/sync/book_lock` | is refused if it would use up the phone, or is none |
| A locked book takes no open file, and sends none | `services/sync/sync_lock` | an open file in a locked book is not taken, and none is sent |
| Without the key nothing is sent and nothing asked | `services/sync/sync_lock` | a phone without the key says so, and sends and asks nothing |
| Of two new passwords the later counts | `services/sync/sync_lock` | of two phones, the later counts, also with a wrong clock |
| The key and the password are not in the database * | `services/sync/sync_lock` | the key and the password are not in the database |
| Damaged files do not look like a wrong password | `services/sync/unlock` | a wrong password is not a damaged file |

### The way to the server

| Rule | File | Test |
|---|---|---|
| https, or an address in the own network | `services/sync/webdav_address` | without encryption only in the own network, and that is said |
| An open name is looked up, and has to be in the own network | `services/sync/webdav_place` | a name of the own network that leads out of it |
| The password goes to no other server | `services/sync/webdav_place` | the password goes to no other server |
| It is in one header and nowhere else * | `services/sync/webdav_place` | the password is in one header and nowhere else |
| A wrong password is not tried a second time | `services/sync/webdav_place` | a wrong password is said, and never tried a second time |
| Every answer has an end, in size and in time | `services/sync/webdav_place` | that comes a byte at a time |
| Names out of a list are never followed elsewhere | `services/sync/webdav_listing` | names that lead elsewhere are left out |
| A page to sign in is not a file | `services/sync/webdav_place` | a page to sign in, said to be fine |

### A picked folder

| Rule | File | Test |
|---|---|---|
| Without its mark it is another folder, or not here yet, and never empty | `services/sync/phone_folder_place` | a folder without its mark never looks empty |
| One that is behind is not taken for a new one | `services/sync/phone_folder_place` | a folder that is behind is not taken for a new one |
| An account that is full or signed out shows before anything is set up | `services/sync/phone_folder_place` | a mark that does not arrive makes no place |
| A file that is not downloaded is there | `services/sync/phone_folder_place` | a file that is not downloaded is there, without a size |
| Without a network nothing is set up | `data/auto_backup_setup` | a phone without a network finds no empty folder |
| Another account stops it, and nothing is sent there | `data/auto_backup_setup` | another account stops it, and nothing is sent there |
| What has not arrived is not sent again | `data/auto_backup_setup` | files that have not arrived are not sent again |
| A full cloud loses nothing | `data/auto_backup_setup` | a full or signed out cloud loses nothing |

What the iPhone itself does is tested in `ios/RunnerTests/PhoneFolderTests.swift`: no answer without a network, placeholders of older systems, a file that does not arrive, and what each error of the system means.

### Beside the app

| Rule | File | Test |
|---|---|---|
| Nothing of it is there before it is set up | `data/auto_backup` | before it is set up there is nothing of it |
| A workout that starts ends the run and waits for nothing | `data/auto_backup_setup` | logging a set does not wait for a server that hangs |
| What an ended run did not finish is taken back | `services/sync/sync_worker` | abandoned work is taken back and holds up nobody |
| How it is with the app is asked at each step | `services/sync/sync_worker` | a page that opens meanwhile is seen at the next step |
| Two phones do not answer each other for ever | `data/auto_backup` | two apps end the same, and then no further file is sent |
| Changes are noted when it may not run | `data/auto_backup` | a refused password is not tried again before a person did something |
| Why it stopped is known after a restart | `data/auto_backup` | a refused password is not tried again before a person did something |
| Shown only on a quiet page | `data/auto_backup` | what came is only shown when nothing is open |
| A page is quiet if nothing is above it and nobody types | `app/quiet_place` | it is quiet while nothing is above and nobody types |
| A backup rests it | `data/backup_store` | all that touches the data rests the automatic backup |
| A set-up that fails keeps no secret | `data/auto_backup_setup` | a server that fails in the last step leaves the phone as it was |
| No secret in the log * | `data/auto_backup_setup` | with a real server and an isolate, and no secret in the log |
| Deleting all data also deletes the copies and secrets | `data/auto_backup` | deleting all data leaves nothing of it |

### Body weight

| Rule | File | Test |
|---|---|---|
| Only the phone where a weight was last entered writes it to its health app | `data/health_and_sync` | one that the other phone changes is written by that one |
| One deleted on a phone does not come back from a health app | `data/real_stores` | the health app brings back no weight deleted elsewhere |

## 10. What is weak

Known, and left like this in the trial.

**When something goes wrong between phones**
- A workout that was deleted on only one side comes back when a phone joins for the first time. No stamp says that it was deleted.
- The same workout, changed on two phones before one of them joins: that of the server counts. The sheet says how many differ, not which.
- Two phones that join in the same moment, and have the same workout changed in two ways: the later one counts, and nobody is told. The other one is in its `before.` file.
- "Use the backup everywhere" deletes on the server what is only there. The sheet says how much, and this phone does not ask again. The others do.
- A workout that an old version left half finished and that shares the id of an entry stops what comes from being shown. The page says so, and saving goes on.
- Changes that were made while it was off and never noted (the app was killed) count as made when it is turned on again.

**The server**
- A server that does not list sizes: a damaged picture stays missing, and damage that keeps the size is only seen by the other phones.
- Pictures, `before.` files and files under an earlier id are never deleted there.
- Pictures are sent after the training. If the app is closed in between, they follow with the next run.
- Only a real server certificate is accepted, none that a NAS made for itself.

**A picked folder**
- iCloud alone decides when it uploads. If it takes longer than 2 minutes, such as in Low Power Mode or without Wi-Fi, the page says "No connection to the folder" and it is tried again.
- Two phones that set it up in the same minute, before iCloud told one of the other, start two books in one folder. Nothing is lost: both say that there is other data, and one can be turned off and join.
- What other apps of Files say about their files is not known. One that says nothing within 10 seconds is believed.
- In Files the person can rename, move or delete the files. A deleted one is sent again, a renamed one is ignored.
- Deleted files stay in "Recently Deleted" of iCloud Drive for a while and take room.

**The phone**
- It does not run while the app is closed. A workout that is finished without a network is sent when Zenith is opened again. After leaving the app an iPhone gives it about five seconds.
- A worker that is killed while it joins can leave a safety copy behind. The last three stay, so it goes in time.
- After a restored backup the app finds out that saving stopped when Profile is opened, not at the start.
- Opening Profile reads one secret, to know whether a backup was restored.
- Phones are only called "iPhone" and "Android phone".

**Health apps**
- A phone with Apple Health and one with Health Connect that both read the same scale can each bring its weight. One a day is shown, and both are kept.

**Encryption**
- The package around libsodium has one maintainer and no audit that is known. Only its build and its bare calls are used. Whoever has the key of the book keeps access, also after a new password: a new start in an empty folder is the only way to shut somebody out.
- A server can hold back files or show old ones. It cannot change one or slip one in.

## 11. Trying it

**Tests.** The random stories have two to six phones, a place that fails, lies about sizes and dates, stores half files and loses answers, clocks that are wrong by up to 28 hours, killed apps, databases that are set back, copied phones, passwords, and turning it off and on. At the end all phones have the same, and no finished workout is lost that still existed anywhere. A few run with every test run. Many, by hand:

```sh
flutter test --timeout none --dart-define=SEED=0 --dart-define=SEEDS=2000 test/services/sync/random_sync_test.dart
```

A real WebDAV server on this computer, with an empty folder:

```sh
flutter test --dart-define=DAV=http://127.0.0.1:18080/dav --dart-define=DAV_LOGIN=name:password test/services/sync/webdav_server_test.dart
```

**Speed.** On a phone, in release mode. It makes up one and ten years of training for two phones in files of its own, uses a folder as the place, opens no data of the app and calls nobody:

```sh
flutter run --release -t lib/dev/sync_speed.dart
```

It prints lines with "SYNC SPEED": how long each step took, for how long the app stood still at most, and the slow frames.

Measured on 31 December 2026 in the Android emulator on a Mac, in release mode. A real phone is slower.

| | One year, 3,744 sets | Ten years, 37,440 sets |
|---|---|---|
| First run | 0.8 s | 5.9 s |
| Nothing new | 0.2 s | 1.1 s |
| One workout more | 0.4 s | 3.4 s |
| A second phone joins | 0.8 s | 7.4 s |
| The app stood still for at most | 9 ms | 21 ms |
| Size of a file | 119 KB | 1,158 KB |

**A picked folder** without an Apple account, in the iPhone simulator: Automatic backup, "Set up", "iCloud Drive or another folder", then "On My iPhone" on the first page of Files ("Browse"), the button for a new folder, open it and "Open". The page then says that the folder seems to be on this phone only.

- Two phones: a simulator has only its own "On My iPhone". Set it up, note the files, delete the app, install it again and choose the same folder: it finds the data and joins it.
- Another folder in its place: delete the folder in Files and make one with the same name. "Save now" says that it is not the folder from before.
- Files that have not arrived: rename `place.….zen` in Files. The same sentence comes, and no file is sent again.
- The downloads of iCloud, a full account and signing out need a real iPhone.

**The page without a server:** `lib/main_sample.dart` has an automatic backup that only looks like one.

## 12. Later

Not built: Google Drive, a picked folder on Android, sending while the app is closed, a new password in the app, taking a phone out, deleting old pictures, getting the data on the first page of a new phone, and an own server.

Google Drive and an own server fit without another format, as both can keep files under a name. An own server could also exchange the parts since a stamp, for data without a password. Ids are random and say nothing about a person, so data of several people can be in one place. What is shared with others should be copies of single workouts, and never the book.
