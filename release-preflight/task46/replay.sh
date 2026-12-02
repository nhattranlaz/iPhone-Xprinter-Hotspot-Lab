#!/usr/bin/env bash
# Linux standalone tests; no iOS build, network traffic or secrets.
set -euo pipefail
cd "$(git rev-parse --show-toplevel)"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
A=clean-discovery-app
L=lab-discovery/Sources
W=lab-esptouch/wire-27
H=lab-esptouch/host-28
R=lab-esptouch/host-29
T=release-preflight/task46
test "$(git hash-object "$A/ProtocolParity46.swift")" = 6803def4102e3cc5c17dfc413df7dddf02039564
test "$(git hash-object "$A/HostRouteOwner46.swift")" = 47851edd16b052a16dd2438529f6831ec98f192d
test "$(git hash-object "$A/ConnectionSupport46.swift")" = 866198944b40bda9f6fed4ec531cf2ac52c5b2e8
test "$(git hash-object "$H/HostSession.swift")" = 0d832a022a0082e50ca9f784e44ed51f09b35a40
test "$(git hash-object "$W/WireCandidate.swift")" = 6e321bbf421e45426b6034a0be6845a7df00e5b8
test "$(git hash-object "$R/HostRouteOwner.swift")" = ad0ed6973162c74c2e8a0c4e477fcfd561592e02
swiftc -swift-version 5 -parse-as-library "$H/HostSession.swift" "$W/WireCandidate.swift" "$R/HostRouteOwner.swift" "$A/HostRouteOwner46.swift" "$A/ProtocolParity46.swift" "$A/ConnectionSupport46.swift" "$T/ParityCases.swift" -o "$work/parity"
"$work/parity" | tee "$work/parity.log"
cmp "$work/parity.log" "$T/parity.log"
swiftc -swift-version 5 "$A/ConnectionSupport46.swift" release-preflight/task44/main.swift -o "$work/policy"
"$work/policy" | tee "$work/policy.log"
cmp "$work/policy.log" release-preflight/task44/result.log
swiftc -swift-version 5 -parse-as-library "$L/Discovery.swift" "$L/AdapterDriver.swift" "$A/RuntimeOwnership34.swift" "$A/ConnectionSupport46.swift" release-preflight/task45/CoreCases.swift -o "$work/core"
"$work/core" | tee "$work/core.log"
cmp "$work/core.log" release-preflight/task45/core.log
echo 'TOTAL TASK46 79/79'
