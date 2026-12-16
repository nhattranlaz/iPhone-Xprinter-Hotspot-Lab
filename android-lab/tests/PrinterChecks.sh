#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
src=${LAB_SOURCE:-../app/src/main/java/com/wwt2/xprinterhotspotlab}
input=$(mktemp)
trap 'rm -f "$input"' EXIT
{
  sed '/^package /d' "$src/HotspotRoute.java"
  sed '/^class PrinterCases/,$d' PrinterCases.jsh
  sed -E '/^(package|import) /d;s/\bSocket\b/FakeSocket/g' "$src/PrinterTcp.java"
  sed -n '/^class PrinterCases/,$p' PrinterCases.jsh
  printf '\nnew PrinterCases().run();\n'
} > "$input"
if grep -E 'new (DatagramSocket|MulticastSocket|Socket)\(|getByName\(' "$input"; then exit 1; fi
result=$(java --module jdk.jshell/jdk.internal.jshell.tool.JShellToolProvider --execution local -s - < "$input" 2>&1) || { printf "%s\n" "$result"; exit 1; }
printf '%s\n' "$result"
[[ "$result" == "PrinterTcp PASS 110" ]]
