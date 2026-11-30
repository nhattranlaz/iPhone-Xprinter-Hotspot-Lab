"""Offline checks of decoded provisioning/profile and signed app evidence.
Run only after authorized macOS security cms / codesign extraction. Never log secrets.
"""
import argparse
import datetime as dt
import hashlib
import json
import plistlib
import re
from pathlib import Path

BUNDLE = 'com.nhattranlaz.xprinterhotspotlab'
VERSION = '2.0'
TARGET = 'XprinterDiscoveryLab'
MULTICAST = 'com.apple.developer.networking.multicast'


def require(ok, reason):
    if not ok:
        raise ValueError(reason)


def profile_check(profile, team, now):
    require(re.fullmatch(r'[A-Z0-9]{10}', team) is not None, 'invalid team')
    ent = profile.get('Entitlements', {})
    require(profile.get('TeamIdentifier') == [team], 'profile team mismatch')
    require(ent.get('application-identifier') == team + '.' + BUNDLE, 'profile app identifier mismatch')
    require(ent.get('com.apple.developer.team-identifier') == team, 'profile entitlement team mismatch')
    require(ent.get(MULTICAST) is True, 'profile multicast missing')
    require(ent.get('get-task-allow') is False, 'not distribution profile')
    require('ProvisionedDevices' not in profile and not profile.get('ProvisionsAllDevices'), 'not App Store profile')
    expires = profile.get('ExpirationDate')
    require(isinstance(expires, dt.datetime), 'missing expiry')
    if expires.tzinfo is None:
        expires = expires.replace(tzinfo=dt.timezone.utc)
    require(expires > now, 'expired profile')
    require('iOS' in profile.get('Platform', []), 'not iOS profile')
    require(bool(profile.get('DeveloperCertificates')), 'missing authorized certificates')


def candidate_check(build, seen):
    # Integer candidate only; do not infer unused from workflow run numbers.
    require(isinstance(build, str) and re.fullmatch(r'[1-9][0-9]{0,3}', build), 'invalid candidate build')
    require(isinstance(seen, list) and bool(seen), 'missing App Store Connect build evidence')
    # Existing app train is 2.0. Refuse unfamiliar version formats rather than guessing order.
    require(all(isinstance(v, str) and re.fullmatch(r'[1-9][0-9]{0,3}', v) for v in seen), 'unsupported existing build format')
    require('4' in seen, 'historical build 4 missing; check app/version or evidence completeness')
    require(int(build) > max(map(int, seen)), 'build not newer than observed builds')


def signed_check(profile, ent, info, cert, team, build, now):
    profile_check(profile, team, now)
    require(ent.get('application-identifier') == team + '.' + BUNDLE, 'signed app identifier mismatch')
    require(ent.get('com.apple.developer.team-identifier') == team, 'signed team mismatch')
    require(ent.get(MULTICAST) is True, 'signed multicast missing')
    require(ent.get('get-task-allow', False) is False, 'debug signed app')
    require(cert in profile['DeveloperCertificates'], 'signing certificate not authorized by embedded profile')
    require(info.get('CFBundleIdentifier') == BUNDLE, 'wrong bundle')
    require(info.get('CFBundleShortVersionString') == VERSION and info.get('CFBundleVersion') == build, 'wrong version/build')
    require(info.get('CFBundleExecutable') == TARGET, 'wrong executable')
    require(bool(str(info.get('NSLocalNetworkUsageDescription', '')).strip()), 'missing network usage text')


def experiment_metadata_check(info, source_sha):
    require(isinstance(source_sha, str) and re.fullmatch(r'[a-f0-9]{40}', source_sha), 'invalid source SHA')
    require(info.get('XPLReleaseMode') == 'owner-lab-v2', 'wrong experiment release mode')
    require(info.get('XPLApprovedSource') == source_sha, 'wrong approved source')


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--profile', required=True, type=Path)
    parser.add_argument('--team', required=True)
    parser.add_argument('--build', required=True)
    parser.add_argument('--seen-builds', required=True, type=Path, help='complete owner-verified ASC iOS 2.0 build list JSON')
    parser.add_argument('--entitlements', type=Path)
    parser.add_argument('--info', type=Path)
    parser.add_argument('--cert', type=Path)
    parser.add_argument('--ipa', type=Path)
    parser.add_argument('--source-sha')
    parser.add_argument('--lab-experiment', action='store_true')
    args = parser.parse_args()
    try:
        now = dt.datetime.now(dt.timezone.utc)
        profile = plistlib.loads(args.profile.read_bytes())
        candidate_check(args.build, json.loads(args.seen_builds.read_text()))
        profile_check(profile, args.team, now)
        post = [args.entitlements, args.info, args.cert, args.ipa, args.source_sha]
        require(not args.lab_experiment or all(post), 'experiment requires signed artifact evidence')
        if any(post):
            require(all(post), 'incomplete signed artifact evidence')
            require(re.fullmatch(r'[a-f0-9]{40}', args.source_sha) is not None, 'invalid source SHA')
            signed_check(profile, plistlib.loads(args.entitlements.read_bytes()), plistlib.loads(args.info.read_bytes()), args.cert.read_bytes(), args.team, args.build, now)
            if args.lab_experiment:
                experiment_metadata_check(plistlib.loads(args.info.read_bytes()), args.source_sha)
            require(args.ipa.is_file() and args.ipa.stat().st_size > 0, 'missing IPA')
            with args.ipa.open('rb') as f:
                digest = hashlib.file_digest(f, 'sha256').hexdigest()
            print(json.dumps({'source': args.source_sha, 'bundle': BUNDLE, 'target': TARGET, 'version': VERSION, 'build': args.build, 'ipa_sha256': digest, 'profile_and_signed_entitlements': 'PASS', 'experiment_mode': 'owner-lab-v2' if args.lab_experiment else 'not_requested'}))
        else:
            print('PASS decoded profile and supplied build list; actual signing not checked')
    except (ValueError, OSError, TypeError, KeyError, plistlib.InvalidFileException) as exc:
        # Validation messages are constant; avoid echoing secret fields or file content.
        if type(exc) is ValueError and str(exc) in ('profile multicast missing','signed multicast missing'):
            print('BLOCKED: multicast entitlement missing')
        else:
            print('BLOCKED: missing or invalid release evidence')
        raise SystemExit(1)

if __name__ == '__main__':
    main()
