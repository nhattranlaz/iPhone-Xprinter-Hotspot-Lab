#!/usr/bin/env bash
# Run only after separate approval on a standard, ephemeral macOS runner.
# Checks only: no application build, codesign invocation, archive or upload.
set +x
set -euo pipefail
umask 077
cd "$(git rev-parse --show-toplevel)"
[[ "$(uname -s)" == Darwin ]]
[[ "${EXPECTED_PREFLIGHT_SHA:-}" =~ ^[0-9a-f]{40}$ ]]
test "$(git rev-parse HEAD)" = "$EXPECTED_PREFLIGHT_SHA"
test "${GITHUB_EVENT_NAME:-}" = workflow_dispatch
test "${GITHUB_REF_NAME:-}" = clean-connection
test "${GITHUB_RUN_NUMBER:-}" = 1
test "${GITHUB_RUN_ATTEMPT:-}" = 1
test "${OWNER_CONFIRMED:-}" = true
python3 - <<'PY'
import json,os
from pathlib import Path
p=json.loads(Path(os.environ['GITHUB_EVENT_PATH']).read_text())
assert p['repository']['private'] is False
PY
bash release-preflight/task67/check-source.sh
python3 - <<'PY'
import re,subprocess
x=subprocess.check_output(['xcodebuild','-version'],text=True)
s=subprocess.check_output(['xcrun','--sdk','iphoneos','--show-sdk-version'],text=True).strip()
m=re.search(r'^Xcode (\d+)(?:\.|$)',x,re.M)
n=re.fullmatch(r'(\d+)(?:\.\d+)*',s)
assert m and n and int(m[1])>=26 and int(n[1])>=26
print('PASS Xcode and iOS SDK minimum 26')
PY
bash release-preflight/task66/native-sdk-gate.sh
for v in APPLE_TEAM_ID KEY_ID ISSUER_ID API_KEY CERT CERT_PASSWORD PROFILE SEEN_BUILDS; do
  test -n "${!v:-}" || { echo "BLOCKED missing required input: $v"; exit 1; }
done
work=$(mktemp -d "${RUNNER_TEMP:?}/xpl-native68.XXXXXXXX")
keychain="$work/check.keychain-db"
cleanup() { security delete-keychain "$keychain" >/dev/null 2>&1 || true; rm -rf -- "$work"; }
trap cleanup EXIT
export CHECK_DIR="$work"
PYTHONPATH=release-preflight python3 - <<'PY'
import base64,json,os,pathlib
from verify_release import candidate_check
p=pathlib.Path(os.environ['CHECK_DIR'])
try:
    seen=json.loads(os.environ['SEEN_BUILDS'])
    candidate_check('13',seen)
    assert set(map(str,range(4,13))).issubset(seen)
    (p/'seen.json').write_text(json.dumps(seen))
    for k,name in [('CERT','cert.p12'),('PROFILE','profile.mobileprovision')]:
        b=base64.b64decode(''.join(os.environ[k].split()),validate=True)
        assert b
        (p/name).write_bytes(b)
except Exception:
    raise SystemExit('BLOCKED invalid signing inputs or Owner-attested build inventory')
print('PASS supplied inventory and decoded input structure; ASC not independently verified')
PY
security cms -D -i "$work/profile.mobileprovision" > "$work/profile.plist" 2>/dev/null || { echo 'BLOCKED profile decode'; exit 1; }
python3 release-preflight/verify_release.py --profile "$work/profile.plist" --team "$APPLE_TEAM_ID" --build 13 --seen-builds "$work/seen.json"
password=$(openssl rand -hex 24)
security create-keychain -p "$password" "$keychain" >/dev/null 2>&1
security unlock-keychain -p "$password" "$keychain" >/dev/null 2>&1
security import "$work/cert.p12" -P "$CERT_PASSWORD" -t cert -f pkcs12 -k "$keychain" -T /usr/bin/codesign >/dev/null 2>&1 || { echo 'BLOCKED distribution identity import'; exit 1; }
security find-identity -v -p codesigning "$keychain" > "$work/identities.txt" 2>/dev/null
python3 - <<'PY'
import hashlib,os,pathlib,plistlib,re
p=pathlib.Path(os.environ['CHECK_DIR'])
profile=plistlib.loads((p/'profile.plist').read_bytes())
valid=set(re.findall(r'^\s*\d+\)\s+([A-Fa-f0-9]{40})\s+"Apple Distribution:',(p/'identities.txt').read_text(),re.M))
allowed={hashlib.sha1(c).hexdigest().upper() for c in profile['DeveloperCertificates']}
assert len({x.upper() for x in valid}&allowed)==1, 'BLOCKED missing or ambiguous valid distribution identity in profile'
print('PASS exactly one valid imported Apple Distribution identity authorized by profile')
PY
unset password CERT CERT_PASSWORD PROFILE API_KEY
printf '%s\n' 'NATIVE PREFLIGHT ONLY: no app signing, IPA or upload. ASC inventory and billing are Owner-attested.'
