#!/usr/bin/env bash
# Standalone Linux tests only; no iOS build, credentials or network sends.
set -euo pipefail
cd "$(git rev-parse --show-toplevel)"
[[ "$(uname -s)" == Linux ]]
command -v swiftc >/dev/null
command -v clang >/dev/null
swiftc --version
clang --version
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
W=lab-esptouch/wire-27
H=lab-esptouch/host-28
R=lab-esptouch/host-29
D=lab-esptouch/route-30
N=lab-esptouch/netmask-39
A=clean-discovery-app
L=lab-discovery
U=lab-ui
swift=(swiftc -swift-version 5 -parse-as-library -I "$N")
count=0
verify() {
    local name=$1 expected=$2 reference=$3
    grep -Fx "TOTAL $expected/$expected" "$work/$name.log"
    cmp "$work/$name.log" "$reference"
    count=$((count+expected))
}
run() {
    local name=$1 expected=$2 reference=$3
    shift 3
    "$work/$name" "$@" | tee "$work/$name.log"
    verify "$name" "$expected" "$reference"
}
"${swift[@]}" "$W/WireCandidate.swift" "$W/WireCandidateTests.swift" -o "$work/wire"
run wire 70 "$W/result.log" "$W/vectors26.json" "$W/extended-vectors.json"
"${swift[@]}" "$W/WireCandidate.swift" "$H/HostSession.swift" "$H/HostSessionTests.swift" -o "$work/host"
run host 42 "$H/result.log"
"${swift[@]}" "$W/WireCandidate.swift" "$H/HostSession.swift" "$R/HostRouteOwner.swift" "$R/HostRouteOwnerTests.swift" -o "$work/route"
run route 38 "$R/result.log"
"${swift[@]}" "$D/NativeRouteDiagnostic.swift" "$D/NativeRouteDiagnosticTests.swift" -o "$work/diag"
run diag 21 "$D/result.log"
"${swift[@]}" "$A/ProvisionContract33.swift" "$U/ui-33/ContractCases.swift" -o "$work/contract"
run contract 22 "$U/ui-33/contract.log"
"${swift[@]}" "$W/WireCandidate.swift" "$H/HostSession.swift" "$R/HostRouteOwner.swift" "$A/ProvisionContract33.swift" "$A/ProvisionEngine33.swift" "$U/ui-33/EngineCases.swift" -o "$work/engine"
run engine 22 "$U/ui-33/engine.log"
"${swift[@]}" "$A/RuntimeOwnership34.swift" "$U/ui-34/OwnershipCases.swift" -o "$work/ownership"
run ownership 42 "$U/ui-34/ownership.log"
"${swift[@]}" "$A/PrinterTCPClient35.swift" "$U/ui-35/PrintCases.swift" -o "$work/print"
run print 33 "$U/ui-35/print.log"
"${swift[@]}" "$A/PrinterTCPClient35.swift" "$A/RuntimeOwnership34.swift" "$U/ui-35/IntegrationCases.swift" -o "$work/composition"
run composition 26 "$U/ui-35/integration.log"
"${swift[@]}" "$L/Sources/Discovery.swift" "$L/Sources/AdapterDriver.swift" "$L/AdapterTests/main.swift" -o "$work/discovery"
run discovery 27 "$L/evidence/adapter-swift-linux.log"
"${swift[@]}" "$L/Sources/Discovery.swift" "$L/Sources/AdapterDriver.swift" "$A/RuntimeOwnership34.swift" "$A/PrinterTCPClient35.swift" "$U/ui-36/DriverIntegrationCases.swift" -o "$work/integration"
run integration 43 "$U/ui-36/integration.log"
bash "$U/ui-37/run.sh" | tee "$work/model.log"
[[ $(grep -Fxc 'TOTAL 38/38' "$work/model.log") == 1 ]]
[[ $(grep -Fxc 'TOTAL 15/15' "$work/model.log") == 1 ]]
count=$((count+53))
clang -std=c11 -Wall -Wextra -Werror -fsanitize=address,undefined -fno-sanitize-recover=all "$N/DecoderTests.c" -o "$work/netmask-c"
run netmask-c 22 "$N/c.log"
"${swift[@]}" "$N/SwiftDecoderTests.swift" -o "$work/netmask-swift"
run netmask-swift 7 "$N/swift.log"
[[ "$count" == 468 ]]
echo 'TOTAL CORE 468/468'
