#!/usr/bin/env bash
# Builds a Play release that can be traced to one commit (roadmap P1-M6).
# Run it only when the owner asks for a release build.
#
#   tool/build_release.sh          build, record, copy (no tag)
#   tool/build_release.sh tag      tag the recorded build, once the release
#                                  gates in docs/quality-bar.md have passed
#
# The build:
#   - refuses a dirty tree, a branch other than main (ALLOW_BRANCH=1 to
#     override), and a version that was already built or tagged;
#   - runs tool/release_check.sh;
#   - passes --dart-define=GIT_SHA/GIT_DIRTY, so Settings → About shows the
#     commit, and splits the Dart symbols out;
#   - refuses an AAB signed with the debug key;
#   - copies the AAB, the R8 mapping and the symbols to
#     ~/platelog-release/<ver>+<code>/ with a SHA256SUMS file;
#   - appends a row to docs/RELEASES.md and commits it (not pushed).
# A release tag means "verified" (docs/quality-bar.md), so the build never
# tags: `tag` does, after checking the AAB still matches the recorded hash.
set -euo pipefail
cd "$(dirname "$0")/.."

if [[ -z "${JAVA_HOME:-}" && -d "$HOME/dev/jdk17" ]]; then
  export JAVA_HOME="$HOME/dev/jdk17"
fi

die() { echo "build_release: $*" >&2; exit 1; }

full=$(sed -n 's/^version: *//p' pubspec.yaml)
ver=${full%%+*}
code=${full##*+}
[[ -n "$ver" && "$code" =~ ^[0-9]+$ ]] || die "can't read the version from pubspec.yaml"
name="$ver+$code"
tag="v$name"
out="$HOME/platelog-release/$name"
aab_name="platelog-$ver-$code.aab"
log=docs/RELEASES.md

clean_tree() {
  [[ -z "$(git status --porcelain)" ]] || {
    git status --short
    die "the tree has uncommitted or untracked changes"
  }
}

if [[ "${1:-}" == "tag" ]]; then
  git rev-parse -q --verify "refs/tags/$tag" >/dev/null && die "$tag already exists"
  row=$(grep -F "| $name |" "$log" || true)
  [[ -n "$row" ]] || die "$name is not in $log: build it first"
  commit=$(awk -F'|' '{gsub(/[ `]/,"",$4); print $4}' <<<"$row")
  want=$(awk -F'|' '{gsub(/[ `]/,"",$5); print $5}' <<<"$row")
  have=$(sha256sum "$out/$aab_name" | cut -d' ' -f1)
  [[ "$have" == "$want" ]] || die "$out/$aab_name doesn't match the hash in $log"
  git tag -a "$tag" "$commit" -m "PlateLog $name (AAB sha256 $want)"
  echo "Tagged $tag on $commit. Push it with: git push origin $tag"
  exit 0
fi
[[ $# -eq 0 ]] || die "unknown argument: $1"

clean_tree
branch=$(git rev-parse --abbrev-ref HEAD)
[[ "$branch" == main || "${ALLOW_BRANCH:-}" == 1 ]] ||
  die "on '$branch': releases come from main (ALLOW_BRANCH=1 to override)"
git rev-parse -q --verify "refs/tags/$tag" >/dev/null && die "$tag already exists"
grep -qF "| $name |" "$log" && die "$name is already in $log: bump the version"
[[ ! -e "$out" ]] || die "$out already exists"

sha=$(git rev-parse HEAD)

tool/release_check.sh

symbols="build/symbols/$name"
rm -rf "$symbols"
flutter build appbundle --release \
  --dart-define=GIT_SHA="$sha" --dart-define=GIT_DIRTY=false \
  --split-debug-info="$symbols"

aab=build/app/outputs/bundle/release/app-release.aab
mapping=build/app/outputs/mapping/release/mapping.txt
[[ -f "$aab" ]] || die "no AAB at $aab"
[[ -f "$mapping" ]] || die "no R8 mapping at $mapping"
if "${JAVA_HOME:+$JAVA_HOME/bin/}keytool" -printcert -jarfile "$aab" | grep -q "CN=Android Debug"; then
  die "the AAB is signed with the debug key (android/key.properties?)"
fi
# The build must not have changed a tracked file, or the SHA would lie.
clean_tree

mkdir -p "$out"
cp "$aab" "$out/$aab_name"
cp "$mapping" "$out/mapping.txt"
python3 -m zipfile -c "$out/symbols.zip" "$symbols"
(cd "$out" && sha256sum "$aab_name" mapping.txt symbols.zip > SHA256SUMS)
aab_sha=$(sha256sum "$out/$aab_name" | cut -d' ' -f1)
map_sha=$(sha256sum "$out/mapping.txt" | cut -d' ' -f1)

row=$(printf '| %s | %s | `%s` | `%s` | `%s` | built, not verified |' \
  "$name" "$(date +%F)" "$sha" "$aab_sha" "$map_sha")
# Goes at the end of the first table (its separator has six columns).
ROW="$row" python3 - "$log" <<'PY'
import os, sys
path = sys.argv[1]
lines = open(path).read().split("\n")
i = lines.index("|---|---|---|---|---|---|") + 1
while i < len(lines) and lines[i].startswith("|"):
    i += 1
lines.insert(i, os.environ["ROW"])
open(path, "w").write("\n".join(lines))
PY
git add "$log"
git commit -q -m "Record the $name release build" -m "AAB sha256 $aab_sha"

echo
echo "Built $name from $sha"
echo "  $out/"
echo "  AAB sha256 $aab_sha"
echo "Next: the release gates in docs/quality-bar.md, then tool/build_release.sh tag"
