#!/usr/bin/env python3
"""Checks the merged release manifest: permissions and the HCPP switch.

PlateLog promises to work offline: the privacy policy says it has no Internet
permission, and Play Billing's datatransport adds one that the main manifest
strips (tools:node="remove"). This fails if INTERNET comes back, or if any
permission appears that isn't listed below, so a new plugin can't add one
unnoticed. A permission added on purpose goes in ALLOWED in the same commit,
after the privacy policy and the Play Data safety form are checked.

It also fails unless the manifest turns HCPP off in so many words. Left out,
`flutter build` may turn it on (it did from 1.26.0 to 1.26.3), after this check
has run: Gradle alone doesn't add it. See the comment in AndroidManifest.xml.

Run after `./gradlew :app:processReleaseManifest` (tool/release_check.sh and
CI do both):
    python3 tool/check_release_manifest.py [path/to/AndroidManifest.xml]
"""

import sys
import xml.etree.ElementTree as ET

DEFAULT = ("build/app/intermediates/merged_manifests/release/"
           "processReleaseManifest/AndroidManifest.xml")
ANDROID = "{http://schemas.android.com/apk/res/android}"

# Each entry: why the app has it.
ALLOWED = {
    # Rest timer and reminders (flutter_local_notifications).
    "android.permission.POST_NOTIFICATIONS",
    "android.permission.SCHEDULE_EXACT_ALARM",
    "android.permission.RECEIVE_BOOT_COMPLETED",
    "android.permission.VIBRATE",
    # WorkManager (androidx.work, pulled in by home_widget).
    "android.permission.WAKE_LOCK",
    "android.permission.ACCESS_NETWORK_STATE",
    "android.permission.FOREGROUND_SERVICE",
    # Added by androidx.core for receivers registered as not exported.
    "com.slp.platelog.DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION",
}

# Never allowed, whatever ALLOWED says.
FORBIDDEN = {"android.permission.INTERNET"}

HCPP = "io.flutter.embedding.android.EnableHcpp"


def main() -> int:
    path = sys.argv[1] if len(sys.argv) > 1 else DEFAULT
    try:
        root = ET.parse(path).getroot()
    except (OSError, ET.ParseError) as e:
        print(f"FAIL cannot read {path}: {e}")
        return 2
    found = sorted({
        p.get(ANDROID + "name")
        for tag in ("uses-permission", "uses-permission-sdk-23")
        for p in root.iter(tag)
    })
    bad = [p for p in found if p in FORBIDDEN or p not in ALLOWED]
    for p in found:
        print(("FAIL " if p in bad else "ok   ") + p)
    if bad:
        print(f"FAIL {len(bad)} permission(s) not allowed in the release "
              "manifest (tool/check_release_manifest.py)")
        return 1
    print(f"OK   {len(found)} permissions, all allowed, no INTERNET")
    hcpp = [m.get(ANDROID + "value") for m in root.iter("meta-data")
            if m.get(ANDROID + "name") == HCPP]
    if hcpp != ["false"]:
        print(f'FAIL {HCPP} must be there and "false", found {hcpp}')
        return 1
    print("OK   HCPP off")
    return 0


if __name__ == "__main__":
    sys.exit(main())
