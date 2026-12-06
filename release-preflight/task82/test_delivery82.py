import os
import unittest
import importlib

contract = importlib.import_module(os.environ.get('CONTRACT_MODULE', 'package_contract82'))


def build(n, state='VALID'):
    return {'type':'builds','attributes':{'version':str(n),'processingState':state}}


def upload(n, state='AWAITING_UPLOAD', version='2.0', platform='IOS'):
    return {'type':'buildUploads','attributes':{'cfBundleVersion':str(n),'cfBundleShortVersionString':version,'platform':platform,'state':{'state':state}}}


class DeliveryTests(unittest.TestCase):
    def test_observed_legacy_records_allow_13(self):
        p = contract.plan([build(12)], [upload(1), upload(2)])
        self.assertEqual(p['candidate'], '13')
        self.assertEqual(p['seen'], ['1','2','12'])
        self.assertEqual(len(p['pending']), 2)
        try:
            contract.delivery_check(p, '13')
        except contract.ContractError as exc:
            self.fail(str(exc))

    def test_new_pending_stops(self):
        p = contract.plan([build(12)], [upload(1), upload(3)])
        with self.assertRaises(contract.ContractError): contract.delivery_check(p, '13')

    def test_legacy_processing_stops(self):
        p = contract.plan([build(12)], [upload(1,'PROCESSING'), upload(2)])
        with self.assertRaises(contract.ContractError): contract.delivery_check(p, '13')

    def test_pending_build_processing_stops(self):
        p = contract.plan([build(12), build(1,'PROCESSING')], [upload(2)])
        with self.assertRaises(contract.ContractError): contract.delivery_check(p, '13')

    def test_collision_stops(self):
        p = contract.plan([build(12), build(13)], [upload(1), upload(2)])
        self.assertEqual(p['candidate'], '14')
        with self.assertRaises(contract.ContractError): contract.delivery_check(p, '13')

    def test_new_candidate_if_13_used(self):
        p = contract.plan([build(12), build(13)], [upload(1), upload(2)])
        try:
            contract.delivery_check(p, '14')
        except contract.ContractError as exc:
            self.fail(str(exc))

    def test_pending_candidate_not_reused(self):
        p = contract.plan([build(12)], [upload(13)])
        self.assertEqual(p['candidate'], '14')
        with self.assertRaises(contract.ContractError): contract.delivery_check(p, '14')

    def test_unknown_state_stops(self):
        with self.assertRaises(contract.ContractError): contract.plan([build(12)], [upload(1,'UNKNOWN')])

    def test_other_version_stops(self):
        with self.assertRaises(contract.ContractError): contract.plan([build(12)], [upload(1,version='1.0')])

    def test_no_pending_allows(self):
        contract.delivery_check(contract.plan([build(12)], []), '13')

if __name__ == '__main__': unittest.main(verbosity=2)
