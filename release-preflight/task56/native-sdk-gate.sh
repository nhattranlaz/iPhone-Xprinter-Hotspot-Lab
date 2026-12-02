#!/usr/bin/env bash
# Typecheck only; separately authorized macOS, no app build or upload.
set -euo pipefail
cd "$(git rev-parse --show-toplevel)"
test "$(git hash-object clean-discovery-app/HotspotDiscovery46.swift)" = "$(git rev-parse HEAD:clean-discovery-app/HotspotDiscovery46.swift)"
bash release-preflight/task51/native-sdk-gate.sh
echo 'APPLE SDK TASK56 TYPECHECK PASS'
