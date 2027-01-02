# Plan 14: features the lifter can shape

**Status:** written 2027-01-02. M1 merged into `main` (1.46.0+94) on the owner's word, M2 merged too (1.47.0+95, 2 Jan 2027), M3 built on `p14/m3-rest-timer` (1.49.0+97), not merged. Nothing goes to `main` or Play without the owner's word.
**Asked for (2 Jan 2027):** the newer features, such as the "±2.5 kg" and "±1 rep" buttons in a workout, get settings. Not only on and off: each one gets the kind of setting that fits it, for as many features as possible.
**Baseline:** `fix/device-pass` 1.45.2+93 (on top of `main` 1.45.1+92, which is in production), schema v20, coach engine 6.

---

## 1. The plan on one page

About 50 new settings in nine milestones and three releases. **Until the lifter changes something, the app is exactly today's.**

| | Milestone | What can be set | Size | Effort level |
|---|---|---|---|---|
| **Release 1 · In the gym** (1.46) | | | | |
| M1 | Foundation, and the workout screen | step buttons, last time, copy, notes, warm-up, plates button, header, floating button | M | medium |
| M2 | The coach inside a workout | which parts of its row show, the "how did it feel" question, deload offers | S | medium |
| M3 | Rest timer | presets, the ± buttons, superset rest, start after a set, sound and vibration, notification | M | **high** |
| **Release 2 · The other screens** (1.47) | | | | |
| M4 | Cards in your order | Analytics, Coach tab, Exercise progress, Home's quick actions and recent workouts | M | medium |
| M5 | Body and food | tiles, cards, tabs, the figure, food off / protein only / full | M | medium |
| M6 | Start and bottom bar, Settings in pages | which page opens first, which tabs show, a Settings page that stays readable | M | medium |
| **Release 3 · Numbers** (1.48) | | | | |
| M7 | Your plates and your warm-up | plates in the gym, the ramp's sets | M | **high** |
| M8 | The coach's rules | deload weeks, double steps, length of the suggested rest | M | **high** |
| M9 | A weight step for one exercise | needs a schema change (v22, since plan 15 took v21): **only on the owner's word** | S | **high** |

**Why this order:** M1 is what was asked for by name, and it builds what the others stand on. M2 and M3 finish the screen used most. M7 and M8 reach the coach's calculations, so they come last and alone.

---

## 2. Checked before planning

| # | What one would assume | What the code does | What is planned |
|---|---|---|---|
| V1 | "±2.5 kg" is a fixed number | It is the step the coach **learned for that lift** (`CoachReport.step`), and 2.5 kg / 5 lb only without one | "Automatic" stays the default; a fixed step is the other choice, one for kg and one for lb |
| V2 | New settings are new columns | That means schema v21: a phone can't go back from it, and older apps refuse its backups | One SharedPreferences key, `feature_settings`, carried by every backup like the pinned key lifts. No schema change before M9 |
| V3 | All switches are in Settings | Some live elsewhere: day score in Habits, kcal and carb cycling in the food targets, water unit in the habit editor, light on the Body screen | They stay where they are used, and Settings links to them. One home for each, never two copies |
| V4 | Hiding a button is harmless | The floating Rest Timer button and the superset button are the only way to what they do | Hidden buttons move to the screen's ⋮ menu. Nothing becomes unreachable |
| V5 | Vibration is a switch | Android fixes a channel's sound and vibration when it is created; two channels exist for the end of a rest | M3 adds channels for the missing combinations and picks one, as the sound switch does now |
| V6 | The timer's ± buttons are only labels | In the notification "15" is in the action's id and is mapped in `main.dart`, also from another isolate | M3 makes the ids neutral (less, more) and still understands the old ones |
| V7 | The plates only matter to the calculator | `PlateDefaults.platesFor` is read in five places; two are the coach's `LoadGrid`, where the smallest pair **is** the step | M7 passes them in as an argument. With the default plates every report stays byte-identical |
| V8 | The check-in's questions could be chosen | Sleep, soreness and energy make one score, learned over weeks | Not offered: a missing answer would shift every later score |
| V9 | Home needs work too | Its blocks can be hidden and moved already (`HomeLayout`) | The same idea, made general, for the other screens (M4) |
| V10 | One long Settings page can take it | It has nine cards, and Appearance is at the bottom already | New settings get pages of their own from M1; the page itself is divided in M6 |

---

## 3. Rules for all of it

1. **Today's app is the default**, for new and existing lifters. A setting at its default isn't stored, so a better default later still reaches them.
2. **Hiding never deletes or stops anything.** What was logged always shows (the rule RPE and partials follow already), and turning something on again brings it back as it was.
3. **The right kind of setting:** a switch for show or hide, a choice for how, a number for how much, a list to drag for order. A setting that would do nothing right now (the weight step with the weight buttons off) isn't shown.
4. **Within reach:** each page opens from Settings **and** from the screen it changes. Each has its own Reset.
5. **One key for each setting**, never renamed. Unknown keys and values are kept or ignored, never an error.
6. **Performance:** a widget selects the settings it shows, never the whole profile (`workout_rebuild_test.dart`).
7. **EN and IT**, at 360 dp, with a screen reader: the name right before its choices.
8. Each setting has a test that it does something, and that the default is today's screen.

