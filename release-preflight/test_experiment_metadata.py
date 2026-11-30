import unittest
from verify_release import experiment_metadata_check

class ExperimentMetadataTests(unittest.TestCase):
    def setUp(self):
        self.sha = 'a' * 40
        self.info = {'XPLReleaseMode': 'owner-lab-v2', 'XPLApprovedSource': self.sha}
    def test_valid(self):
        experiment_metadata_check(self.info, self.sha)
    def test_missing_mode(self):
        del self.info['XPLReleaseMode']
        with self.assertRaises(ValueError): experiment_metadata_check(self.info, self.sha)
    def test_wrong_mode(self):
        self.info['XPLReleaseMode'] = 'locked'
        with self.assertRaises(ValueError): experiment_metadata_check(self.info, self.sha)
    def test_wrong_source(self):
        with self.assertRaises(ValueError): experiment_metadata_check(self.info, 'b' * 40)
    def test_bad_sha(self):
        self.info['XPLApprovedSource'] = 'x' * 40
        with self.assertRaises(ValueError): experiment_metadata_check(self.info, 'x' * 40)

if __name__ == '__main__': unittest.main(verbosity=2)
