#!/usr/bin/env bash
# Separate macOS approval required. Typecheck only; no app archive or upload.
set -euo pipefail
cd "$(git rev-parse --show-toplevel)"
[[ "$(uname -s)" == Darwin ]]
grep -Fq 'private static let diagnosticLiveApproved = false' clean-discovery-app/CleanDiscoveryApp.swift
SDK=$(xcrun --sdk iphoneos --show-sdk-path)
sources=()
while IFS= read -r path; do
  test -f "$path"
  test "$(git hash-object "$path")" = "$(git rev-parse HEAD:"$path")"
  sources+=("$path")
done < <(sed -nE 's/^      - ([^ ]+\.swift)$/\1/p' clean-discovery-project.yml)
test "${#sources[@]}" -eq 21
test "$(printf '%s\n' "${sources[@]}" | sort -u | wc -l | tr -d ' ')" -eq 21
xcrun --sdk iphoneos swiftc -swift-version 5 -parse-as-library -typecheck \
  -target arm64-apple-ios16.0 -sdk "$SDK" -module-name XprinterDiscoveryLab \
  -I lab-esptouch/netmask-39 \
  -import-objc-header clean-discovery-app/CleanDiscovery-Bridging-Header.h \
  "${sources[@]}"
echo 'APPLE SDK TASK66 TYPECHECK PASS'
