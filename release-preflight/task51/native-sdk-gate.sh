#!/usr/bin/env bash
# Apple SDK typecheck only. No signing, archive, upload, or automatic run.
set -euo pipefail
cd "$(git rev-parse --show-toplevel)"
[[ "$(uname -s)" == Darwin ]]
test "$(git hash-object clean-discovery-app/V1DarwinUDP.swift)" = 716af46e54dc09f70d3639b13d9bddbd40ce8639
test "$(git hash-object clean-discovery-project.yml)" = 093a7b667ecfb391857d8cefcbf897e39840450f
test "$(git hash-object clean-discovery-app/CleanDiscoveryApp.swift)" = f426306c7b4e8001bafb72541d6ddf501aa74a90
xcodebuild -version
SDK=$(xcrun --sdk iphoneos --show-sdk-path)
xcrun --sdk iphoneos --show-sdk-version
sources=()
while IFS= read -r path; do
  test -f "$path"
  sources+=("$path")
done < <(sed -nE 's/^      - ([^ ]+\.swift)$/\1/p' clean-discovery-project.yml)
test "${#sources[@]}" -eq 18
test "$(printf '%s\n' "${sources[@]}" | sort -u | wc -l | tr -d ' ')" -eq 18
xcrun --sdk iphoneos swiftc -swift-version 5 -parse-as-library -typecheck \
  -target arm64-apple-ios16.0 -sdk "$SDK" -module-name XprinterDiscoveryLab \
  -I lab-esptouch/netmask-39 \
  -import-objc-header clean-discovery-app/CleanDiscovery-Bridging-Header.h \
  "${sources[@]}"
echo 'APPLE SDK V1 TYPECHECK PASS'
