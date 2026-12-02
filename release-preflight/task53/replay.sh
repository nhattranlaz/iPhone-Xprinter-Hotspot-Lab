#!/usr/bin/env bash
# Linux TCP recovery/core regression; no native sockets, Wi-Fi traffic, or iOS build.
set -euo pipefail
cd "$(git rev-parse --show-toplevel)"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
A=clean-discovery-app
L=lab-discovery/Sources
T=release-preflight/task53
test "$(git hash-object "$L/Discovery.swift")" = 3f9bc65c5c12992e6646ec96b4b8c8dc3a5c2da3
test "$(git hash-object "$A/HotspotDiscovery46.swift")" = f05549b8168a43b11169e35800e1030d3efa2a48
test "$(git hash-object "$L/AdapterDriver.swift")" = 475306a3ac671bd90ff5b642084813c0a62f48f9
swiftc -swift-version 5 -parse-as-library "$L/Discovery.swift" "$T/RecoveryCases.swift" -o "$work/recovery"
"$work/recovery" | tee "$work/recovery.log"
cmp "$work/recovery.log" "$T/recovery.log"
swiftc -swift-version 5 -parse-as-library "$L/Discovery.swift" "$L/AdapterDriver.swift" lab-discovery/AdapterTests/main.swift -o "$work/adapter"
"$work/adapter" | tee "$work/adapter.log"
cmp "$work/adapter.log" lab-discovery/evidence/adapter-swift-linux.log
swiftc -swift-version 5 -parse-as-library "$L/Discovery.swift" "$L/AdapterDriver.swift" "$A/RuntimeOwnership34.swift" "$A/ConnectionSupport46.swift" release-preflight/task45/CoreCases.swift -o "$work/core"
"$work/core" | tee "$work/core.log"
cmp "$work/core.log" release-preflight/task45/core.log
swiftc -frontend -parse -target arm64-apple-ios16.0 "$A/HotspotDiscovery46.swift"
echo 'TOTAL TASK53 93/93; native syntax only'
