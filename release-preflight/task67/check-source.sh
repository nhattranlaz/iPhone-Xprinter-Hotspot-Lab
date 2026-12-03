#!/usr/bin/env bash
# Locked source verification. No network or application build.
set -euo pipefail
cd "$(git rev-parse --show-toplevel)"
python3 - <<'PY'
import hashlib,json,pathlib,re
m=json.loads(pathlib.Path('release-preflight/task67/source-manifest.json').read_text())
assert m['diagnosticLiveApproved'] is False
assert m['targetSwiftCount']==21 and m['expectedAssertions']==397
for f in m['files']:
    b=pathlib.Path(f['path']).read_bytes()
    actual=hashlib.sha1(b'blob '+str(len(b)).encode()+b'\0'+b).hexdigest()
    if actual!=f['gitBlob']: raise SystemExit('BLOCKED source mismatch: '+f['path'])
project=pathlib.Path('clean-discovery-project.yml').read_text()
target=re.findall(r'^      - ([^ ]+\.swift)$',project,re.M)
assert len(target)==len(set(target))==21
assert all(x in {f['path'] for f in m['files']} for x in target)
source=pathlib.Path('clean-discovery-app/CleanDiscoveryApp.swift').read_text()
assert source.count('private static let diagnosticLiveApproved = false')==1
print(f"PASS {len(m['files'])} locked file pins; 21 target Swift files; live UDP disabled")
PY
