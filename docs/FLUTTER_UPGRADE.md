# Flutter upgrade plan (3.47 → 3.50)

Status: **done** 2026-12-12 (1.6.2+31, Flutter 3.50.3). Left over: built-in Kotlin (blocked by two plugins, step 3) and the `material_ui` import move (step 5).

## Where we are
- CI is pinned to Flutter **3.47.9** (`.github/workflows/*.yml`). The dev box has **3.47.7**: bring it to 3.47.9 first so local and CI agree.
- Android: AGP **9.1.0**, Kotlin Gradle plugin **2.4.0**, Gradle **9.3.1**, Java 17 (`JAVA_HOME=~/dev/jdk17`). SDK floor `sdk: ^3.13.2`, `flutter: ">=3.38.0"` (set by `flutter_body_atlas`).
- Known blockers from the last attempt (Nov 2026):
  1. Flutter 3.50 needs **AGP ≥ 9.1.1**.
  2. A late system-fonts frame fails the **first widget test in 4 files** (fonts arrive after the first `pumpAndSettle`).
- Build warnings to clear on the way (they become errors in a later Flutter):
  - The app applies the **Kotlin Gradle Plugin**; Flutter now wants "Built-in Kotlin" (AGP's own Kotlin support).
  - Plugins **home_widget** and **media_store_plus** still apply KGP.

## Steps (commit after each)
1. **Baseline.** On 3.47.9: `flutter analyze`, the full suite, and the 3 session backtests (byte-identical guard) all green. Record the test count.
2. **AGP 9.1.1** (still on 3.47.9) in `android/settings.gradle`. Build a debug APK; check the release merged manifest still has no INTERNET (`tools:node="remove"`) and R8 still runs with no new keep rules.
3. **Built-in Kotlin for the app** (following the Flutter migration guide): drop `org.jetbrains.kotlin.android` from the app module and use AGP's built-in Kotlin; the Kotlin sources (`MainActivity`, `HeatmapWidgetProvider.kt`) must still compile. Debug build again.
4. **Plugins:** `flutter pub outdated`; upgrade home_widget and media_store_plus if a release supports Built-in Kotlin. If not, keep them and note it here (they only warn for now). Also re-check the `compileSdk` floor hook in `android/build.gradle`, which exists for media_store_plus.
5. **Flutter 3.50.x** locally: `flutter upgrade` to the latest 3.50 patch, `flutter pub get`, `flutter analyze` (expect new deprecations; fix them only in files we touch, list the rest).
6. **Font-frame test failures.** Reproduce the 4 failing files. Preferred fix: load the bundled Inter (`assets/google_fonts`) in a shared `flutter_test_config.dart` before the tests run, so no system font arrives late. Fallback: an extra `pump()` in those tests' helpers. No test expectations change.
7. **Full verification:** full suite green, the backtests byte-identical, the Italian smoke test green.
8. **Device pass on the phone:** fresh debug APK. Check the rest-timer notification with its Pause action, a reminder, the home-screen widget image, backup export and restore, the PDF, and edge-to-edge on the pushed screens. Then do an x86_64 release smoke test on the a16 emulator (R8, upgrade from the 1.6.x release with data).
9. **CI:** bump `flutter-version` in both workflow jobs to the same 3.50 patch; CI green.
10. Version bump (patch), docs (`CLAUDE.md` toolchain line, memory), merge.

## Risks
- AGP/Kotlin changes can break R8 or the merged manifest silently: step 2's manifest check and the release smoke test cover that.
- Flutter 3.50's Material changes can move pixels: the device pass is the check (no golden tests in this project).
- `flutter_body_atlas` sets the SDK floor: confirm it resolves on 3.50 before anything else in step 5.

Estimated effort: medium (mostly mechanical, with two fiddly spots: Built-in Kotlin and the font frame).

## Results (2026-12-12)
1. **Baseline:** the dev box is now on Flutter 3.47.9 (like CI). 697 tests green, `flutter analyze` 8 infos, the 3 session backtests byte-identical.
2. **AGP 9.1.1:** done. The debug build is fine, and the release merged manifest is byte-identical to 9.1.0's (no INTERNET). R8 is not checked yet: there is one x86_64 release build in step 8.
3. **Built-in Kotlin: blocked, reverted.** The app-side change (drop `kotlin-android`, `kotlinOptions` → `kotlin { compilerOptions { jvmTarget = JVM_17 } }`, `android.builtInKotlin=true`) fails while evaluating `:media_store_plus`: "The 'org.jetbrains.kotlin.android' plugin is no longer required … Remove [it] from this project's build file". With `builtInKotlin=false` the app must keep applying `kotlin-android` itself (it has Kotlin sources), so the app can't go first. Today it is only a warning; Flutter says the KGP allowance goes away in a future release.
4. **Plugins: nothing to upgrade.** media_store_plus 0.1.3 is the latest. home_widget 0.10.0 (latest) still applies KGP the same way as 0.9.4 and has breaking changes, so we stay on 0.9.4. Ways forward when it becomes urgent:
   - (a) wait for the authors;
   - (b) file the "Migrate plugin to built-in Kotlin" issue on both repos;
   - (c) vendor patched copies (each plugin is one `android/build.gradle` to edit) through `dependency_overrides` with a path.

   None of this blocks Flutter 3.50.
5. **Flutter 3.50.3** (latest 3.50 patch, Dart 3.14.3).
   - `pub get` changed only the lock (SDK package hashes, a new transitive `listen`) and the generated localizations.
   - `flutter_body_atlas` resolves.
   - `flutter analyze`: 89 infos, no warnings or errors. 80 of them are 3.50's new deprecation of `package:flutter/material.dart` in favour of the separate **`package:material_ui`**, and 1 is the generated `GlobalMaterialLocalizations.delegates`. The other 8 predate this upgrade.
   - CI runs `--no-fatal-infos`, so nothing blocks. Moving the imports to `material_ui` (a new dependency plus one import line in about 80 files) is its own later change, best done in a single sweep.
6. **Font-frame failures:** on 3.50, 10 files failed their first widget test, because the first google_fonts load of the bundled Inter ends with a late system-fonts frame callback. The new `test/flutter_test_config.dart` loads the four weights the app uses before any test runs. No test changed. 697 green twice, and the session backtests are byte-identical on Dart 3.14. A debug APK builds on 3.50.3 (first build about 10 minutes while the new engine artifacts download).
7. **Full verification:** done in step 6. 697 tests, analyze with infos only, backtests byte-identical.
8. **Device pass** on the a16 emulator (the phone was locked). Screens are in `~/scratch/coach-v2/n9/emu-350-*`.
   - **Debug build**, over the 1.6.1 install and its data: home; a Pull Revised workout with the check-in card and a set from the coach's target; the rest notification with Pause → "Recupero in pausa" / RIPRENDI; JSON export and the PDF report (72 pages, warm-ups listed); restore of that JSON (schema 14, 86 workouts, 1450 sets); the widget image re-rendered.
   - **x86_64 release build (R8 on):** builds without new keep rules. It launches on a fresh install, restores the same JSON, shows the Coach tab, and a set plus rest gives the ongoing notification (3 actions), where Pause works.
   - Not checked: a weekly reminder firing, and the widget on a home screen (only its image).
9. **CI:** both jobs pinned to 3.50.3.
10. **Version:** 1.6.2+31.

## Plugin and Kotlin watch (plan 7 Q5, from 2026-12-13)

### Where the two plugins stand
- **home_widget is not actually a blocker.** Since 0.9.x its `android/build.gradle` applies `kotlin-android` only when built-in Kotlin is off. Flutter's warning comes from a plain-text regex (`kgpRegexGroovy` in `FlutterPluginUtils.kt`) that doesn't see the `if`. Upstream: [#421](https://github.com/ABausG/home_widget/issues/421) and [#461](https://github.com/ABausG/home_widget/issues/461) (closed, "it does support it"), [#503](https://github.com/ABausG/home_widget/issues/503) (open, about the false warning). The maintainer will change the guard once a Flutter release requires it.
  - **Risk:** closing flutter/flutter#189770 on 2026-10-02, a Flutter contributor wrote that once the regex is patched, the guarded `apply plugin: 'kotlin-android'` will **fail the build**, not just warn. So a Flutter upgrade can break the build before home_widget releases a fix. If it does, use the vendoring plan below for home_widget too.
- **media_store_plus is the real blocker**, and it looks unmaintained: 0.1.3 is from 2024-09-22, the repository has had no push since, and "Migrate Plugin to Built-in Kotlin" ([#34](https://github.com/SNNafi/media_store_plus/issues/34), 2026-07-02) has no answer. It applies `kotlin-android` without a guard and still sets `compileSdkVersion 33` (hence the floor hook in `android/build.gradle`). The app uses it only in `lib/services/export_service.dart`, to save exports and the auto-backup to Downloads.
- **No new issues were filed:** both repositories already have them. A comment on media_store_plus #34 with our build error is possible, but nobody seems to read it.

### Vendoring plan (ready, not done)
Do this when a Flutter release turns the KGP warning into an error, or when you want built-in Kotlin anyway. Allow about an hour per plugin.
1. Copy the plugin from the pub cache into the repo: `cp -r ~/.pub-cache/hosted/pub.dev/media_store_plus-0.1.3 third_party/media_store_plus`. Keep its LICENSE, and add a `third_party/README.md` line saying what changed and why.
2. In `third_party/media_store_plus/android/build.gradle`:
   - drop the `buildscript` block (AGP and KGP come from the app) and `apply plugin: 'kotlin-android'`;
   - replace `kotlinOptions { jvmTarget = '1.8' }` with built-in Kotlin's `kotlin { compilerOptions { jvmTarget = JvmTarget.JVM_17 } }` and Java 17 `compileOptions`;
   - set `compileSdk 36`.
   For home_widget, delete the guarded `apply plugin` line in the same way.
3. In `pubspec.yaml`: `dependency_overrides: media_store_plus: { path: third_party/media_store_plus }`. Then `flutter pub get`.
4. Do the app side of step 3 above: drop `org.jetbrains.kotlin.android` from `android/app/build.gradle`, add `android.builtInKotlin=true`, and move the app's `kotlinOptions` to `compilerOptions`. Once no plugin needs it, the `compileSdk` floor hook in `android/build.gradle` can go too.
5. Verify:
   - a debug build with no KGP warning;
   - on the phone: JSON and CSV export land in Downloads, the auto-backup after a workout, and the home-screen widget refreshes;
   - a release build (R8) passes the same export check;
   - `flutter analyze` and the full suite.
6. Each month, check upstream. If either plugin ships a real fix, delete its copy and the override.

### Monthly `flutter pub outdated`
Run `flutter pub outdated --no-dev-dependencies` once a month and add a line here. Only upgrade inside a plan, with the full Definition of Done.
- **2026-12-13** (Flutter 3.50.3):
  - **Minor and patch versions within constraints:** fl_chart 1.2.0 → 1.3.2, file_picker 13.1.0 → 13.6.3, flutter_body_atlas 0.2.1 → 0.2.3, provider 6.1.5+1 → 6.1.6, sqflite 2.4.4+2 → 2.4.7.
  - **Major versions** that need a constraint change: flutter_local_notifications 23 (now 22.3.2), google_fonts 9 (8.2.1), home_widget 0.10 (0.9.4, which has breaking changes), cupertino_icons 2.
  - **Unchanged:** media_store_plus 0.1.3 is still the latest; material_ui 1.13.0 is current.
  - Nothing is upgraded yet. A good moment for the minor ones is the next plan that touches charts, export or notifications.
