#!/usr/bin/env bash
# The automated half of the release gate (docs/quality-bar.md). Run it on the
# commit you are about to build; tool/build_release.sh runs it first.
#   1. flutter analyze --fatal-infos and the full test suite;
#   2. the coach guard on the synthetic history (the CI checks), and on the
#      owner's real data when the dev-box baselines are present;
#   3. the merged release manifest: no INTERNET, no permission outside the
#      allowlist in tool/check_release_manifest.py;
#   4. the upload key is present, so a release can't fall back to debug signing.
# Exits non-zero on the first failure.
set -euo pipefail
cd "$(dirname "$0")/.."

# Gradle needs JDK 17; the dev box keeps it outside the system path.
if [[ -z "${JAVA_HOME:-}" && -d "$HOME/dev/jdk17" ]]; then
  export JAVA_HOME="$HOME/dev/jdk17"
fi

step() { printf '\n== %s\n' "$*"; }

step "Analyze"
flutter analyze --fatal-infos

step "Tests"
flutter test

step "Coach guard (synthetic)"
dart run tool/make_synthetic_history.dart test/fixtures/synthetic_history.json
dart run tool/make_synthetic_history.dart --varied test/fixtures/synthetic_varied.json
dart run tool/coach_backtest.dart test/fixtures/synthetic_history.json test/fixtures/synthetic_backtest.md
dart run tool/coach_backtest.dart --sets test/fixtures/synthetic_history.json test/fixtures/synthetic_backtest_sets.md
dart run tool/coach_backtest.dart --review test/fixtures/synthetic_varied.json test/fixtures/synthetic_varied_review.md
dart run tool/coach_backtest.dart --deload test/fixtures/synthetic_varied.json test/fixtures/synthetic_varied_deload.md
dart run tool/coach_backtest.dart --bodyweight test/fixtures/synthetic_varied.json test/fixtures/synthetic_varied_bodyweight.md
dart run tool/coach_backtest.dart --outcomes test/fixtures/synthetic_history.json test/fixtures/synthetic_outcomes.md
dart run tool/coach_backtest.dart --outcomes test/fixtures/synthetic_varied.json test/fixtures/synthetic_varied_outcomes.md
dart run tool/coach_backtest.dart --context test/fixtures/synthetic_varied.json test/fixtures/synthetic_varied_context.md
git diff --exit-code -- \
  test/fixtures/synthetic_history.json \
  test/fixtures/synthetic_varied.json \
  test/fixtures/synthetic_backtest.md \
  test/fixtures/synthetic_backtest_sets.md \
  test/fixtures/synthetic_varied_review.md \
  test/fixtures/synthetic_varied_deload.md \
  test/fixtures/synthetic_varied_bodyweight.md \
  test/fixtures/synthetic_outcomes.md \
  test/fixtures/synthetic_varied_outcomes.md \
  test/fixtures/synthetic_varied_context.md

step "Coach guard (real data)"
# Personal data, dev box only. Its absence is not a failure, but it is said.
guard="$HOME/scratch/plan7/guard.sh"
if [[ -x "$guard" && -f "$HOME/scratch/coach-v2/backup-2026-12-10.json" ]]; then
  "$guard"
else
  echo "SKIPPED: $guard or its backups are not on this machine"
fi

step "Release manifest"
(cd android && ./gradlew -q :app:processReleaseManifest)
python3 tool/check_release_manifest.py

step "Signing"
if [[ -f android/key.properties && -f android/app/upload-keystore.jks ]]; then
  echo "OK   upload key present"
else
  echo "FAIL android/key.properties or the upload keystore is missing:"
  echo "     a release would be debug-signed, and Play rejects that"
  exit 1
fi

printf '\nrelease_check: all checks passed on %s\n' "$(git rev-parse --short HEAD)"
