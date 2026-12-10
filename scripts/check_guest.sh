#!/usr/bin/env bash
# Local checks only. The optional destination runs the normal scheme on a simulator.
set -euo pipefail
cd "$(dirname "$0")/.."
if [[ $# -gt 1 ]]; then
    echo 'Usage: scripts/check_guest.sh [simulator-UDID]' >&2
    exit 2
fi
python3 scripts/test_menu.py
python3 scripts/check_guest_contrast.py
bash scripts/verify_clean_code.sh
plutil -lint YarMinsk.xcodeproj/project.pbxproj Resources/Info.plist Configuration/YarMinsk.entitlements
find Sources Tests UITests -name '*.swift' -print0 | xargs -0 swiftc -frontend -parse
if [[ $# == 0 ]]; then
    echo 'Static checks completed. Pass a simulator UDID to run XCTest and UI tests.'
    exit 0
fi
if [[ ! "$1" =~ ^[0-9a-fA-F-]+$ ]]; then
    echo 'Expected a simulator UDID.' >&2
    exit 2
fi
unset YAR_FIREBASE_LIVE_TEST
xcodebuild test -project YarMinsk.xcodeproj -scheme YarMinsk -configuration Debug \
    -destination "platform=iOS Simulator,id=$1" -parallel-testing-enabled NO