**Not configurable, on purpose**
- Safety: Undo after a set, the confirmations before deleting, a backup read back after writing, the trial before a restore, the passphrase of the photo archive.
- Everything about age: under 18 the same things stay hidden, whatever is set.
- What a number means: volume, e1RM, records, weeks from Monday. They would stop being comparable with the lifter's own past (`docs/CALCULATIONS.md`).
- The form never fills itself in, and a superset never goes on by itself (see question 1).

---

## 4. Every feature, and its settings

**Bold** is the default. "Exists" means it can be set today.

### M1 · Workout screen
| Feature | Kind | Choices |
|---|---|---|
| − and + buttons | choice | **Weight and reps** / Weight only / Reps only / Off |
| Weight step | choice | **Automatic (learned for each lift)** / 0.5 / 1 / 1.25 / 2 / 2.5 / 5 / 10 kg; 1 / 2.5 / 5 / 10 lb |
| Reps step | choice | **1** / 2 / 3 / 5 |
| Last time, above the fields | choice | **All sets** / One line / Off |
| "Same as last" and "Last time" | choice | **Weight** / Weight and reps / Off |
| Note | choice | **Behind a button** / Always open / Off |
| Warm-up button | switch | **on** |
| Plate calculator button | switch | **on** |
| "Is that right?" for unusual sets | switch | **on** |
| RPE, partial reps | switch | exists; moves to this page |
| Exercise and set count in the header | switch | **on** |
| Muscles under an exercise's name | switch | **on** |
| Floating Rest Timer button | switch | **on**; off moves it to ⋮ |
| Superset button in the header | switch | **on**; off moves it to ⋮ |

### M2 · The coach inside a workout
| Feature | Kind | Choices |
|---|---|---|
| Coach's target | choice | **Everything** / Target only / Off (the Coach tab stays) |
| Plates per side, reason, warm-up offer, rest suggestion | four switches, with "Everything" | **on** |
| "How did it feel?" | choice | **After the first set** / Off. Off: the coach learns from the sets alone, and the page says so |
| Deload offer | switch | **on**. Off hides the offer, not what the Coach tab says |
| Coach, goal, check-in | | exist; linked |

### M3 · Rest timer
| Feature | Kind | Choices |
|---|---|---|
| Preset times | list | **0:30, 1:00, 1:30, 2:00, 3:00, 5:00**; three to eight of the lifter's own |
| ± buttons, timer and notification | choice | **15 and 30 s** / 5 and 15 / 10 and 30 / 30 and 60; the notification uses the smaller |
| Rest inside a superset | choice | Off / 10 / 15 / **20** / 30 / 45 / 60 s |
| After a set | choice | **Ask** / Start by itself / Say nothing. Length: the exercise's own, else the coach's, else the last used |
| End of a rest | choice | **Sound and vibration** / Sound / Vibration / Silent; apart from the reminders' sound |
| Ongoing notification | switch | **on** |
| How long the message after a set stays | choice | Short / **Normal** / Long. Undo is in it, so no "off" |

### M4 · Cards in your order
| Screen | Kind | What |
|---|---|---|
| Analytics | order, show | its 9 cards |
| Coach tab | order, show | next workout, weekly review, training block, lifts. A deload week under way always shows |
| Exercise progress | order, show | figures, rep maxes, charts |
| Home: quick actions | order, show | its 5 tiles, and Body. Settings can't be hidden |
| Home: recent workouts | number | 1 / **3** / 5 / 10 |
| Home: achievements under the heatmap | switch | **on** |

### M5 · Body and food
| Feature | Kind | Choices |
|---|---|---|
| Food tracker | choice | **Full** / Protein only (exists as "hide calories") / Off, with its tile and shortcut. Nothing logged is lost |
| Today, Progress | order, show | their cards |
| Tabs | show | Photos, Plan. Today, Shape and Progress stay |
| The figure | choice | **Moves** / Still; what it glows with at first: **today** / week / recovery |
| "How do you feel" | switch | **on** |
| Habits, water, day score, targets, cycling, learned energy, light | | exist; linked |

### M6 · Start, bottom bar, Settings
| Feature | Kind | Choices |
|---|---|---|
| Opens on | choice | **Home** / Workout / Coach / Progress; with a workout running, optionally that |
| Bottom bar | show | Exercises, Progress, Coach. Home and Workout stay; a hidden tab stays open to its links |
| Settings | – | one line per subject, each with its page; reset for a page and for all |

