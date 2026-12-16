#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
src="${LAB_SOURCE:-../app/src/main/java/com/wwt2/xprinterhotspotlab}"
PROFILE_TMP=$(mktemp -d)
export PROFILE_TMP
trap 'rm -rf -- "$PROFILE_TMP"' EXIT
# Exercise production parsing and storage using synthetic literals and private temporary files.
run_case() {
    {
        sed '/^package /d' "$src/HotspotRoute.java" "$src/PrinterInputs.java" "$src/PrinterProfile.java"
        cat ProfileCases.jsh
        printf 'ProfileCases.%s();\n' "$1"
    } | java --module jdk.jshell/jdk.internal.jshell.tool.JShellToolProvider --execution local -s -
}
out=$(run_case exercise 2>&1 && run_case restart 2>&1)
printf '%s\n' "$out"
[[ "$out" == $'Profile PASS 54\nProfile restart PASS 11' ]]
