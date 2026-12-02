#!/usr/bin/env bash
# Native typecheck only on separately approved macOS; no archive or upload.
set -euo pipefail
cd "$(git rev-parse --show-toplevel)"
test "$(git hash-object clean-discovery-app/HotspotDiscovery46.swift)" = 20e546fdf1fa9cb1602cf844a3d6465a1b1367ee
test "$(git hash-object lab-discovery/Sources/Discovery.swift)" = 3f9bc65c5c12992e6646ec96b4b8c8dc3a5c2da3
bash release-preflight/task51/native-sdk-gate.sh
echo 'APPLE SDK TCP54 TYPECHECK PASS'
