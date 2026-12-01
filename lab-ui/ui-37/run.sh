#!/usr/bin/env bash
set -euo pipefail
cd "$(git rev-parse --show-toplevel)"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
export HOME="$work/home" XDG_DATA_HOME="$work/home/data"
mkdir -p "$HOME" "$XDG_DATA_HOME"
python3 - "$work" <<'PY'
import pathlib, sys, hashlib
out = pathlib.Path(sys.argv[1])
raw = pathlib.Path('clean-discovery-app/CleanDiscoveryApp.swift').read_bytes()
def blob(b):
    return hashlib.sha1(b'blob '+str(len(b)).encode()+b'\0'+b).hexdigest()
assert blob(raw) == 'e0691b816dc58a7d667395eb846bddb237674434', 'baseline source differs'
s = raw[raw.index(b'@MainActor final class LabScreenModel:'):raw.index(b'@MainActor struct DiscoveryScreen:')]
assert blob(s) == 'e5680097da349a4adf2cd175152d8921ef855f52', 'model extraction differs'
(out/'Model.swift').write_bytes(b'import Foundation\n'+s)
for a,b in [
    (b'private let hostOwner: HostRouteOwner? = nil',b'private let hostOwner: HostRouteOwner? = ProvisionFixture37.owner'),
    (b'private var releaseAuthorized: Bool { false }',b'private var releaseAuthorized: Bool { ProvisionFixture37.release }'),
    (b'private func verifiedTarget() -> HostRoute? { nil }',b'private func verifiedTarget() -> HostRoute? { ProvisionFixture37.target }'),
    (b'private func verifiedMode() -> VerifiedProvisionMode33? { nil }',b'private func verifiedMode() -> VerifiedProvisionMode33? { ProvisionFixture37.mode }'),
]:
    assert s.count(a)==1
    s=s.replace(a,b)
(out/'MockOnlyModel.swift').write_bytes(b'import Foundation\n'+s)
PY
common=(lab-discovery/Sources/Discovery.swift lab-discovery/Sources/AdapterDriver.swift clean-discovery-app/PrinterTCPClient35.swift clean-discovery-app/RuntimeOwnership34.swift clean-discovery-app/ProvisionContract33.swift clean-discovery-app/ProvisionEngine33.swift lab-esptouch/wire-27/WireCandidate.swift lab-esptouch/host-28/HostSession.swift lab-esptouch/host-29/HostRouteOwner.swift)
testdir=lab-ui/ui-37
swiftc -swift-version 5 "$work/Model.swift" "$testdir/Doubles.swift" "$testdir/ModelCases.swift" "${common[@]}" -o "$work/model"
"$work/model" | tee "$work/model.log"
cmp "$work/model.log" "$testdir/model.log"
swiftc -swift-version 5 "$work/MockOnlyModel.swift" "$testdir/Doubles.swift" "$testdir/HostDoubles.swift" "$testdir/HostCases.swift" "${common[@]}" -o "$work/host"
"$work/host" | tee "$work/host.log"
cmp "$work/host.log" "$testdir/host.log"
