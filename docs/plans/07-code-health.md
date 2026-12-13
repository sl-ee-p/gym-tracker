# Plan 7: code health

**Goal:** analyze at zero issues with infos made fatal in CI, docs that match the code, smaller screen files, and an early warning for the Kotlin and plugin deadlines. No behaviour change. Every milestone ends with the full suite green and the backtests byte-identical.

**Version:** patch bumps only (1.x.y).

## What happens today (checked 2026-12-13)
- **`flutter analyze`: 89 infos.**
  - 80 are Flutter 3.50's deprecation of `package:flutter/material.dart` in favour of `package:material_ui`.
  - 1 is the generated `GlobalMaterialLocalizations` in `app_localizations.dart`.
  - The other 8 are older:
    - `value` → `initialValue` in `exercise_form_dialog.dart:139`, `analytics_tab.dart:412`, `progress_screen.dart:1615` and `template_editor_screen.dart:243`;
    - `withOpacity` → `withValues` ×3 in `exercise_selection_screen.dart`;
    - `onReorder` → `onReorderItem` in `customize_home_screen.dart:106`.
- **CI** runs `flutter analyze --no-fatal-infos`. Its android job deletes `org.gradle.java.home` from `gradle.properties`, which no longer has that line, and the comment still says "a Windows JDK path".
- **CLAUDE.md is stale in four places:**
  - it says "No CI is configured";
  - it lists "Android + iOS", but there is no `ios/` folder;
  - it points to `docs/codebase/*.md`, which doesn't exist;
  - it lists the `CONCERNS.md` questions as open.
- **Large files:** `progress_screen.dart` 1,661 lines, `analytics_tab.dart` 1,443, `settings_screen.dart` 1,393, `progression_engine.dart` 1,223, `database_helper.dart` 1,047.
- **Line endings:** `database_helper.dart` and `user_provider.dart` are CRLF. The format hook reflows whole files on Edit, so these two need python edits.
- **Kotlin:** built-in Kotlin is blocked by `home_widget` 0.9.4 and `media_store_plus` 0.1.3, which still apply KGP (`docs/FLUTTER_UPGRADE.md` step 3). Flutter says the allowance goes away in a future release.
- **Branches:** 11 local branches. Most are merged (`feature/coach*`, `fix/*`, `chore/flutter-3.50`, `ci-cd`, `play-release`). `feature/pro-unlock` exists only locally.

## Q1: the material_ui sweep (low, mechanical, run between plans)
1. Add `material_ui` to `pubspec.yaml` and pin it to the version that comes with 3.50.3. Check pub.dev to see whether it is an SDK package or a hosted one.
2. Run a script, kept in `~/scratch/plan7/` and out of the repo, that replaces `import 'package:flutter/material.dart';` with the `material_ui` import in `lib/`, `test/` and `tool/`. Touch nothing else, and don't format the files (CLAUDE.md rule: format only changed lines).
3. Regenerate the localizations and check that `GlobalMaterialLocalizations` resolves from material_ui. If gen-l10n still writes the old import, leave that one info and note it.
4. Fix the 8 older deprecations by hand, with a widget test for the reorder change (the `onReorderItem` index meaning differs).
- **Done when:** analyze shows 0 issues (or 1, the generated file), 697+ tests are green, a debug APK builds, and a quick device smoke test passes (Home, a workout, Settings).

## Q2: CI hardening (low)
- `flutter analyze --fatal-infos` once Q1 is in.
- Remove the dead `sed` step and its comment.
- Add a job that runs `dart run tool/coach_backtest.dart` on a **synthetic** history committed for this purpose (`test/fixtures/synthetic_history.json`, made by a seeded generator, no personal data) and compares its output with a checked-in report. This gives CI its own byte-identical coach guard, where today the guard lives only on the dev box.
- Cache the pub and Gradle directories. Optional: upload the debug APK as an artifact, kept 7 days.

