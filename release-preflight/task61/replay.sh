#!/usr/bin/env bash
# Standalone Swift regression only; no iOS application build or network traffic.
set -euo pipefail
cd "$(git rev-parse --show-toplevel)"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
A=clean-discovery-app
L=lab-discovery/Sources
T=release-preflight/task61
test "$(git hash-object "$L/Discovery.swift")" = bbd7763cd0bbf1da809fc75731303a9fce48aa2d
test "$(git hash-object "$L/AdapterDriver.swift")" = e38630d5fa6a075cc35551113b772ae2a5496a1c
swiftc -swift-version 5 -parse-as-library "$L/Discovery.swift" "$T/Cases61.swift" -o "$work/core"
"$work/core" | tee "$work/core.log"
cmp "$work/core.log" "$T/core.log"
swiftc -swift-version 5 -parse-as-library "$L/Discovery.swift" "$L/AdapterDriver.swift" "$T/AdapterCases61.swift" -o "$work/adapter"
"$work/adapter" | tee "$work/adapter.log"
cmp "$work/adapter.log" "$T/adapter.log"
# Historical test fixtures remain immutable; replay current core against old contracts.
swiftc -swift-version 5 -parse-as-library "$L/Discovery.swift" release-preflight/task53/RecoveryCases.swift -o "$work/recovery53"
"$work/recovery53" | tee "$work/recovery53.log"
cmp "$work/recovery53.log" release-preflight/task53/recovery.log
swiftc -swift-version 5 -parse-as-library "$L/Discovery.swift" "$L/AdapterDriver.swift" lab-discovery/AdapterTests/main.swift -o "$work/adapter53"
"$work/adapter53" | tee "$work/adapter53.log"
cmp "$work/adapter53.log" lab-discovery/evidence/adapter-swift-linux.log
# Full current Model (only the same two original mock OS boundaries substituted).
python3 - "$work" <<'PY'
import pathlib,sys,subprocess
out=pathlib.Path(sys.argv[1])
path='clean-discovery-app/CleanDiscoveryApp.swift'
raw=pathlib.Path(path).read_bytes()
assert subprocess.check_output(['git','hash-object',path])==subprocess.check_output(['git','rev-parse','HEAD:'+path])
s=raw[raw.index(b'@MainActor final class LabScreenModel:'):raw.index(b'@MainActor struct DiscoveryScreen:')]
for a,b in [
(b'let root=try FileManager.default.url(for:.applicationSupportDirectory,in:.userDomainMask,appropriateFor:nil,create:true)',b'let root=Fixture51.root!'),
(b'HostRouteOwner46(udp:DarwinHostUDP(journal:journal),inventory:DarwinHostInventory.read)',b'Fixture51.makeOwner(journal)')
]:
    assert s.count(a)==1
    s=s.replace(a,b)
(out/'Model.swift').write_bytes(b'import Foundation\n'+s)
PY
common=("$A/ESPTouchV1.swift" "$A/V1HostSession.swift" "$A/V1RouteResolver.swift" "$A/V1HostOwner.swift" "$A/ProtocolParity46.swift" "$A/ProvisionContract33.swift" "$A/V1ProvisionEngine.swift")
swiftc -swift-version 5 "$work/Model.swift" release-preflight/task51/ModelDoubles.swift "$T/ModelCases61.swift" "${common[@]}" "$A/AutoHotspotRoute42.swift" "$A/PrinterTCPClient35.swift" "$L/Discovery.swift" "$L/AdapterDriver.swift" "$A/RuntimeOwnership34.swift" "$A/ConnectionSupport46.swift" -o "$work/model61"
"$work/model61" | tee "$work/model61.log"
grep -Fx 'TOTAL MODEL61 40/40' "$work/model61.log"
echo 'Task61 targeted replay complete; full current 261 regression and native gate still required.'
