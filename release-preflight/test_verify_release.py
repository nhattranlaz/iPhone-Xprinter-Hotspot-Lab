import copy
import datetime as dt
import unittest
from verify_release import BUNDLE, TARGET, VERSION, MULTICAST, profile_check, candidate_check, signed_check

class ReleaseChecks(unittest.TestCase):
    def setUp(self):
        self.team='TESTTEAM01'
        self.now=dt.datetime(2026,11,30,tzinfo=dt.timezone.utc)
        self.ent={'application-identifier':self.team+'.'+BUNDLE,'com.apple.developer.team-identifier':self.team,MULTICAST:True,'get-task-allow':False}
        self.profile={'TeamIdentifier':[self.team],'Entitlements':copy.deepcopy(self.ent),'ExpirationDate':self.now+dt.timedelta(days=1),'Platform':['iOS'],'DeveloperCertificates':[b'synthetic-cert']}
        self.info={'CFBundleIdentifier':BUNDLE,'CFBundleExecutable':TARGET,'CFBundleShortVersionString':VERSION,'CFBundleVersion':'5','NSLocalNetworkUsageDescription':'test'}
    def check_profile(self): profile_check(self.profile,self.team,self.now)
    def check_signed(self,cert=b'synthetic-cert'): signed_check(self.profile,self.ent,self.info,cert,self.team,'5',self.now)
    def test_valid(self): self.check_profile(); self.check_signed(); candidate_check('5',['1','4'])
    def test_profile_multicast(self):
        self.profile['Entitlements'][MULTICAST]=False
        with self.assertRaises(ValueError): self.check_profile()
    def test_wildcard(self):
        self.profile['Entitlements']['application-identifier']=self.team+'.*'
        with self.assertRaises(ValueError): self.check_profile()
    def test_expiry(self):
        self.profile['ExpirationDate']=self.now
        with self.assertRaises(ValueError): self.check_profile()
    def test_development(self):
        self.profile['Entitlements']['get-task-allow']=True
        with self.assertRaises(ValueError): self.check_profile()
    def test_adhoc(self):
        self.profile['ProvisionedDevices']=['synthetic']
        with self.assertRaises(ValueError): self.check_profile()
    def test_signed_multicast(self):
        del self.ent[MULTICAST]
        with self.assertRaises(ValueError): self.check_signed()
    def test_wrong_target(self):
        self.info['CFBundleExecutable']='Xprinter Setup Clean'
        with self.assertRaises(ValueError): self.check_signed()
    def test_wrong_build(self):
        self.info['CFBundleVersion']='4'
        with self.assertRaises(ValueError): self.check_signed()
    def test_cert_mismatch(self):
        with self.assertRaises(ValueError): self.check_signed(b'other')
    def test_duplicate_build(self):
        with self.assertRaises(ValueError): candidate_check('5',['4','5'])
    def test_incomplete_history(self):
        with self.assertRaises(ValueError): candidate_check('5',['1'])
    def test_unknown_format(self):
        with self.assertRaises(ValueError): candidate_check('5',['4','4.1'])
    def test_missing_usage_text(self):
        self.info['NSLocalNetworkUsageDescription']=''
        with self.assertRaises(ValueError): self.check_signed()

if __name__=='__main__': unittest.main(verbosity=2)
