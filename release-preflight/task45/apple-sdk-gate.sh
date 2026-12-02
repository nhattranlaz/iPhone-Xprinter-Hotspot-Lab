#!/usr/bin/env bash
# Prepared for separately authorized Apple SDK validation. No signing/archive/upload.
set -euo pipefail
cd "$(git rev-parse --show-toplevel)"
[[ "$(uname -s)" == Darwin ]]
command -v xcodebuild >/dev/null
xcodebuild -version
SDK=$(xcrun --sdk iphoneos --show-sdk-path)
xcrun --sdk iphoneos --show-sdk-version
# Use exact Swift paths from current approved project manifest; no legacy duplicates.
sources=()
while IFS= read -r path; do
  test -f "$path"
  sources+=("$path")
done < <(sed -nE 's/^      - ([^ ]+\.swift)$/\1/p' clean-discovery-project.yml)
test "${#sources[@]}" -ge 20
xcrun --sdk iphoneos swiftc -swift-version 5 -parse-as-library -typecheck \
  -target arm64-apple-ios16.0 -sdk "$SDK" -module-name XprinterDiscoveryLab \
  -I lab-esptouch/netmask-39 \
  -import-objc-header clean-discovery-app/CleanDiscovery-Bridging-Header.h \
  "${sources[@]}"
echo 'APPLE SDK TYPECHECK PASS'
