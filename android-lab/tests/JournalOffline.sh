#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
src="${LAB_SOURCE:-../app/src/main/java/com/wwt2/xprinterhotspotlab}"
JOURNAL_TMP=$(mktemp -d)
export JOURNAL_TMP
trap 'rm -rf -- "$JOURNAL_TMP"' EXIT
# Two isolated JShell sessions test a process restart. Only generated fixtures enter this directory.
run_case() {
    {
        sed '/^package /d' "$src/LabJournal.java"
        cat JournalCases.jsh
        printf 'JournalCases.%s();\n' "$1"
    } | java --module jdk.jshell/jdk.internal.jshell.tool.JShellToolProvider --execution local -s -
}
out=$(run_case exercise 2>&1 && run_case restart 2>&1)
printf '%s\n' "$out"
[[ "$out" == $'Journal PASS 16\nRestart PASS 4' ]]
