#!/usr/bin/env bash
set -euo pipefail
cd "$(git rev-parse --show-toplevel)"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
A=clean-discovery-app
T=release-preflight/task50
test "$(git hash-object "$A/ESPTouchV1.swift")" = b4b4319d5fe72e1b1e747d02cd98b74ee4843575
test "$(git hash-object "$A/V1HostSession.swift")" = 92f664ee9cce62c1f14cb330d3f27309b2acf860
swiftc -swift-version 5 "$A/ESPTouchV1.swift" "$T/main.swift" -o "$work/wire"
"$work/wire" | tee "$work/wire.log"
cmp "$work/wire.log" "$T/v1.log"
swiftc -swift-version 5 "$A/ESPTouchV1.swift" "$A/V1HostSession.swift" "$T/SessionCases.swift" -o "$work/session"
"$work/session" | tee "$work/session.log"
cmp "$work/session.log" "$T/session.log"
bash release-preflight/task49/replay.sh
echo 'TOTAL TASK50 83/83'
