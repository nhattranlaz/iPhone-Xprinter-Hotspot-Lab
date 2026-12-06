"""Task78: read-only ASC diagnostic. Never build, reserve or upload anything."""
import json
import os
import re
import sys
from urllib.error import HTTPError
from urllib.request import Request, build_opener
from asc_preflight import Blocked, NoRedirect, inventory, jwt, safe_url

UPLOAD_STATES = ('AWAITING_UPLOAD', 'PROCESSING', 'FAILED', 'COMPLETE')
BUILD_STATES = ('PROCESSING', 'FAILED', 'INVALID', 'VALID')
PLATFORMS = ('IOS', 'MAC_OS', 'TV_OS', 'VISION_OS', 'WATCH_OS')


def known(value, choices):
    if value is None:
        return 'MISSING'
    return value if isinstance(value, str) and value in choices else 'UNKNOWN'


def numeric(value):
    if isinstance(value, str) and re.fullmatch(r'[0-9]{1,4}(\.[0-9]{1,4}){0,2}', value):
        return value
    return 'MISSING' if value is None else 'UNKNOWN'


def summarize(row):
    if not isinstance(row, dict):
        return {'kind': 'UNKNOWN'}
    a = row.get('attributes')
    if not isinstance(a, dict):
        a = {}
    kind = row.get('type')
    if kind == 'buildUploads':
        s = a.get('state')
        shape = 'object' if isinstance(s, dict) else 'string' if isinstance(s, str) else 'missing' if s is None else 'other'
        # Observe schema differences; never reinterpret them as terminal success.
        return {'kind': 'upload', 'version': numeric(a.get('cfBundleShortVersionString')),
                'build': numeric(a.get('cfBundleVersion')), 'platform': known(a.get('platform'), PLATFORMS),
                'stateShape': shape,
                'nestedState': known(s.get('state') if isinstance(s, dict) else None, UPLOAD_STATES),
                'nestedStatus': known(s.get('status') if isinstance(s, dict) else None, UPLOAD_STATES),
                'stringState': known(s if isinstance(s, str) else None, UPLOAD_STATES)}
    if kind == 'builds':
        return {'kind': 'build', 'build': numeric(a.get('version')),
                'processingState': known(a.get('processingState'), BUILD_STATES)}
    return None


def observed_inventory(get, emit=print):
    def observed_get(url):
        body = get(url)
        if isinstance(body, dict) and isinstance(body.get('data'), list):
            for row in body['data']:
                summary = summarize(row)
                if summary is not None:
                    emit(json.dumps(summary, sort_keys=True))
        return body
    return inventory(observed_get)


def main():
    token = jwt(os.environ['KEY_ID'], os.environ['ISSUER_ID'], os.environ['API_KEY'])
    opener = build_opener(NoRedirect())
    def get(url):
        req = Request(safe_url(url), headers={'Authorization':'Bearer '+token,'Accept':'application/json'}, method='GET')
        with opener.open(req, timeout=30) as response:
            return json.load(response)
    seen, candidate = observed_inventory(get)
    print('PASS READ ONLY: candidate='+candidate+'; count='+str(len(seen)))


if __name__ == '__main__':
    try:
        main()
    except HTTPError as e:
        sys.exit('BLOCKED: ASC HTTP '+str(e.code))
    except Blocked as e:
        sys.exit('BLOCKED: '+str(e))
    except Exception:
        sys.exit('BLOCKED: ASC credentials, network or response unavailable')
