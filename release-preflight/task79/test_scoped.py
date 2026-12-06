import os, json, tempfile, unittest
from pathlib import Path
from unittest.mock import patch
from urllib.parse import urlsplit, parse_qs
import asc_preflight as old
try:
    import asc_preflight79 as current
except ModuleNotFoundError:
    current = old


def row(kind, ident, **attributes):
    return {'type':kind,'id':ident,'attributes':attributes}


def upload(n, state, version='2.0', platform='IOS'):
    return row('buildUploads',str(n),cfBundleVersion=str(n),cfBundleShortVersionString=version,
               platform=platform,state=state)


def fixture(uploads=(), builds=(12,), calls=None):
    def get(url):
        p = urlsplit(url); q = parse_qs(p.query)
        if calls is not None: calls.append((p.path,q))
        if p.path == '/v1/apps': data = [row('apps','a',bundleId=old.BUNDLE)]
        elif p.path == '/v1/preReleaseVersions': data = [row('preReleaseVersions','t',version='2.0',platform='IOS')]
        elif p.path == '/v1/preReleaseVersions/t/builds': data = [row('builds',str(n),version=str(n),processingState='VALID') for n in builds]
        elif p.path == '/v1/apps/a/buildUploads':
            data = list(uploads)
            for k in ('platform','cfBundleShortVersionString'):
                vals=q.get('filter['+k+']')
                if vals: data=[r for r in data if r['attributes'].get(k) in vals]
        else: raise AssertionError(p.path)
        return {'data':data,'links':{}}
    return get


class Tests(unittest.TestCase):
    def test_old_version_processing_not_in_target(self):
        get = fixture([upload(99,{'state':'PROCESSING'},version='1.0')])
        self.assertEqual(current.inventory(get), (['12'],'13'))
    def test_other_platform_pending_not_in_target(self):
        get = fixture([upload(99,{'state':'AWAITING_UPLOAD'},platform='MAC_OS')])
        self.assertEqual(current.inventory(get), (['12'],'13'))
    def test_query_filters(self):
        calls=[]; current.inventory(fixture(calls=calls))
        q=calls[-1][1]
        self.assertEqual(q.get('filter[platform]'),['IOS'])
        self.assertEqual(q.get('filter[cfBundleShortVersionString]'),['2.0'])
    def test_pending_target_stops(self):
        for s in ('PROCESSING','AWAITING_UPLOAD'):
            with self.assertRaises(old.Blocked): current.inventory(fixture([upload(13,{'state':s})]))
    def test_unknown_target_stops(self):
        for state in (None, {}, {'state':'UNKNOWN'}, 'COMPLETE'):
            with self.assertRaises(old.Blocked): current.inventory(fixture([upload(13,state)]))
    def test_used_13(self):
        self.assertEqual(current.inventory(fixture([upload(13,{'state':'COMPLETE'})]))[1],'14')
    def test_failed_number_reserved(self):
        self.assertEqual(current.inventory(fixture([upload(13,{'state':'FAILED'})]))[1],'14')
    def test_no_manual_number(self):
        self.assertEqual(current.inventory(fixture())[1],'13')
    def test_newer_build(self):
        self.assertEqual(current.inventory(fixture(builds=(12,15)))[1],'16')
    def test_missing_inventory_rejected(self):
        with self.assertRaises(old.Blocked): current.inventory(fixture(builds=()))
    def test_scope_violation_blocks(self):
        def get(url):
            if urlsplit(url).path.endswith('/buildUploads'):
                return {'data':[upload(99,{'state':'COMPLETE'},version='1.0')],'links':{}}
            return fixture()(url)
        with self.assertRaises(old.Blocked): current.inventory(get)
    def test_state_diagnostic_no_secret(self):
        import contextlib, io
        out=io.StringIO()
        with contextlib.redirect_stdout(out),self.assertRaises(old.Blocked):
            current.inventory(fixture([upload(13,{'state':'PRIVATE_UNKNOWN','errors':['PRIVATE_ERROR']})]))
        self.assertNotIn('PRIVATE',out.getvalue())
        self.assertIn('UNKNOWN',out.getvalue())

if __name__ == '__main__': unittest.main(verbosity=2)
