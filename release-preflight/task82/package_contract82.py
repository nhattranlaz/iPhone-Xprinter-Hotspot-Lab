"""Xprinter 2.0: plan archive/export separately from delivery. No write to ASC."""
import argparse
import json
import os
import plistlib
import re
import sys
from pathlib import Path

BUNDLE = 'com.nhattranlaz.xprinterhotspotlab'
VERSION = '2.0'
BUILD_STATES = {'VALID', 'INVALID', 'FAILED', 'PROCESSING'}
UPLOAD_STATES = {'AWAITING_UPLOAD', 'PROCESSING', 'FAILED', 'COMPLETE'}


class ContractError(ValueError):
    pass


def require(ok, reason):
    if not ok:
        raise ContractError(reason)


def number(value):
    require(isinstance(value, str) and re.fullmatch(r'[1-9][0-9]{0,3}', value), 'invalid build number')
    return int(value)


def attributes(row, kind):
    require(isinstance(row, dict) and row.get('type') == kind and isinstance(row.get('attributes'), dict), 'invalid ASC resource')
    return row['attributes']


def plan(builds, uploads):
    used, pending = set(), set()
    require(isinstance(builds, list) and isinstance(uploads, list), 'missing ASC inventory')
    for row in builds:
        a = attributes(row, 'builds')
        n = number(a.get('version'))
        state = a.get('processingState')
        require(isinstance(state, str) and state in BUILD_STATES, 'unknown build state')
        used.add(n)
        if state == 'PROCESSING': pending.add((n, state))
    for row in uploads:
        a = attributes(row, 'buildUploads')
        require(a.get('platform') == 'IOS' and a.get('cfBundleShortVersionString') == VERSION, 'upload outside requested scope')
        n = number(a.get('cfBundleVersion'))
        obj = a.get('state')
        state = obj.get('state') if isinstance(obj, dict) else None
        require(isinstance(state, str) and state in UPLOAD_STATES, 'unknown upload state')
        used.add(n)
        if state in ('AWAITING_UPLOAD', 'PROCESSING'): pending.add((n, state))
    require(used and max(used) >= 12, 'known build 12 or newer not found')
    n = max(13, max(used) + 1)
    require(n <= 9999, 'integer build range exhausted')
    return {'candidate':str(n),'seen':[str(x) for x in sorted(used)],
            'pending':[{'build':str(x),'state':s} for x,s in sorted(pending)]}


def delivery_check(p, candidate):
    require(candidate == p['candidate'], 'ASC candidate changed')
    # Only the two observed legacy waiting records are exempt from the delivery hold.
    require(all(x['build'] in ('1', '2') and x['state'] == 'AWAITING_UPLOAD' for x in p['pending']),
            'target upload or build processing remains pending')


def export_options(template, team, profile):
    require(isinstance(template, dict) and template.get('method') == 'app-store-connect' and
            template.get('signingStyle') == 'manual' and template.get('signingCertificate') == 'Apple Distribution' and
            template.get('teamID') == '__TEAM_ID__' and
            template.get('provisioningProfiles') == {BUNDLE:'__PROFILE_NAME__'}, 'unexpected export template')
    require(isinstance(team,str) and re.fullmatch(r'[A-Z0-9]{10}',team), 'invalid team')
    require(isinstance(profile,str) and profile.strip(), 'missing profile name')
    return dict(template, teamID=team, provisioningProfiles={BUNDLE:profile},
                destination='export', manageAppVersionAndBuildNumber=False)


def read_inventory(api, get):
    app = api.one(api.pages(api.endpoint('apps', **{'filter[bundleId]':BUNDLE,'fields[apps]':'bundleId'}),get),'apps')
    require(app['attributes']['bundleId'] == BUNDLE, 'wrong app')
    train = api.one(api.pages(api.endpoint('preReleaseVersions', **{'filter[app]':app['id'],'filter[version]':VERSION,
        'filter[platform]':'IOS','fields[preReleaseVersions]':'version,platform'}),get),'preReleaseVersions')
    require(train['attributes']['version'] == VERSION and train['attributes']['platform'] == 'IOS', 'wrong train')
    builds = api.pages(api.endpoint('preReleaseVersions/'+train['id']+'/builds', **{'fields[builds]':'version,processingState'}),get)
    uploads = api.pages(api.endpoint('apps/'+app['id']+'/buildUploads', **{'filter[platform]':'IOS',
        'filter[cfBundleShortVersionString]':VERSION,'fields[buildUploads]':'cfBundleShortVersionString,cfBundleVersion,platform,state'}),get)
    return plan(builds, uploads)


def main():
    p = argparse.ArgumentParser()
    p.add_argument('action', choices=['plan','recheck','export-options'])
    args = p.parse_args()
    if args.action == 'export-options':
        target = Path(os.environ['RUNNER_TEMP'])/'ExportOptions.plist'
        target.write_bytes(plistlib.dumps(export_options(plistlib.loads(Path('ExportOptions.plist').read_bytes()),
            os.environ['APPLE_TEAM_ID'], os.environ['PROFILE_NAME'])))
        print('PASS explicit export destination; preserve build number')
        return
    import asc_preflight as api
    from urllib.request import Request, build_opener
    token = api.jwt(os.environ['KEY_ID'],os.environ['ISSUER_ID'],os.environ['API_KEY'])
    opener = build_opener(api.NoRedirect())
    def get(url):
        req=Request(api.safe_url(url),headers={'Authorization':'Bearer '+token,'Accept':'application/json'},method='GET')
        with opener.open(req,timeout=30) as response: return json.load(response)
    result=read_inventory(api,get)
    print(json.dumps({'candidate':result['candidate'],'pending':result['pending'],'seen_count':len(result['seen'])}))
    if args.action == 'recheck':
        delivery_check(result,os.environ['BUILD_NUMBER'])
        print('PASS delivery inventory rechecked')
    else:
        mode=os.environ['PACKAGE_MODE']
        require(mode in ('package','release'),'invalid mode')
        if mode == 'release': delivery_check(result,result['candidate'])
        Path(os.environ['RUNNER_TEMP'],'seen-builds.json').write_text(json.dumps(result['seen']))
        with open(os.environ['GITHUB_ENV'],'a') as f: f.write('BUILD_NUMBER='+result['candidate']+'\n')
        print('PASS build plan; no ASC mutation')

if __name__ == '__main__':
    try:
        main()
    except ContractError as e:
        sys.exit('BLOCKED: '+str(e))
    except Exception:
        sys.exit('BLOCKED: package inputs or ASC unavailable')
