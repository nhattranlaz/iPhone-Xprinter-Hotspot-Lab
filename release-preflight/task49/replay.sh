#!/usr/bin/env bash
set -euo pipefail
cd "$(git rev-parse --show-toplevel)"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
A=clean-discovery-app/PrinterTCPClient35.swift
T=release-preflight/task49
test "$(git hash-object "$A")" = 161b788a3259725b65937ab89267f52f67e76835
swiftc -swift-version 5 "$A" "$T/CutCases.swift" -o "$work/cut"
"$work/cut" | tee "$work/cut.log"
cmp "$work/cut.log" "$T/cut.log"
swiftc -swift-version 5 "$A" lab-ui/ui-35/PrintCases.swift -o "$work/lifecycle"
"$work/lifecycle" | tee "$work/lifecycle.log"
cmp "$work/lifecycle.log" lab-ui/ui-35/print.log
echo 'TOTAL TASK49 39/39'
