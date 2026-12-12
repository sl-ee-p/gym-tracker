# Flutter upgrade plan (3.47 → 3.50)

Status: steps 1–4 run on 2026-12-12 on `chore/flutter-3.50` (see "Results" at the end); next is step 5.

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