## Q3: docs that match the code (low)
- **CLAUDE.md:**
  - CI exists, and its commands;
  - Android only (iOS was never set up), and remove the `docs/codebase` paragraph;
  - a line pointing to `docs/plans/`;
  - the format hook, CRLF and python-edit gotcha (it is in the memory, but belongs in the repo);
  - the `test/flutter_test_config.dart` font preload.
- **README.md:** a check against the current feature list (coach, Italian), with one Coach screenshot (taken from the emulator, no personal data).
- **`.gitattributes`:** declare `* text=auto eol=lf`, and convert the two CRLF files to LF in a commit of their own (whitespace-only, `git diff -w` empty). Ask the owner first: they may edit these files on Windows.

## Q4: split the biggest screens (medium, one file per commit, only when a plan touches the file)
- `progress_screen.dart` → `progress/exercise_progress_tab.dart`, `progress/body_weight_tab.dart` and `progress/date_range_bar.dart`.
- `settings_screen.dart` → one widget per section (`settings/appearance_section.dart`, `workout_section.dart`, `data_section.dart`, `about_section.dart`). The restore and reload helpers move to `services/data_reload.dart`. Plan 2 needs that anyway.
- `analytics_tab.dart` → one file per card.
- **Rule:** move code only. No renames of public symbols in the same commit. The widget tests and the Italian smoke test must pass unchanged, and they are the safety net.

## Q5: plugin and Kotlin watch (low)
- File the "Migrate to built-in Kotlin" issues on the `home_widget` and `media_store_plus` repos (FLUTTER_UPGRADE option b). This is outward-facing, so **ask the owner first**.
- **A vendoring plan, ready for when the deadline is announced** (option c): copy each plugin's `android/` folder into `third_party/`, drop `kotlin-android`, and point to the copies through `dependency_overrides`. That is one file per plugin. Test with a debug build and the widget + export device check.
- **Monthly:** `flutter pub outdated` and a note in `docs/FLUTTER_UPGRADE.md`.
- **Branch clean-up:** delete the merged local and remote branches, and push `feature/pro-unlock` as an archive first (plan 6 R2). Deleting remote branches is outward-facing: **ask first** and list them.

## Optional: performance check (medium)
- `CoachProvider.nextSetFor` runs the engine on each build of the workout row, and `analyze` replays up to the history window for each exercise. With 86 workouts that's fine. Check a synthetic 3-year history of 600 workouts:
  - a profile build on the phone, with the timeline open on the workout screen and the Coach tab;
  - target: frames under 16 ms.
- If it is slow, cache the report per exercise, keyed by the last set id, or move the Coach tab's `analyze` into `compute()`. `lib/coach` is pure Dart, so it can run in an isolate.

## Progress log
- **Q1 done (2026-12-13, 1.7.1+33, branch `chore/code-health` off `main` after plan 4 was merged):**
  - `material_ui: ^1.13.0` is a **hosted** package (pub.dev), not part of the SDK; 3.50.3's app template asks for `^1.1.0`, pub resolves 1.13.0. It is a **fork** of the Material library, not a re-export: its `ThemeData`, `Theme` and `MaterialLocalizations` are different types from `package:flutter/material.dart`'s.
  - The 82 imports in `lib/`, `test/` and `tool/` were swapped by `~/scratch/plan7/sweep.py`, nothing else touched.
  - gen-l10n now writes `import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;` by itself once the package is a dependency, so the generated info is gone too and Material's own strings (date pickers, Cancel) stay Italian. `customize_home_reorder_test.dart` checks that.
  - Dependencies still on the legacy library: `fl_chart` (`Theme.of` only in the candlestick chart, unused here), `flutter_body_atlas` (`Theme.of` for the desktop hover colour only), `google_fonts` (returns `TextStyle`, shared by both), `nested`. None of them reads the app theme on Android, so no `MaterialUiCompatibilityBridge` is needed. Re-check this list when one of them is upgraded or a new UI package is added.
  - The 8 older deprecations: `value` → `initialValue` ×4 (`DropdownButtonFormField` still follows a changed `initialValue` in `didUpdateWidget`, so parents that rebuild with a new value keep working), `withOpacity` → `withValues` ×3, and `onReorder` → `onReorderItem` in Customise home. `HomeLayout.reordered` now takes the index counted after removal; a drag test moves a row two places down and up, and fails with the old offset.
  - The drag test also surfaced a debug-mode error on Customise home: the tile's coloured box hid the ListTile's ink. The ListTile now sits in a transparent `Material`.
  - Checks: analyze **0 issues**, 735 tests green, the five backtest reports byte-identical (`~/scratch/plan7/guard.sh`).
