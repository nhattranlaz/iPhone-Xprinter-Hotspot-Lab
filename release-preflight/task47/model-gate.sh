#!/usr/bin/env bash
# Linux model gate: exact production model extraction and actual worker, no iOS build.
set -euo pipefail
cd "$(git rev-parse --show-toplevel)"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
export HOME="$work/home" XDG_DATA_HOME="$work/home/data" XDG_CONFIG_HOME="$work/home/config"
mkdir -p "$HOME" "$XDG_DATA_HOME" "$XDG_CONFIG_HOME"
A=clean-discovery-app
L=lab-discovery/Sources
T=release-preflight/task47
W=lab-esptouch/wire-27
H=lab-esptouch/host-28
R=lab-esptouch/host-29
python3 - "$work" <<'PY'
import pathlib,sys,hashlib
out=pathlib.Path(sys.argv[1])
def blob(b): return hashlib.sha1(b'blob '+str(len(b)).encode()+b'\0'+b).hexdigest()
raw=pathlib.Path('clean-discovery-app/CleanDiscoveryApp.swift').read_bytes()
assert blob(raw)=='1651a5d4afc4f0518c6446d4f41e617d0b011ef6'
s=raw[raw.index(b'@MainActor final class LabScreenModel:'):raw.index(b'@MainActor struct DiscoveryScreen:')]
assert hashlib.sha1(s).hexdigest()=='0b70fef9e21add2f0e458e3019d271cbbd363900'
for a,b in [
 (b'let root=try FileManager.default.url(for:.applicationSupportDirectory,in:.userDomainMask,appropriateFor:nil,create:true)',b'let root=Fixture47.root!'),
 (b'HostRouteOwner46(udp:DarwinHostUDP(journal:journal),inventory:DarwinHostInventory.read)',b'Fixture47.makeOwner(journal)')
]:
 assert s.count(a)==1
 s=s.replace(a,b)
(out/'Model.swift').write_bytes(b'import Foundation\n'+s)
raw=pathlib.Path('lab-ui/ui-37/Doubles.swift').read_bytes()
assert blob(raw)=='2d8ddd86d9e7bc7b0e84b30cc747203ed4e014c5'
d=raw.decode()
a='    init(store: ProfileStore) {\n        precondition(Self.testStore != nil)\n        self.store=Self.testStore'
b='    var closureUncertain=false\n    init(store: ProfileStore, journal: ConnectionLog44) {\n        self.store=store'
assert d.count(a)==1
(out/'Doubles.swift').write_text(d.replace(a,b))
PY
swiftc -swift-version 5 "$work/Model.swift" "$work/Doubles.swift" "$T/ModelCases.swift" "$A/ProvisionEngine46.swift" "$A/ProvisionContract33.swift" "$A/AutoHotspotRoute42.swift" "$A/PrinterTCPClient35.swift" "$L/Discovery.swift" "$L/AdapterDriver.swift" "$A/RuntimeOwnership34.swift" "$A/ConnectionSupport46.swift" "$R/HostRouteOwner.swift" "$A/HostRouteOwner46.swift" "$H/HostSession.swift" "$A/ProtocolParity46.swift" "$W/WireCandidate.swift" -o "$work/model"
"$work/model" | tee "$work/model.log"
cmp "$work/model.log" "$T/model.log"
grep -Fx 'TOTAL MODEL47 37/37' "$work/model.log"
