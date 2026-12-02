#!/usr/bin/env bash
# Offline only; no native TCP, Wi-Fi traffic or app build.
set -euo pipefail
cd "$(git rev-parse --show-toplevel)"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
A=clean-discovery-app
L=lab-discovery/Sources
T=release-preflight/task54
test "$(git hash-object "$A/HotspotDiscovery46.swift")" = "$(git rev-parse HEAD:"$A/HotspotDiscovery46.swift")"
test "$(git hash-object "$L/Discovery.swift")" = 3f9bc65c5c12992e6646ec96b4b8c8dc3a5c2da3
test "$(git hash-object "$L/AdapterDriver.swift")" = 475306a3ac671bd90ff5b642084813c0a62f48f9
bash release-preflight/task51/replay.sh | tee "$work/v1.log"
grep -Fx 'TOTAL TASK51 134/134' "$work/v1.log"
swiftc -swift-version 5 -parse-as-library "$L/Discovery.swift" release-preflight/task53/RecoveryCases.swift -o "$work/recovery"
"$work/recovery" | tee "$work/recovery.log"
cmp "$work/recovery.log" release-preflight/task53/recovery.log
swiftc -swift-version 5 -parse-as-library "$L/Discovery.swift" "$L/AdapterDriver.swift" lab-discovery/AdapterTests/main.swift -o "$work/adapter"
"$work/adapter" | tee "$work/adapter.log"
cmp "$work/adapter.log" lab-discovery/evidence/adapter-swift-linux.log
swiftc -swift-version 5 -parse-as-library "$L/Discovery.swift" "$L/AdapterDriver.swift" "$A/RuntimeOwnership34.swift" "$A/ConnectionSupport46.swift" release-preflight/task45/CoreCases.swift -o "$work/core"
"$work/core" | tee "$work/core.log"
cmp "$work/core.log" release-preflight/task45/core.log
echo 'TOTAL TASK53 RECOVERY 93/93'
swiftc -swift-version 5 -parse-as-library "$L/Discovery.swift" "$A/HotspotDiscovery46.swift" "$T/LifecycleCases54.swift" -o "$work/lifecycle"
"$work/lifecycle" | tee "$work/lifecycle.log"
cmp "$work/lifecycle.log" "$T/lifecycle.log"
swiftc -frontend -parse -target arm64-apple-ios16.0 "$A/HotspotDiscovery46.swift"
echo 'TOTAL TASK54 247/247; native syntax only'
swiftc -swift-version 5 -parse-as-library "$L/Discovery.swift" "$A/HotspotDiscovery46.swift" release-preflight/task56/ReadyCases.swift -o "$work/ready"
"$work/ready" | tee "$work/ready.log"
cmp "$work/ready.log" release-preflight/task56/ready.log
echo 'TOTAL TASK56 261/261; native syntax only'
