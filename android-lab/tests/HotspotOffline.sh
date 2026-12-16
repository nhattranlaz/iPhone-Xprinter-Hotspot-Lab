#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
src=${LAB_SOURCE:-../app/src/main/java/com/wwt2/xprinterhotspotlab}
# Exercise only the already-on route, BSSID and event changes with inert doubles.
input=$(mktemp)
trap 'rm -f "$input"' EXIT
{
  sed '/^package /d' "$src/HotspotRoute.java" "$src/PrinterInputs.java"
  cat SessionFakes.jsh
  sed -E '/^(package|import) /d;s/\bNetworkInterface\b/FakeNic/g;s/\bMulticastSocket\b/FakeTx/g;s/\bDatagramSocket\b/FakeRx/g;s/Thread\.sleep/FakeClock.sleep/g' \
      "$src/HotspotLink.java" "$src/HostProvisioner.java"
  cat HotspotCases.jsh
} > "$input"
if grep -E 'new (DatagramSocket|MulticastSocket|Socket)\(|NetworkInterface\.' "$input"; then exit 1; fi
result=$(java --module jdk.jshell/jdk.internal.jshell.tool.JShellToolProvider --execution local -s - < "$input" 2>&1) || { printf "%s\n" "$result"; exit 1; }
printf '%s\n' "$result"
[[ "$result" == 'ExistingHotspot PASS 150' ]]
