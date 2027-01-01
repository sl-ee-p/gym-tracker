# Releases

Every Play build, traced to the commit it was built from (roadmap P1-M6).

- `tool/build_release.sh` builds from a clean `main`, runs `tool/release_check.sh` first, and appends a row here. The AAB, the R8 mapping, the Dart symbols and a `SHA256SUMS` file go to `~/platelog-release/<ver>+<code>/` on the dev box.
- Settings → About shows `<ver>+<code> · <commit>`; "dev" means the build was not made by the script.
- A tag `v<ver>+<code>` means verified (`docs/quality-bar.md`): `tool/build_release.sh tag` sets it once the release gates pass, after checking the AAB still matches its hash below. Then the status here changes to "verified" (and to the Play track once uploaded).

| Version | Built | Commit | AAB SHA-256 | Mapping SHA-256 | Status |
|---|---|---|---|---|---|
| 1.26.0+62 | 2026-12-25 | `0b8557c4233a40829b00e3bb4cd4a034f78293e1` | `3d58cf9b22d69d69433fae912fe88b3d8fa26c2c9c85eb2322596470d480734e` | `5223c26e3d2f2c577173b652aa48d12a89c3d5ccd287665e4b0d0583914b533c` | built, not verified; HCPP on, glitches on Vulkan phones: use 1.26.4 |
| 1.26.3+65 | 2026-12-27 | `f02d05abb23630f42b6642ae43e79fe00a949882` | `23bf5027021208cd58a5f1818f900a286f4c97bb30e729b377fb1efa429f5578` | `5223c26e3d2f2c577173b652aa48d12a89c3d5ccd287665e4b0d0583914b533c` | built, not verified; HCPP on, glitches on Vulkan phones: use 1.26.4 |
| 1.38.0+79 | 2026-12-30 | `3f5bf52029ac403c0e8903fb5c59d50e99e49757` | `24855d434ba19df7fe99176ade6b0eb39d96b3f7e15ae8734f94c71fb5d89c67` | `6ba4ad8495cfd5e5b309cdfe38855a052903860cd0225bddc5a3d1c10cd77e21` | in production on Play since 30 Dec 2026, on the owner's word; the update checked on their phone and on an emulator, the full `device-checks.md` not run, so no tag |
| 1.39.0+80 | 2026-12-30 | `a2caa85f865751f4a6f7970f2cd80a9dc7807891` | `73951692ee1a0e5aa89cde3aafb01117b5a22429c84373505746684982a83fa9` | `dccb7f5299a0b3155805646be874ece330dcba2aa35fd4916497dc33fe794d92` | in production on Play since 30 Dec 2026, on the owner's word; the update from 1.38.0 checked on an emulator with the exact bundle, the full `device-checks.md` not run, so no tag. Known Lows: plan 12, section 0 |
| 1.40.0+84 | 2026-12-31 | `4d2c8f01adb7dc3000d78b91afc7e67b4c423b18` | `e1dc66022b87948137451d3750b8360776a99f7909267f4883e8a759d9367e97` | `dccb7f5299a0b3155805646be874ece330dcba2aa35fd4916497dc33fe794d92` | on beta on Play since 31 Dec 2026, on the owner's word; the update from 1.39.0 with an open workout checked on an emulator with the exact bundle, the full `device-checks.md` not run, so no tag |
| 1.43.0+88 | 2026-12-31 | `21fe6c54e6def2c3b328558c18b012dabec2722b` | `bfd73c502f1545c884ad7fc71b180d1b9d5734fab2ff7546010666d9d33e3e23` | `586ecbca3bc8df6001ac222d81be610afdf1f2ef32a127f37c93d4c0b49d1652` | on beta on Play since 31 Dec 2026, on the owner's word (releases B, C and D of plan 13); the update from 1.40.0 with an open workout checked on an emulator with the exact bundle, the full `device-checks.md` not run, so no tag |
| 1.44.0+89 | 2027-01-01 | `bc6fde64e3126444e3025f494be8d0485eea0b4f` | `49c93da69e79fb0b8c0b1149a1dcacc88b5761dc956f0917de2ba7607e97325a` | `51edb97525d5ee97708a67b0f761d9f59246fd4a29b1caf24a9b57cd0eae17c5` | on beta and in production on Play since 1 Jan 2027, on the owner's word (releases A to E of plan 13 for production); the update from 1.39.0 and from 1.43.0 with an open workout checked on an emulator with the exact bundle, the full `device-checks.md` not run, so no tag |
| 1.45.0+91 | 2027-01-01 | `7a1a97b1c35eb9a9396e5484b66bdee3105c1a1f` | `1d532efda14e69259f0988d4fef61dd51c0765865a3403b69def552e20db8860` | `51edb97525d5ee97708a67b0f761d9f59246fd4a29b1caf24a9b57cd0eae17c5` | on beta on Play since 1 Jan 2027, on the owner's word (release G of plan 13); production waits until they have tried it. The update from 1.44.0 (v19 to v20) with an open workout checked on an emulator with the exact bundle, the full `device-checks.md` not run, so no tag |
| 1.45.1+92 | 2027-01-01 | `8fa7e90092a5f58560385a3b6ca97c1653281897` | `9bbf25c0ef4d86c06e27a0bd7967bada7c8f3db3ecadd9f53d40a27e9d0d5a02` | `51edb97525d5ee97708a67b0f761d9f59246fd4a29b1caf24a9b57cd0eae17c5` | on beta on Play since 1 Jan 2027, on the owner's word, in place of 1.45.0; production waits until they have tried it. The update from 1.45.0 with an open workout checked on an emulator with the exact bundle, v19 to v20 with 1.45.0, the full `device-checks.md` not run, so no tag |