### M7 · Plates and warm-up
| Feature | Kind | Choices |
|---|---|---|
| Plates in the gym | list | **the standard ones**; tick off what isn't there, add one's own (0.5 kg, 7.5 kg …). One list for kg, one for lb |
| Warm-up ramp | list | **empty bar × 10, 40% × 5, 60% × 3, 80% × 2**; one to six sets |

### M8 · The coach's rules
| Feature | Kind | Choices |
|---|---|---|
| Deload weeks | choice | **By goal** / Earlier / Later / Never suggest |
| Two steps at once after a very good day | choice | **By goal** / Never |
| Suggested rest | choice | Shorter (×0.75) / **Normal** / Longer (×1.25) / Much longer (×1.5) |

All three are in `CoachConfig` or outside the engine already: no new rule, and the reports with the defaults are the proof that nothing moved.

### M9 · A step for one exercise (schema v22)
Exercise form → Your targets → Weight step, **empty** by default. It wins over M1's. It can wait: "Automatic" already learns each lift's step, and a schema change can't be taken back.

---

## 5. How it is built

- **`lib/models/feature_settings.dart`**, pure Dart. A `Setting<T>` is one declaration: key, default, how to read and write it. `FlagSetting`, `ChoiceSetting` (an enum), `NumberSetting` (from a list, or none for "automatic"). `FeatureSettings` is an unchanging map of what differs from the defaults: `settings(WorkoutSettings.stepButtons)`.
- **Why not fields, as in `UserProfile`:** 50 settings would be 50 constructor arguments, `copyWith`s and columns. Here one is one line, and a single test walks all of them.
- **`UserProvider.settings` / `changeSetting`**, loaded with the profile and written one at a time in the same queue. So Restore, Clear and Undo bring the right ones back with no code of their own.
- **Backups:** the key joins `BackupService.backedUpPrefs`. A backup from before this plan restores to the defaults, as it does for every other setting.
- **`lib/widgets/setting_tiles.dart`:** a switch and a choice that read and write a `Setting`. A page is a list of these.
- **M4:** `HomeLayout` made general (`SectionLayout<T>`), same text format. Home's stored layout is read unchanged.

---

## 6. Questions, each with the default that is used

1. **Keep the weight in the form after a set?** Today the form empties on purpose: it was too easy to log a set that was never typed. *Default: not offered. "Same as last: weight and reps" gives the same with one tap.*
2. **Start the rest by itself (M3)?** New behaviour, not only a setting. *Default: built, and off.* **Confirmed by the owner, 2 Jan 2027: as an option, off.**
3. **M9 and its schema change?** *Default: not built until the owner says so.* Explained to the owner on 2 Jan 2027; no answer yet.

**Ideas, not in the plan:** ready-made sets ("Simple", "Everything") that fill in many settings at once; a search in Settings; keeping the screen on during a workout (the app can't today).

---

## 7. Progress

| Milestone | State |
|---|---|
| M1 | **built, 1.46.0+94**, on `main` since 2 Jan 2027. Checked on the spare Redmi, IT (light, kg) and EN (dark, lbs) |
| M2 | **built, 1.47.0+95**, on `main` since 2 Jan 2027. Checked on the spare Redmi, IT (light, kg) and EN (dark) |
| M3 | **built, 1.49.0+97**, `p14/m3-rest-timer`, not merged. Checked on the spare Redmi, IT (light) and EN (dark), with the app in the background |
| M4 to M9 | not started |

**M1, what came out different**
- Reset is an icon: the word cut the Italian title off.
- "One line" shows the set that matches the next one, or the last when there are more today.
- "Weight and reps" also gives the copy button to lifts without a weight ("Same as last: 20 reps").
- One step button alone stays under its own field.
- A note or a warm-up mark entered before its field was switched off isn't saved, as with RPE.

**M2, what came out different**
- It has no page of its own: it is the card "Coach" on the page "Workout screen". With the coach off the card only says where the coach is set.
- The RPE chip of the last set stays with "Target only": it has a switch already (RPE).
- "How did it feel?" and the deload offer go with the row: both are about its target. With the row shown, each has its switch.
- Found on the phone: a choice that is the only row of its card that isn't a switch was the whole card to a screen reader. `SettingChoice` is a row of its own now.

**M3, what came out different**
- **"Automatic" is the default at the end of a rest**, and there are five choices, not four: it is how things were, with the sound following the switch for all notifications. So nobody's rest starts to ring because of the update, and the switch says so.
- Started by itself, a rest **also takes the place of one still running**: that one was for the set before. Not after a warm-up, not between two exercises of a superset, not in a past workout. Its length is never what the timer opens on next time.
- The short rest of a superset can be 10 s, under the least of the timer's own picker (15 s).
- The two new notification channels (without vibration, without either) come into being with the first alert that needs them.
- The ids of the notification's buttons are neutral now. The old ones needn't be understood: every start of the app takes down what an older version left.
- "Message after a set" is on the page "Workout screen", beside the set form it belongs to. With a screen reader it stays 20 seconds, whatever is chosen.