- **Q2 done (2026-12-13):**
  - CI: `flutter analyze --fatal-infos`; the dead `sed` step and the stale pin comment are gone; `setup-java` caches Gradle (`flutter-action`'s `cache: true` already covers the SDK and pub); the debug APK is uploaded as `platelog-debug-apk`, kept 7 days.
  - **Coach guard job:** `tool/make_synthetic_history.dart` (seeded, pure Dart, ends on a fixed date) writes `test/fixtures/synthetic_history.json`: 150 push/pull/legs workouts over 11 months, 2,022 sets, 50 ratings, deload weeks, weeks off, stalls. CI regenerates it and checks it is unchanged, then runs both backtests and diffs them against `test/fixtures/synthetic_backtest.md` and `synthetic_backtest_sets.md`. A change that moves the coach on purpose regenerates them in the same commit (commands in `ci.yml`).
  - `test/services/synthetic_history_test.dart` keeps the fixture a real backup: its categories are the app's defaults and it restores through `importAllTables` with no orphaned sets. `dart run tool/make_synthetic_history.dart out.json 600` makes the 3-year history for the performance check.
- **Q3 (2026-12-13):**
  - CLAUDE.md: Android only, the CI jobs and the coach guard, material_ui imports, the test font preload, the formatting rule; `docs/plans/` and the other docs replace the `docs/codebase` paragraph (that folder doesn't exist).
  - README: Android only; the coach, templates and the two languages in the feature list; Flutter 3.50.3; a CI note; the `coach/`, `l10n/`, `tool/` and `docs/` folders; `dart run` instead of `flutter pub run`. The Coach screenshot comes from the device pass, on the synthetic history.
  - **Line endings:** the owner said convert. `.gitattributes` = `* text=auto eol=lf` (`*.bat` CRLF), and **24** CRLF files were converted, not only the two this plan named (7 more in `lib/`, `analysis_options.yaml`, the Android manifests, styles, `MainActivity.kt`, `key.properties.example`, `test/widget_test.dart`). It is a separate commit; `git diff --ignore-cr-at-eol` is empty. `database_helper.dart`'s SQL literals now hold LF where they held CRLF; the migration tests and backtests don't care.
- **Q4 (2026-12-13, one file per commit):**
  - `progress_screen.dart` 1,661 → 167 lines: `progress/exercise_progress_tab.dart`, `progress/body_weight_tab.dart` and `progress/progress_charts.dart` (the chart helpers both tabs use). There is no date-range bar widget to extract: the range is a chip in the AppBar, so `date_range_bar.dart` was dropped.
  - `settings_screen.dart` 1,393 → 42 lines: `settings/{profile,workout,appearance,about,data}_section.dart`, plus `services/data_reload.dart` (`reloadAllData`, which takes the four providers, not a `BuildContext`). Settings had **no test at all**, so `test/widgets/settings_screen_test.dart` came first and is green on the unsplit screen too: every section in order in Italian at 360 dp, the name edit, and Clear all data reloading every provider. The one behaviour detail: the name field used to be reset by the reload; now it reloads the stored name when editing starts, which looks the same.
  - `analytics_tab.dart` 1,443 → 155 lines: one file per card in `analytics/`, shared pieces in `analytics_common.dart`.
  - Rules kept: no public symbol renamed. Privates used across files lost their underscore, and the public widgets got `super.key`. The progress and analytics moves are checked as line multisets against the originals: only those edits differ. Split scripts: `~/scratch/plan7/split*.py`.
- **Q5 (2026-12-13):**
  - **Upstream issues:** none filed, because both exist. home_widget already supports built-in Kotlin; its warning is a false positive (#503). media_store_plus #34 is open with no answer, and the repository has had no push since 2024-09. Details, the vendoring plan and the first monthly `pub outdated` entry are in `docs/FLUTTER_UPGRADE.md` § Plugin and Kotlin watch.
  - **Branches:** the 9 merged ones were deleted locally and on origin, each checked as an ancestor of `main` first: `chore/flutter-3.50`, `ci-cd`, `feature/coach`, `-feedback`, `-goals`, `-v2`, `fix/polish`, `fix/r8-obfuscation`, `play-release`. `feature/templates` (merged today) is kept. `feature/pro-unlock` stays local, not pushed (the owner didn't choose the archive push).

- **Device pass (2026-12-13, real phone 192.168.0.13, Android 16, debug 1.7.2+34):**
  - Installed over 1.6.1+30 with the owner's restored 10 Dec data, so plan 4's v14 → v15 upgrade is now checked on the phone too. Data, language and the open workout all survived.
  - **Italian:** Home, the workout with the live coach row, Progress (Exercise with the chart, Analytics scrolled through all its cards, Body weight, History), Settings scrolled through every section, and the name edit (it starts from the stored name and saves).
  - **English:** Home, Coach, Analytics, Body weight, the workout, and Customise home (a row dragged two places down lands there, back up lands there, and the order survives leaving the screen).
  - Screens are in `~/scratch/plan7/dev/` (`ui.py` and `shot.sh` there point at the phone).
  - Afterwards the owner's data was restored from the run-as tar taken before the upgrade (it upgraded again on launch), and the synthetic files were removed from Downloads.
- **Performance check (done, the optional part):** `integration_test/perf_test.dart` (profile mode, `flutter drive --profile --no-dds`; without `--no-dds` the timeline can't attach) on the phone, with 600 synthetic workouts (3 years, 200 bench sessions):

  | | Coach tab scroll | Workout screen (2 lifts, live rows, ticking header) |
  |---|---|---|
  | Frames | 896 | 1,031 |
  | Build: average / p99 / worst | 0.6 / 2.7 / 7.0 ms | 0.7 / 1.6 / 8.2 ms |
  | Raster: average / p99 / worst | 5.1 / 9.7 / 15.0 ms | 4.5 / 8.9 / 10.7 ms |
  | Missed frames | 0 | 0 |

  - First open of the Coach tab: 2.1 s, with every lift analysed (a spinner shows meanwhile). One `analyse` of bench with a 200-session history: 47 ms. `nextSet`: 0.76 ms per call.
  - So no caching and no `compute()` is needed. If the 2.1 s first open ever bothers anyone, moving `analyze` into an isolate would help that open, not the frames.
- **README screenshot:** `docs/images/coach-tab.png` was taken on the phone with `synthetic-150-to-2026-12-12.json` and three templates saved from it. No personal data.
- **Generator fix:** workout durations were written in seconds, but the app stores minutes ("32h 0m" on screen). The fixture was regenerated (only `duration` changed) and the backtest reports are unchanged.
- **Seen, not changed:**
  - On the workout screen, the floating Rest timer button covers the start of the coach row's rest chip when the list is scrolled to the top. It predates plan 7; it belongs in plan 1's polish.
  - In the synthetic history, the generator's deload weeks don't line up with what the app detects as a deload, so the app shows "13 new bests" in a deload week. That only matters for screenshots.

## Open questions (defaults applied)
1. Convert the CRLF files? Default: ask first (Q3).
2. Do iOS ever? Default: no. Drop it from the docs. It can be its own plan if the owner wants it (no `ios/` folder, a widget and notifications to port, App Store costs).
3. A synthetic fixture for the CI coach guard: is it enough without the owner's data? Default: yes, as a regression trip-wire. The real-data baselines stay on the dev box.