## Before provenance

Built by hand, with no commit recorded and no tag. The hashes are of the copies still on the dev box (16 Dec 2026).

| Version | Built | File | AAB SHA-256 | Notes |
|---|---|---|---|---|
| 1.0.0+8 | 2026-10-20 | (not kept) | — | first internal/closed testing build |
| 1.0.0+10 | 2026-11-08 | `~/platelog-1.0.0-10.aab` | `d22225900a8bccc8406eaa559800ec9436d597a00520a685e3b42e990ba2cc30` | R8 on; superseded by +11 |
| 1.0.0+11 | 2026-11-08 | `~/platelog-1.0.0-11.aab` | `5c0f69706ac39a746b8a092495a55f992a1302e9a085ada1fce1593ad194e99a` | mapping bundled |
| 1.1.0+16 | 2026-11-12 | `~/platelog-1.1.0-16.aab` | `268282793101d545b1eeb184cd121ad196f51406613e5d80953c69365f57955f` | built from `feature/coach` |
| 1.2.1+18 | 2026-11-13 | `~/platelog-1.2.1-18.aab` | `4185719956cc76145444e44ee2390e461086137251b444ec6d2ee3592be11d78` | last build before this log |

### Where they are (P1-M1, closed 2026-12-16)

- **The owner's phone:** the build with the first version of the coach, by the owner (16 Dec). Its 9 Dec backup is schema v10, which only the 1.2.x builds have, so it is **presumably 1.2.1+18** (the only v10 AAB; 1.2.0+17 was never built as an AAB). Its next update runs the v11 → v17 migrations.
- **Play tracks, read through the API on 30 Dec 2026:** production 1.26.3 (65), beta and alpha 1.0.0 (9), internal 1.0.0 (8); then 1.38.0 (79) and 1.39.0 (80), each on beta and production; 1.40.0 (84) on beta on 31 Dec, replaced there by 1.43.0 (88) the same day; 1.44.0 (89) on beta and production on 1 Jan 2027; 1.45.0 (91) on beta the same day, replaced there by 1.45.1 (92). Before that: unknown. 1.0.0+8 was reported on internal/closed testing (plan 6, 13 Dec); nothing later is recorded as uploaded. The owner closed the point as not mattering: the next release is checked against the phone's version, and the Console shows the tracks when it is uploaded.
