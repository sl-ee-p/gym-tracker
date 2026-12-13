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

## Open questions (defaults applied)
1. Convert the CRLF files? Default: ask first (Q3).
2. Do iOS ever? Default: no. Drop it from the docs. It can be its own plan if the owner wants it (no `ios/` folder, a widget and notifications to port, App Store costs).
3. A synthetic fixture for the CI coach guard: is it enough without the owner's data? Default: yes, as a regression trip-wire. The real-data baselines stay on the dev box.
