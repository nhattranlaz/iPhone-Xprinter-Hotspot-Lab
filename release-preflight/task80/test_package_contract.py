import copy
import plistlib
import unittest
from package_contract import plan, delivery_check, export_options, BUNDLE


def build(n, state='VALID'):
    return {'type':'builds','attributes':{'version':str(n),'processingState':state}}


def upload(n, state='COMPLETE', version='2.0', platform='IOS'):
    return {'type':'buildUploads','attributes':{'cfBundleVersion':str(n),'cfBundleShortVersionString':version,'platform':platform,'state':{'state':state}}}


class ContractTests(unittest.TestCase):
    def setUp(self):
        self.template={'method':'app-store-connect','signingStyle':'manual','signingCertificate':'Apple Distribution','teamID':'__TEAM_ID__','provisioningProfiles':{BUNDLE:'__PROFILE_NAME__'},'stripSwiftSymbols':True,'uploadSymbols':True}
    def test_next_13(self):
        self.assertEqual(plan([build(12)],[])['candidate'],'13')
    def test_pending_reserves_number_without_blocking_package(self):
        p=plan([build(12)],[upload(13,'AWAITING_UPLOAD')])
        self.assertEqual(p['candidate'],'14')
        self.assertEqual(p['pending'],[{'build':'13','state':'AWAITING_UPLOAD'}])
        with self.assertRaises(ValueError): delivery_check(p,'14')
    def test_processing_build_reserved(self):
        p=plan([build(12),build(13,'PROCESSING')],[])
        self.assertEqual(p['candidate'],'14')
        with self.assertRaises(ValueError): delivery_check(p,'14')
    def test_no_pending_publish(self):
        p=plan([build(12)],[upload(13,'FAILED')])
        delivery_check(p,'14')
    def test_changed_candidate(self):
        with self.assertRaises(ValueError): delivery_check(plan([build(12),build(13)],[]),'13')
    def test_other_version_rejected(self):
        with self.assertRaises(ValueError): plan([build(12)],[upload(13,version='1.0')])
    def test_other_platform_rejected(self):
        with self.assertRaises(ValueError): plan([build(12)],[upload(13,platform='MAC_OS')])
    def test_unknown_upload_state_rejected(self):
        with self.assertRaises(ValueError): plan([build(12)],[upload(13,'UNKNOWN')])
    def test_unknown_build_state_rejected(self):
        with self.assertRaises(ValueError): plan([build(12,'UNKNOWN')],[])
    def test_missing_history_rejected(self):
        with self.assertRaises(ValueError): plan([],[])
    def test_duplicate_records_deduped(self):
        self.assertEqual(plan([build(12)],[upload(12)])['seen'],['12'])
    def test_invalid_number_rejected(self):
        with self.assertRaises(ValueError): plan([build('12.1')],[])
    def test_export_exact_number_and_no_upload(self):
        p=export_options(self.template,'TESTTEAM01','A&B / "Profile"')
        self.assertEqual(p['destination'],'export')
        self.assertIs(p['manageAppVersionAndBuildNumber'],False)
        self.assertEqual(plistlib.loads(plistlib.dumps(p))['provisioningProfiles'][BUNDLE],'A&B / "Profile"')
        self.assertEqual(self.template['teamID'],'__TEAM_ID__')
    def test_wrong_template(self):
        q=copy.deepcopy(self.template); q['method']='development'
        with self.assertRaises(ValueError): export_options(q,'TESTTEAM01','profile')
    def test_wrong_team(self):
        with self.assertRaises(ValueError): export_options(self.template,'invalid','profile')
    def test_empty_profile(self):
        with self.assertRaises(ValueError): export_options(self.template,'TESTTEAM01','')

if __name__=='__main__': unittest.main(verbosity=2)
