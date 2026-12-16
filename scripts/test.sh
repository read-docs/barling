#!/usr/bin/env bash
# Runs the unit tests.
#
# Prefers Xcode's toolchain when it is installed: with only the Command Line Tools, SwiftPM 6.4
# sometimes fails to load the Swift Testing macro plugin ("plugin for module 'TestingMacros'
# not found"). In that case this script retries, but only for that exact error.
set -uo pipefail
cd "$(dirname "$0")/.."

XCODE=/Applications/Xcode.app/Contents/Developer
if [[ -z "${DEVELOPER_DIR:-}" && -d "$XCODE" ]]; then
    # Separate scratch path so Xcode and CLT build caches never mix.
    DEVELOPER_DIR="$XCODE" exec swift test --scratch-path .build-xcode "$@"
fi

for attempt in 1 2 3 4 5; do
    out="$(swift test "$@" 2>&1)"
    status=$?
    if [[ $status == 0 ]] || ! grep -q "plugin for module 'TestingMacros' not found" <<<"$out"; then
        break
    fi
    echo "(Swift Testing macro plugin failed to load, retrying: attempt $attempt)" >&2
done
echo "$out"
exit $status
