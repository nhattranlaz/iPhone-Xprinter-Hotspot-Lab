import base64
import json
import subprocess
import tempfile
import unittest
from pathlib import Path
from urllib.parse import urlsplit
from asc_preflight import BUNDLE, BASE, inventory, pages, jwt, Blocked, raw_signature


def row(kind, ident, **attributes):
    return {'type':kind,'id':ident,'attributes':attributes}


def build(n, state='VALID'):
    return row('builds',str(n),version=str(n),processingState=state)


def upload(n, state='COMPLETE', version='2.0', platform='IOS'):
    return row('buildUploads',str(n),cfBundleVersion=str(n),cfBundleShortVersionString=version,
               platform=platform,state={'state':state})


def fixture(builds=None, uploads=None, bundle=BUNDLE, version='2.0'):
    data = {'/v1/apps':[row('apps','a',bundleId=bundle)],
            '/v1/preReleaseVersions':[row('preReleaseVersions','t',version=version,platform='IOS')],
            '/v1/preReleaseVersions/t/builds':builds if builds is not None else [build(12)],
            '/v1/apps/a/buildUploads':uploads if uploads is not None else []}
    return lambda url: {'data':data[urlsplit(url).path],'links':{}}


class Tests(unittest.TestCase):
    def test_13(self):
        self.assertEqual(inventory(fixture()), (['12'],'13'))

    def test_next(self):
        self.assertEqual(inventory(fixture([build(12),build(13)])), (['12','13'],'14'))

    def test_upload_not_in_builds(self):
        self.assertEqual(inventory(fixture(uploads=[upload(13)]))[1],'14')

    def test_failed_reserved_conservatively(self):
        self.assertEqual(inventory(fixture(uploads=[upload(13,'FAILED')]))[1],'14')

    def test_pending_uploads(self):
        for state in ('PROCESSING','AWAITING_UPLOAD','UNKNOWN'):
            with self.subTest(state=state),self.assertRaises(Blocked):
                inventory(fixture(uploads=[upload(13,state)]))

    def test_pending_build(self):
        with self.assertRaises(Blocked): inventory(fixture([build(12,'PROCESSING')]))

    def test_wrong_app_version(self):
        for f in (fixture(bundle='other'),fixture(version='1.0')):
            with self.assertRaises(Blocked): inventory(f)

    def test_other_version_terminal(self):
        self.assertEqual(inventory(fixture(uploads=[upload(999,'COMPLETE','1.0')]))[1],'13')

    def test_empty_or_lower_inventory(self):
        for b in ([],[build(11)]):
            with self.assertRaises(Blocked): inventory(fixture(b))

    def test_page_next(self):
        urls = [BASE+'/v1/apps?limit=1',BASE+'/v1/apps?cursor=next']
        data = {urls[0]:{'data':[1],'links':{'next':urls[1]}},urls[1]:{'data':[2]}}
        self.assertEqual(pages(urls[0],data.__getitem__),[1,2])

    def test_foreign_next_and_cycle(self):
        url = BASE+'/v1/apps'
        for next_url in ('https://example.org/v1/apps',url):
            with self.assertRaises(Blocked): pages(url,lambda _: {'data':[],'links':{'next':next_url}})

    def test_invalid_number(self):
        with self.assertRaises(Blocked): inventory(fixture([build('13.1')]))
        with self.assertRaises(Blocked): inventory(fixture([build(9999)]))

    def test_es256_token(self):
        with tempfile.TemporaryDirectory() as d:
            p = Path(d)/'key.pem'
            subprocess.run(['openssl','genpkey','-algorithm','EC','-pkeyopt','ec_paramgen_curve:P-256','-out',str(p)],check=True,stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL)
            token = jwt('TESTKEY','00000000-0000-0000-0000-000000000000',p.read_text(),now=1000)
            h,b,s = token.split('.')
            decode = lambda t: base64.urlsafe_b64decode(t+'='*((-len(t))%4))
            self.assertEqual(json.loads(decode(h))['alg'],'ES256')
            self.assertEqual(json.loads(decode(b))['exp'],1600)
            raw = decode(s)
            self.assertEqual(len(raw),64)
            def integer(x):
                x = x.lstrip(b'\0') or b'\0'
                if x[0] >= 128: x=b'\0'+x
                return bytes([2,len(x)])+x
            body=integer(raw[:32])+integer(raw[32:])
            signature=bytes([48,len(body)])+body
            self.assertEqual(raw_signature(signature),raw)
            sig=Path(d)/'sig';sig.write_bytes(signature)
            pub=Path(d)/'pub';subprocess.run(['openssl','pkey','-in',str(p),'-pubout','-out',str(pub)],check=True,stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL)
            result=subprocess.run(['openssl','dgst','-sha256','-verify',str(pub),'-signature',str(sig)],input=(h+'.'+b).encode(),capture_output=True)
            self.assertEqual(result.returncode,0)

if __name__ == '__main__': unittest.main(verbosity=2)
