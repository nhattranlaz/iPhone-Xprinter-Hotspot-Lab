#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
src=../app/src/main/java/com/wwt2/xprinterhotspotlab
if [[ -n "${LAB_SOURCE:-}" ]]; then src="$LAB_SOURCE"; fi
# Evaluate the Java decision logic in JShell with inert transport, time, SDK and OS doubles.
# Deliberately avoid Android/Gradle, real network interfaces, real sockets, and DNS names.
input=$(mktemp)
trap 'rm -f "$input"' EXIT
{
  sed '/^package /d' "$src/HotspotRoute.java"
  cat RouteCases.jsh SessionFakes.jsh
  sed -E '/^(package|import) /d;s/\bNetworkInterface\b/FakeNic/g;s/\bMulticastSocket\b/FakeTx/g;s/\bDatagramSocket\b/FakeRx/g;s/Thread\.sleep/FakeClock.sleep/g' \
      "$src/PrinterInputs.java" "$src/HotspotLink.java" "$src/HostProvisioner.java"
  cat SessionCases.jsh
} > "$input"
if grep -E 'new (DatagramSocket|MulticastSocket|Socket)\(|NetworkInterface\.' "$input"; then exit 1; fi
result=$(java --module jdk.jshell/jdk.internal.jshell.tool.JShellToolProvider --execution local -s - < "$input" 2>&1) || { printf "%s\n" "$result"; exit 1; }
printf '%s\n' "$result"
[[ "$result" == $'HotspotRoute PASS 54\nHotspotSession PASS 48' ]]
