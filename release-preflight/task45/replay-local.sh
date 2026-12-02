#!/usr/bin/env bash
# Linux standalone, no app build and no network. Run from exact Task 45 source.
set -euo pipefail
cd "$(git rev-parse --show-toplevel)"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
A=clean-discovery-app
L=lab-discovery/Sources
T=release-preflight/task45
test "$(git hash-object "$A/ConnectionSupport44.swift")" = e3c7de1051dbfb8b17be1b81f3020a7806094311
test "$(git hash-object "$L/Discovery.swift")" = cb8c6bd86f1535a32fe4285190ceab23657607ee
test "$(git hash-object "$L/AdapterDriver.swift")" = 475306a3ac671bd90ff5b642084813c0a62f48f9
test "$(git hash-object "$A/RuntimeOwnership34.swift")" = e2f6b31d6f50997c28eec91b5f71d65887965f4b
swiftc -swift-version 5 "$A/ConnectionSupport44.swift" release-preflight/task44/main.swift -o "$work/policy"
"$work/policy" | tee "$work/policy.log"
cmp "$work/policy.log" release-preflight/task44/result.log
swiftc -swift-version 5 -parse-as-library "$L/Discovery.swift" "$L/AdapterDriver.swift" "$A/RuntimeOwnership34.swift" "$A/ConnectionSupport44.swift" "$T/CoreCases.swift" -o "$work/core"
"$work/core" | tee "$work/core.log"
cmp "$work/core.log" "$T/core.log"
grep -Fx 'TOTAL CORE45 39/39' "$work/core.log"
echo 'TOTAL TASK45 LOCAL 56/56'
