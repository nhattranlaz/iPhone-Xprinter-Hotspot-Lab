#!/usr/bin/env bash
# Candidate gate, NOT executed in task 45; full app model with synthetic boundaries.
set -euo pipefail
cd "$(git rev-parse --show-toplevel)"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
export HOME="$work/home" XDG_DATA_HOME="$work/home/data" XDG_CONFIG_HOME="$work/home/config"
mkdir -p "$HOME" "$XDG_DATA_HOME" "$XDG_CONFIG_HOME"
A=clean-discovery-app
L=lab-discovery/Sources
T=release-preflight/task45
W=lab-esptouch/wire-27
H=lab-esptouch/host-28
R=lab-esptouch/host-29
python3 - "$work" <<'PY'
import pathlib,sys,hashlib
out=pathlib.Path(sys.argv[1])
def blob(b): return hashlib.sha1(b'blob '+str(len(b)).encode()+b'\0'+b).hexdigest()
raw=pathlib.Path('clean-discovery-app/CleanDiscoveryApp.swift').read_bytes()
assert blob(raw)=='60ea5b81743d8ecd2a5eb79532b374fde9fdb043'
s=raw[raw.index(b'@MainActor final class LabScreenModel:'):raw.index(b'@MainActor struct DiscoveryScreen:')]
for a,b in [
    (b'let root=try FileManager.default.url(for:.applicationSupportDirectory,in:.userDomainMask,appropriateFor:nil,create:true)',b'let root=Fixture45.root!'),
    (b'HostRouteOwner(udp:DarwinHostUDP(journal:journal),inventory:DarwinHostInventory.read)',b'Fixture45.makeOwner(journal)'),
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
swiftc -swift-version 5 "$work/Model.swift" "$work/Doubles.swift" lab-ui/ui-37/HostDoubles.swift "$T/ModelCases.swift" "$L/Discovery.swift" "$L/AdapterDriver.swift" "$A/PrinterTCPClient35.swift" "$A/RuntimeOwnership34.swift" "$A/ProvisionContract33.swift" "$A/ProvisionEngine33.swift" "$A/AutoHotspotRoute42.swift" "$A/ConnectionSupport44.swift" "$W/WireCandidate.swift" "$H/HostSession.swift" "$R/HostRouteOwner.swift" -o "$work/model"
"$work/model" | tee "$work/model.log"
grep -Fx 'TOTAL MODEL45 24/24' "$work/model.log"
