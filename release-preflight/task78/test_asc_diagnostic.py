import json
import unittest
from asc_preflight import Blocked
from asc_diagnostic import observed_inventory, summarize
from test_asc_preflight import fixture, upload, build


class DiagnosticTests(unittest.TestCase):
    def record(self, value, version='2.0'):
        row = upload(12, version=version)
        row['attributes']['state'] = value
        return row

    def observe(self, row, blocked=True):
        messages = []
        if blocked:
            with self.assertRaisesRegex(Blocked, 'upload pending or unknown'):
                observed_inventory(fixture(uploads=[row]), messages.append)
        else:
            self.assertEqual(observed_inventory(fixture(uploads=[row]), messages.append), (['12'], '13'))
        self.assertEqual(len(messages), 2)
        return json.loads(messages[-1])

    def test_processing(self):
        self.assertEqual(self.observe(self.record({'state':'PROCESSING'}))['nestedState'], 'PROCESSING')

    def test_awaiting(self):
        self.assertEqual(self.observe(self.record({'state':'AWAITING_UPLOAD'}))['nestedState'], 'AWAITING_UPLOAD')

    def test_other_version(self):
        row = self.observe(self.record({'state':'PROCESSING'}, '1.0'))
        self.assertEqual(row['version'], '1.0')
        self.assertEqual(row['nestedState'], 'PROCESSING')

    def test_complete(self):
        self.assertEqual(self.observe(self.record({'state':'COMPLETE'}), False)['nestedState'], 'COMPLETE')

    def test_failed(self):
        self.assertEqual(self.observe(self.record({'state':'FAILED'}), False)['nestedState'], 'FAILED')

    def test_string_not_assumed_terminal(self):
        row = self.observe(self.record('COMPLETE'))
        self.assertEqual((row['stateShape'],row['stringState']), ('string','COMPLETE'))

    def test_alternative_key_not_assumed_terminal(self):
        row = self.observe(self.record({'status':'COMPLETE'}))
        self.assertEqual((row['nestedState'],row['nestedStatus']), ('MISSING','COMPLETE'))

    def test_unknown_does_not_leak(self):
        row = self.record({'state':'private-string','errors':['private-error']})
        row['id'] = 'private-id'
        self.assertNotIn('private-', json.dumps(self.observe(row)))

    def test_missing(self):
        row = self.observe(self.record(None))
        self.assertEqual(row['stateShape'], 'missing')

    def test_build_processing_logged_before_block(self):
        messages = []
        with self.assertRaisesRegex(Blocked, 'build processing or unknown'):
            observed_inventory(fixture(builds=[build(12,'PROCESSING')]), messages.append)
        self.assertEqual(json.loads(messages[0])['processingState'], 'PROCESSING')

    def test_unknown_metadata_not_leaked(self):
        row = self.record({'state':'COMPLETE'})
        row['attributes']['platform'] = 'private-platform'
        row['attributes']['cfBundleVersion'] = 'private-number'
        self.assertNotIn('private-', json.dumps(summarize(row)))

    def test_get_once_each_page(self):
        calls = []
        f = fixture(uploads=[self.record({'state':'COMPLETE'})])
        def get(url):
            calls.append(url)
            return f(url)
        observed_inventory(get, lambda _: None)
        self.assertEqual(len(calls), len(set(calls)))
        self.assertEqual(len(calls), 4)


if __name__ == '__main__': unittest.main(verbosity=2)
