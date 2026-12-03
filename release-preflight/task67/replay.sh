#!/usr/bin/env bash
# Planned clean Linux standalone regression. Not an iOS application build.
set -euo pipefail
cd "$(git rev-parse --show-toplevel)"
[[ "$(uname -s)" == Linux ]]
bash release-preflight/task67/check-source.sh
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
export HOME="$work/home" XDG_DATA_HOME="$work/home/data" XDG_CONFIG_HOME="$work/home/config"
mkdir -p "$HOME" "$XDG_DATA_HOME" "$XDG_CONFIG_HOME"
A=clean-discovery-app
L=lab-discovery/Sources
R=release-preflight/task64
D=release-preflight/task65
python3 - "$work" <<'PY'
import pathlib,sys,hashlib
raw=pathlib.Path('clean-discovery-app/CleanDiscoveryApp.swift').read_bytes()
s=raw[raw.index(b'@MainActor final class LabScreenModel:'):raw.index(b'@MainActor struct DiscoveryScreen:')]
assert len(s)==27503 and hashlib.sha1(s).hexdigest()=='db32b4bca58afeebcb51b563d2d108afce7ce13d'
for a,b in [
(b'let root=try FileManager.default.url(for:.applicationSupportDirectory,in:.userDomainMask,appropriateFor:nil,create:true)',b'let root=Fixture51.root!'),
(b'HostRouteOwner46(udp:DarwinHostUDP(journal:journal),inventory:DarwinHostInventory.read)',b'Fixture51.makeOwner(journal)')
]:
    assert s.count(a)==1
    s=s.replace(a,b)
(pathlib.Path(sys.argv[1])/'Model.swift').write_bytes(b'import Foundation\n'+s)
PY
common=("$A/ESPTouchV1.swift" "$A/V1HostSession.swift" "$A/V1RouteResolver.swift" "$A/V1HostOwner.swift" "$A/ProtocolParity46.swift" "$A/ProvisionContract33.swift" "$A/V1ProvisionEngine.swift")
model=("$work/Model.swift" release-preflight/task51/ModelDoubles.swift "${common[@]}" "$A/AutoHotspotRoute42.swift" "$A/PrinterTCPClient35.swift" "$L/Discovery.swift" "$L/AdapterDriver.swift" "$A/RuntimeOwnership34.swift" "$A/ConnectionSupport46.swift" "$R/ResearchReply64.swift" "$D/Diagnostic65.swift")
run() {
  local name="$1" count="$2" expected="$3"; shift 3
  swiftc -swift-version 5 "$@" -o "$work/$name"
  "$work/$name" | tee "$work/$name.log"
  cmp "$work/$name.log" "$expected"
  test "$(grep -c '^PASS ' "$work/$name.log")" = "$count"
}
run v1 27 release-preflight/task50/v1.log "$A/ESPTouchV1.swift" release-preflight/task50/main.swift
run session 17 release-preflight/task50/session.log "$A/ESPTouchV1.swift" "$A/V1HostSession.swift" release-preflight/task50/SessionCases.swift
run cut 6 release-preflight/task49/cut.log "$A/PrinterTCPClient35.swift" release-preflight/task49/CutCases.swift
run print 33 lab-ui/ui-35/print.log "$A/PrinterTCPClient35.swift" lab-ui/ui-35/PrintCases.swift
run worker 17 release-preflight/task51/worker.log "${common[@]}" release-preflight/task51/WorkerCases.swift
run recovery53 27 release-preflight/task53/recovery.log "$L/Discovery.swift" release-preflight/task53/RecoveryCases.swift
run adapter53 27 lab-discovery/evidence/adapter-swift-linux.log "$L/Discovery.swift" "$L/AdapterDriver.swift" lab-discovery/AdapterTests/main.swift
run core45 39 release-preflight/task45/core.log "$L/Discovery.swift" "$L/AdapterDriver.swift" "$A/RuntimeOwnership34.swift" "$A/ConnectionSupport46.swift" release-preflight/task45/CoreCases.swift
run lifecycle54 20 release-preflight/task54/lifecycle.log "$L/Discovery.swift" "$A/HotspotDiscovery46.swift" release-preflight/task54/LifecycleCases54.swift
run ready56 14 release-preflight/task56/ready.log "$L/Discovery.swift" "$A/HotspotDiscovery46.swift" release-preflight/task56/ReadyCases.swift
run core61 25 release-preflight/task61/core.log "$L/Discovery.swift" release-preflight/task61/Cases61.swift
run adapter61 15 release-preflight/task61/adapter.log "$L/Discovery.swift" "$L/AdapterDriver.swift" release-preflight/task61/AdapterCases61.swift
run research64 25 release-preflight/task64/research64.log "$L/Discovery.swift" "$A/ESPTouchV1.swift" "$R/ResearchReply64.swift" "$R/ResearchCases64.swift"
run diagnostic65 31 release-preflight/task65/diagnostic65.log "$L/Discovery.swift" "$A/ESPTouchV1.swift" "$A/V1HostSession.swift" "$A/V1RouteResolver.swift" "$A/AutoHotspotRoute42.swift" "$A/ProtocolParity46.swift" "$A/RuntimeOwnership34.swift" "$R/ResearchReply64.swift" "$D/Diagnostic65.swift" "$D/DiagnosticCases65.swift"
run ModelCases63 40 release-preflight/task63/ModelCases63.log "${model[@]}" release-preflight/task63/ModelCases63.swift
run AuthorizationCases63 13 release-preflight/task63/AuthorizationCases63.log "${model[@]}" release-preflight/task63/AuthorizationCases63.swift
run IdentityGate62 3 release-preflight/task63/IdentityGate62.log "${model[@]}" release-preflight/task62/IdentityGate62.swift
run integration66 18 release-preflight/task66/integration66.log "${model[@]}" release-preflight/task66/IntegrationCases66.swift
echo 'TOTAL TASK67 397/397; standalone Linux regression only'
