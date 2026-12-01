#!/usr/bin/env bash
# Current source, offline only. The historical 468 suite runs separately on its exact baseline.
set -euo pipefail
cd "$(git rev-parse --show-toplevel)"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
export HOME="$work/home" XDG_DATA_HOME="$work/home/data"
mkdir -p "$HOME" "$XDG_DATA_HOME"
W=lab-esptouch/wire-27
H=lab-esptouch/host-28
R=lab-esptouch/host-29
A=clean-discovery-app
L=lab-discovery
T=release-preflight/task42
# Replay 415 historical cases that do not require the formerly locked model.
# Preserve the original regression script and logs byte-for-byte.
python3 - "$work" <<'PY'
import pathlib,sys
out=pathlib.Path(sys.argv[1])
p=pathlib.Path('release-preflight/build7-release-41/regression-linux.sh')
s=p.read_text()
a=s.index('bash "$U/ui-37/run.sh"')
b=s.index('clang -std=c11',a)
assert 'count=$((count+53))' in s[a:b]
s=s[:a]+s[b:]
s=s.replace('[[ "$count" == 468 ]]','[[ "$count" == 415 ]]').replace('TOTAL CORE 468/468','TOTAL CURRENT SHARED 415/415')
(out/'shared.sh').write_text(s)
PY
bash "$work/shared.sh" | tee "$work/shared.log"
grep -Fx 'TOTAL CURRENT SHARED 415/415' "$work/shared.log"
cat "$T/route-test-prefix.swift.txt" "$A/AutoHotspotRoute42.swift" "$T/route-test-suffix.swift.txt" > "$work/route.swift"
swift "$work/route.swift" | tee "$work/route.log"
cmp "$work/route.log" "$T/route-selector.log"
grep -Fx '16/16 PASS; pure selector with copied model definitions, no sockets' "$work/route.log"
cat "$A/RuntimeOwnership34.swift" "$T/ownership-tests.swift.txt" > "$work/ownership.swift"
swift "$work/ownership.swift" | tee "$work/ownership.log"
cmp "$work/ownership.log" "$T/ownership.log"
grep -Fx '13/13 PASS; actual ownership source, no sockets' "$work/ownership.log"
# Exact model extraction, substituting only native transport construction with
# controlled mock owner. Route selection and V2 mode stay production code.
python3 - "$work" <<'PY'
import pathlib,sys,hashlib
out=pathlib.Path(sys.argv[1])
p=pathlib.Path('clean-discovery-app/CleanDiscoveryApp.swift')
raw=p.read_bytes()
def blob(b): return hashlib.sha1(b'blob '+str(len(b)).encode()+b'\0'+b).hexdigest()
assert blob(raw)=='b43afdde5dbd1163fe06bca361d5f1f010f8024a'
s=raw[raw.index(b'@MainActor final class LabScreenModel:'):raw.index(b'@MainActor struct DiscoveryScreen:')]
a=b'HostRouteOwner(udp:DarwinHostUDP(),inventory:DarwinHostInventory.read)'
assert s.count(a)==1
s=s.replace(a,b'LiveFixture43.owner')
(out/'Model.swift').write_bytes(b'import Foundation\n'+s)
d=pathlib.Path('lab-ui/ui-37/Doubles.swift').read_text()
a='var launched:[Request]=[], stopped:[Request]=[]'
assert d.count(a)==1
(out/'Doubles.swift').write_text(d.replace(a,a+'\n    var closureUncertain=false'))
PY
swiftc -swift-version 5 "$work/Model.swift" "$work/Doubles.swift" lab-ui/ui-37/HostDoubles.swift release-preflight/build8-release-43/LiveCases.swift "$L/Sources/Discovery.swift" "$L/Sources/AdapterDriver.swift" "$A/PrinterTCPClient35.swift" "$A/RuntimeOwnership34.swift" "$A/ProvisionContract33.swift" "$A/ProvisionEngine33.swift" "$A/AutoHotspotRoute42.swift" "$W/WireCandidate.swift" "$H/HostSession.swift" "$R/HostRouteOwner.swift" -o "$work/live"
"$work/live" | tee "$work/live.log"
grep -Fx 'TOTAL LIVE 15/15' "$work/live.log"
echo 'TOTAL CURRENT 459/459'
