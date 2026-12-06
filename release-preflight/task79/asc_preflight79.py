"""Scope upload checks to Xprinter iOS 2.0; retain all task77 release guards."""
import json
import os
import sys
from pathlib import Path
from urllib.error import HTTPError
from urllib.request import Request, build_opener
from urllib.parse import urlsplit, parse_qs, urlencode, urlunsplit
from asc_preflight import (Blocked, require, VERSION, NoRedirect, safe_url, jwt,
                           inventory as original_inventory)

STATES = ('AWAITING_UPLOAD', 'PROCESSING', 'FAILED', 'COMPLETE')


def inventory(get):
    def scoped_get(url):
        p = urlsplit(url)
        if not p.path.endswith('/buildUploads'):
            return get(url)
        q = parse_qs(p.query, keep_blank_values=True)
        # Keep the filters on every page, including the first page.
        for key, value in (('filter[platform]', 'IOS'),
                           ('filter[cfBundleShortVersionString]', VERSION)):
            require(key not in q or q[key] == [value], 'ASC pagination scope changed')
            q[key] = [value]
        target = urlunsplit(p._replace(query=urlencode(q, doseq=True)))
        body = get(safe_url(target))
        require(isinstance(body, dict) and isinstance(body.get('data'), list), 'invalid upload response')
        for row in body['data']:
            require(isinstance(row, dict) and row.get('type') == 'buildUploads', 'invalid upload row')
            a = row.get('attributes')
            require(isinstance(a, dict) and a.get('platform') == 'IOS' and
                    a.get('cfBundleShortVersionString') == VERSION, 'ASC upload response outside requested scope')
            state = a.get('state')
            value = state.get('state') if isinstance(state, dict) else None
            label = value if isinstance(value, str) and value in STATES else 'UNKNOWN'
            print('ASC iOS 2.0 upload state: '+label, flush=True)
            require(label in ('COMPLETE', 'FAILED'), 'target upload state: '+label)
        return body
    return original_inventory(scoped_get)


def main():
    token = jwt(os.environ['KEY_ID'], os.environ['ISSUER_ID'], os.environ['API_KEY'])
    opener = build_opener(NoRedirect())
    def get(url):
        req = Request(safe_url(url), headers={'Authorization':'Bearer '+token,'Accept':'application/json'}, method='GET')
        with opener.open(req, timeout=30) as response:
            return json.load(response)
    seen, candidate = inventory(get)
    if sys.argv[1:] == ['--recheck']:
        require(candidate == os.environ['BUILD_NUMBER'], 'ASC inventory changed before upload')
        print('PASS ASC candidate still unused')
    else:
        require(not sys.argv[1:], 'invalid mode')
        Path(os.environ['RUNNER_TEMP'],'seen-builds.json').write_text(json.dumps(seen))
        with open(os.environ['GITHUB_ENV'],'a') as f:
            f.write('BUILD_NUMBER='+candidate+'\n')
        print('PASS ASC inventory; selected build '+candidate)


if __name__ == '__main__':
    try:
        main()
    except HTTPError as e:
        sys.exit('BLOCKED: ASC HTTP '+str(e.code))
    except Blocked as e:
        sys.exit('BLOCKED: '+str(e))
    except Exception:
        sys.exit('BLOCKED: ASC credentials, network or response unavailable')
