#!/usr/bin/env bash
# Standalone Linux test executables, no iOS build, no network transmissions.
set -euo pipefail
cd "$(git rev-parse --show-toplevel)"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
export HOME="$work/home" XDG_DATA_HOME="$work/home/data" XDG_CONFIG_HOME="$work/home/config"
mkdir -p "$HOME" "$XDG_DATA_HOME" "$XDG_CONFIG_HOME"
A=clean-discovery-app
L=lab-discovery/Sources
T=release-preflight/task51
bash release-preflight/task50/replay.sh
common=("$A/ESPTouchV1.swift" "$A/V1HostSession.swift" "$A/V1RouteResolver.swift" "$A/V1HostOwner.swift" "$A/ProtocolParity46.swift" "$A/ProvisionContract33.swift" "$A/V1ProvisionEngine.swift")
swiftc -swift-version 5 "${common[@]}" "$T/WorkerCases.swift" -o "$work/worker"
"$work/worker" | tee "$work/worker.log"
cmp "$work/worker.log" "$T/worker.log"
python3 - "$work" <<'PY'
import pathlib,sys,hashlib
out=pathlib.Path(sys.argv[1])
raw=pathlib.Path('clean-discovery-app/CleanDiscoveryApp.swift').read_bytes()
assert hashlib.sha1(b'blob '+str(len(raw)).encode()+b'\0'+raw).hexdigest()=='f426306c7b4e8001bafb72541d6ddf501aa74a90'
s=raw[raw.index(b'@MainActor final class LabScreenModel:'):raw.index(b'@MainActor struct DiscoveryScreen:')]
assert len(s)==22885 and hashlib.sha1(s).hexdigest()=='1f53674ac9666a0c33b0d5a0c39dc93df30ed2aa'
for a,b in [
(b'let root=try FileManager.default.url(for:.applicationSupportDirectory,in:.userDomainMask,appropriateFor:nil,create:true)',b'let root=Fixture51.root!'),
(b'HostRouteOwner46(udp:DarwinHostUDP(journal:journal),inventory:DarwinHostInventory.read)',b'Fixture51.makeOwner(journal)')
]:
    assert s.count(a)==1
    s=s.replace(a,b)
(out/'Model.swift').write_bytes(b'import Foundation\n'+s)
PY
swiftc -swift-version 5 "$work/Model.swift" "$T/ModelDoubles.swift" "$T/ModelCases.swift" "${common[@]}" "$A/AutoHotspotRoute42.swift" "$A/PrinterTCPClient35.swift" "$L/Discovery.swift" "$L/AdapterDriver.swift" "$A/RuntimeOwnership34.swift" "$A/ConnectionSupport46.swift" -o "$work/model"
"$work/model" | tee "$work/model.log"
cmp "$work/model.log" "$T/model.log"
grep -Fx 'TOTAL WORKER51 17/17' "$work/worker.log"
grep -Fx 'TOTAL MODEL51 34/34' "$work/model.log"
echo 'TOTAL TASK51 134/134'
