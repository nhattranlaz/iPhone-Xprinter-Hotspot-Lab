"""Read-only Apple inventory; select one build for the existing Xprinter app."""
import base64
import json
import os
import re
import subprocess
import sys
import tempfile
import time
from pathlib import Path
from urllib.error import HTTPError
from urllib.parse import urlencode, urlsplit
from urllib.request import Request, build_opener, HTTPRedirectHandler

HOST = 'api.appstoreconnect.apple.com'
BASE = 'https://' + HOST
BUNDLE = 'com.nhattranlaz.xprinterhotspotlab'
VERSION = '2.0'


class Blocked(ValueError):
    pass


def require(ok, message):
    if not ok:
        raise Blocked(message)


def b64(data):
    return base64.urlsafe_b64encode(data).rstrip(b'=').decode('ascii')


def raw_signature(der):
    # P-256 ECDSA signatures have a short DER sequence of two positive integers.
    require(len(der) >= 8 and der[0] == 48 and der[1] == len(der)-2, 'invalid ES256 sequence')
    pos = 2
    parts = []
    for _ in range(2):
        require(pos+2 <= len(der) and der[pos] == 2, 'invalid ES256 integer')
        size = der[pos+1]
        pos += 2
        require(1 <= size <= 33 and pos+size <= len(der), 'invalid ES256 length')
        value = der[pos:pos+size]
        require(value[0] < 128, 'negative ES256 integer')
        pos += size
        value = value.lstrip(b'\0')
        require(1 <= len(value) <= 32, 'invalid ES256 scalar')
        parts.append(value.rjust(32, b'\0'))
    require(pos == len(der), 'trailing ES256 bytes')
    return b''.join(parts)


def jwt(key_id, issuer, pem, now=None):
    require(re.fullmatch(r'[A-Z0-9]+', key_id or '') is not None, 'invalid key ID')
    require(re.fullmatch(r'[0-9a-fA-F-]{36}', issuer or '') is not None, 'invalid issuer')
    require('-----BEGIN PRIVATE KEY-----' in pem, 'missing P8 private key')
    now = int(time.time()) if now is None else now
    pack = lambda x: b64(json.dumps(x, separators=(',', ':')).encode())
    message = (pack({'alg':'ES256','kid':key_id,'typ':'JWT'}) + '.' +
               pack({'iss':issuer,'iat':now,'exp':now+600,'aud':'appstoreconnect-v1'})).encode()
    with tempfile.TemporaryDirectory(prefix='xpl-asc-') as work:
        path = Path(work)/'key.p8'
        path.write_text(pem)
        path.chmod(0o600)
        sig = subprocess.run(['openssl','dgst','-sha256','-sign',str(path)], input=message,
                             stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, check=True).stdout
    return message.decode() + '.' + b64(raw_signature(sig))


class NoRedirect(HTTPRedirectHandler):
    def redirect_request(self, *args, **kwargs):
        raise ValueError('unexpected ASC redirect')


def safe_url(url):
    p = urlsplit(url)
    require(p.scheme == 'https' and p.netloc == HOST and p.path.startswith('/v1/') and not p.fragment,
            'invalid ASC pagination URL')
    return url


def pages(url, get):
    seen = set()
    rows = []
    while url:
        safe_url(url)
        require(url not in seen and len(seen) < 100, 'invalid ASC pagination')
        seen.add(url)
        body = get(url)
        require(isinstance(body, dict) and isinstance(body.get('data'), list), 'invalid ASC response')
        rows.extend(body['data'])
        links = body.get('links') or {}
        require(isinstance(links, dict), 'invalid ASC links')
        url = links.get('next')
        require(url is None or isinstance(url, str), 'invalid ASC next link')
    return rows


def endpoint(path, **params):
    return BASE + '/v1/' + path + '?' + urlencode({'limit':'200', **params})


def one(rows, kind):
    require(len(rows) == 1 and rows[0].get('type') == kind, 'ASC identity not unique')
    item = rows[0]
    require(re.fullmatch(r'[A-Za-z0-9-]+', item.get('id','')) is not None, 'invalid ASC resource ID')
    return item


def build_number(value):
    require(isinstance(value,str) and re.fullmatch(r'[1-9][0-9]{0,3}',value) is not None,
            'unsupported build number')
    return int(value)


def inventory(get):
    app = one(pages(endpoint('apps', **{'filter[bundleId]':BUNDLE,'fields[apps]':'bundleId'}),get),'apps')
    require(app['attributes']['bundleId'] == BUNDLE, 'wrong ASC bundle')
    train = one(pages(endpoint('preReleaseVersions', **{'filter[app]':app['id'],
        'filter[version]':VERSION,'filter[platform]':'IOS','fields[preReleaseVersions]':'version,platform'}),get),'preReleaseVersions')
    require(train['attributes']['version'] == VERSION and train['attributes']['platform'] == 'IOS','wrong ASC version/platform')
    builds = pages(endpoint('preReleaseVersions/'+train['id']+'/builds', **{'fields[builds]':'version,processingState'}),get)
    used = set()
    for row in builds:
        require(row.get('type') == 'builds','invalid build resource')
        a = row['attributes']
        require(a['processingState'] in ('VALID','INVALID','FAILED'), 'build processing or unknown')
        used.add(build_number(a['version']))
    uploads = pages(endpoint('apps/'+app['id']+'/buildUploads', **{'fields[buildUploads]':'cfBundleShortVersionString,cfBundleVersion,platform,state'}),get)
    for row in uploads:
        require(row.get('type') == 'buildUploads','invalid upload resource')
        a = row['attributes']
        state = a['state']
        require(isinstance(state,dict) and state.get('state') in ('COMPLETE','FAILED'), 'upload pending or unknown')
        if a['platform'] == 'IOS' and a['cfBundleShortVersionString'] == VERSION:
            used.add(build_number(a['cfBundleVersion']))
    require(used and max(used) >= 12, 'historical build 12 or newer not found')
    candidate = max(13, max(used)+1)
    require(candidate <= 9999,'candidate exceeds existing integer policy')
    return [str(n) for n in sorted(used)], str(candidate)


def main():
    token = jwt(os.environ['KEY_ID'],os.environ['ISSUER_ID'],os.environ['API_KEY'])
    opener = build_opener(NoRedirect())
    def get(url):
        req = Request(safe_url(url), headers={'Authorization':'Bearer '+token,'Accept':'application/json'}, method='GET')
        with opener.open(req, timeout=30) as response:
            return json.load(response)
    seen, candidate = inventory(get)
    if len(sys.argv) == 2 and sys.argv[1] == '--recheck':
        require(candidate == os.environ['BUILD_NUMBER'], 'ASC inventory changed before upload')
        print('PASS ASC candidate still unused; no pending upload returned')
    else:
        require(len(sys.argv) == 1,'invalid mode')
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
