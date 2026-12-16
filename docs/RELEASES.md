# Releases

Every Play build, traced to the commit it was built from (roadmap P1-M6).

- `tool/build_release.sh` builds from a clean `main`, runs `tool/release_check.sh` first, and appends a row here. The AAB, the R8 mapping, the Dart symbols and a `SHA256SUMS` file go to `~/platelog-release/<ver>+<code>/` on the dev box.
- Settings → About shows `<ver>+<code> · <commit>`; "dev" means the build was not made by the script.
- A tag `v<ver>+<code>` means verified (`docs/quality-bar.md`): `tool/build_release.sh tag` sets it once the release gates pass, after checking the AAB still matches its hash below. Then the status here changes to "verified" (and to the Play track once uploaded).

| Version | Built | Commit | AAB SHA-256 | Mapping SHA-256 | Status |
|---|---|---|---|---|---|

## Before provenance

Built by hand, with no commit recorded and no tag. The hashes are of the copies still on the dev box (16 Dec 2026).

| Version | Built | File | AAB SHA-256 | Notes |
|---|---|---|---|---|
| 1.0.0+8 | 2026-10-20 | (not kept) | — | first internal/closed testing build |
| 1.0.0+10 | 2026-11-08 | `~/platelog-1.0.0-10.aab` | `d22225900a8bccc8406eaa559800ec9436d597a00520a685e3b42e990ba2cc30` | R8 on; superseded by +11 |
| 1.0.0+11 | 2026-11-08 | `~/platelog-1.0.0-11.aab` | `5c0f69706ac39a746b8a092495a55f992a1302e9a085ada1fce1593ad194e99a` | mapping bundled |
| 1.1.0+16 | 2026-11-12 | `~/platelog-1.1.0-16.aab` | `268282793101d545b1eeb184cd121ad196f51406613e5d80953c69365f57955f` | built from `feature/coach` |
| 1.2.1+18 | 2026-11-13 | `~/platelog-1.2.1-18.aab` | `4185719956cc76145444e44ee2390e461086137251b444ec6d2ee3592be11d78` | last build before this log |

Which of these reached which Play track is P1-M1 (the owner's Play facts).
